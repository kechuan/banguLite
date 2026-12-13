import 'dart:math';

import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/lifecycle.dart';
import 'package:bangu_lite/internal/services/history_recorder.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/informations/subjects/base_details.dart';
import 'package:bangu_lite/models/informations/subjects/base_info.dart';
import 'package:bangu_lite/models/informations/subjects/comment_details.dart';
import 'package:bangu_lite/models/informations/subjects/group_details.dart';
import 'package:bangu_lite/models/informations/subjects/group_topic_details.dart';
import 'package:bangu_lite/models/informations/subjects/group_topic_info.dart';
import 'package:bangu_lite/models/informations/subjects/topic_details.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/base_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/models/providers/timeline_flow_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/bangumi_general_content_panels.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/fragments/animated/animated_transition.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_content_appbar.dart';
import 'package:bangu_lite/widgets/fragments/comment_filter.dart';
import 'package:bangu_lite/widgets/fragments/custom_friction.dart';
import 'package:bangu_lite/widgets/fragments/error_load_prompt.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:bangu_lite/widgets/fragments/skeleton_tile_template.dart';
import 'package:bangu_lite/widgets/views/ep_comments_view.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 组合式帖子/日志详情通用视图，替代原先 4 泛型 14 钩子的 `BangumiContentPageState` 继承体系。
class const BangumiGeneralContentView<
  M extends BaseModel,
  I extends ContentInfo,
  D extends ContentDetails
>({
  super.key,
  required final M contentModel,
  required final I contentInfo,
  required final D Function() createEmptyDetailData,
  required final String Function(int? contentID) getWebUrl,
  required final PostCommentType postCommentType,
  required final Future<void> Function(int contentID, {bool isRefresh}) loadContent,

  final Color? themeColor,
  final int? subContentID,
  final String? sourceTitle,
  final int? referPostContentID,

  final bool Function(M model, int? contentID)? isContentLoading,
  final int? Function(D? contentDetail, bool isLoading)? getCommentCount,
  final List<String>? Function(M model)? getTrailingPhotosUri,
  final VoidCallback? onSourceTap,
}) extends StatefulWidget {
  @override
  State<BangumiGeneralContentView<M, I, D>> createState() =>
    BangumiGeneralContentViewState<M, I, D>();
}

class BangumiGeneralContentViewState<
  M extends BaseModel,
  I extends ContentInfo,
  D extends ContentDetails
> extends LifecycleRouteState<BangumiGeneralContentView<M, I, D>> {
  bool isContentInitialed = false;
  Future? contentFuture;

  final ScrollController scrollController = ScrollController();
  GlobalKey<SliverAnimatedListState> animatedSliverListKey = GlobalKey();
  final GlobalKey authorContentKey = GlobalKey();

  final ValueNotifier<int> refreshNotifier = ValueNotifier(0);

  late final ValueNotifier<BangumiCommentRelatedType> commentFilterTypeNotifier = ValueNotifier(
    widget.referPostContentID != null ?
      BangumiCommentRelatedType.id :
      BangumiCommentRelatedType.normal,
  );

  List<EpCommentDetails> resultFilterCommentList = [];

  // 仅记录本页面新发布的评论，避免与全局 IndexModel.userCommentMap 串扰
  final Map<int, String> userCommentMap = {};

  Color? readableThemeColor;

  int? get targetContentID => widget.subContentID ?? widget.contentInfo.id;

  bool checkContentLoading(int? contentID) {
    if (widget.isContentLoading != null) {
      return widget.isContentLoading!(widget.contentModel, contentID);
    }

    return widget.contentModel.isDetailLoading(contentID);
  }

  int? readCommentCount(D? contentDetail, bool isLoading) {
    if (widget.getCommentCount != null) {
      return widget.getCommentCount!(contentDetail, isLoading);
    }

    if (isLoading || contentDetail == null) return null;

    return contentDetail.contentRepliedComment?.length ?? 0;
  }

  Color getSubjectThemeColor(BuildContext context) =>
    getDetailRenderColor(context, widget.themeColor);

  Color? resolveReadableColor(BuildContext context, AppSurfacePalette palette) {
    if (widget.themeColor == null) return palette.accent;
    return convertFineTuneColor(
      getSubjectThemeColor(context),
      darkMode: palette.isDark,
      readableMode: true,
    );
  }

  @override
  void initState() {
    debugPrint(
      '[GeneralContent] ${widget.contentInfo.runtimeType} ID / subContentID: ${widget.contentInfo.id} / ${widget.subContentID}',
    );

    contentFuture =
      widget.contentInfo.loadInterceptionCallback?.call() ??
      widget.loadContent(targetContentID ?? 0);

    super.initState();
  }

  @override
  void dispose() {
    scrollController.dispose();
    refreshNotifier.dispose();
    commentFilterTypeNotifier.dispose();

    super.dispose();
  }

  void handleCommentFilterSelected(
    BangumiCommentRelatedType filterType,
    D? contentDetail,
  ) {
    final sourceComments = contentDetail?.contentRepliedComment;
    if (sourceComments != null) {
      resultFilterCommentList = filterCommentList(
        filterType,
        sourceComments,
        referID: contentDetail?.userInformation?.userID,
      );
    }
    commentFilterTypeNotifier.value = filterType;
    animatedSliverListKey = GlobalKey();
    refreshNotifier.value += 1;
  }

  void handleOpenReplyComposer(String titleText) {
    openCommentComposerAction(
      context,
      contentID: targetContentID,
      titleText: titleText,
      postCommentType: widget.postCommentType,
      onSendMessage: (content) {
        userCommentMap.addAll({content.$1 ?? 0: content.$2 as String});
        final int insertIndex = max(0, resultFilterCommentList.length + userCommentMap.length - 1);

        WidgetsBinding.instance.addPostFrameCallback((_) {
          animatedSliverListKey.currentState?.insertItem(insertIndex);
        });
        refreshNotifier.value += 1;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final contentModel = widget.contentModel;
    final contentInfo = widget.contentInfo;
    final palette = AppSurfacePalette.of(context);
    final bool isDarkMode = palette.isDark;
    final Color subjectThemeColor = getSubjectThemeColor(context);

    readableThemeColor = convertFineTuneColor(
      subjectThemeColor,
      darkMode: isDarkMode,
      lumiScaleType: ScaleType.min,
    );

    final Color? displayReadableColor = resolveReadableColor(context, palette);
    final bool isLandscape = MediaQuery.sizeOf(context).width >= kGeneralContentLandscapeBreakpoint;

    return ChangeNotifierProvider<M>.value(
      value: contentModel,
      builder: (_, _) {
        return Scaffold(
          backgroundColor: palette.canvas,
          body: Selector<M, D>(
            selector: (_, model) =>
              (model.contentDetailData[targetContentID] as D?) ??
              widget.createEmptyDetailData(),
            shouldRebuild: (previous, next) => previous != next,
            builder: (_, contentDetailData, _) {
              final String resolvedTitle =
                contentDetailData.contentTitle ??
                contentInfo.contentTitle ??
                '';

              return Column(
                children: [
                  SafeArea(
                    bottom: false,
                    child: GeneralContentHeaderBar(
                      titleText: resolvedTitle,
                      isLandscape: isLandscape,
                      webUrl: widget.getWebUrl(targetContentID),
                      onReplyTap: () => handleOpenReplyComposer(resolvedTitle),
                    ),
                  ),

                  Expanded(
                    child: ValueListenableBuilder<int>(
                      valueListenable: refreshNotifier,
                      builder: (_, _, _) {
                        return FutureBuilder(
                          future: contentFuture,
                          builder: (_, snapshot) {
                            final bool isCommentLoading =
                              checkContentLoading(targetContentID) &&
                              contentInfo.id != unExistID;

                            if (snapshot.hasError) {
                              return ErrorLoadPrompt(
                                message: snapshot.error,
                                onRetryAction: () {
                                  contentFuture = widget
                                    .loadContent(targetContentID ?? 0, isRefresh: true)
                                    .then((_) => initContent());
                                  refreshNotifier.value += 1;
                                },
                              );
                            }

                            if (!isContentInitialed) initContent();

                            final int totalRepliedCount =
                              max(0, resultFilterCommentList.length) + userCommentMap.length;

                            final Widget scrollContent = buildMainScrollView(
                              context: context,
                              palette: palette,
                              contentInfo: contentInfo,
                              contentDetailData: contentDetailData,
                              resolvedTitle: resolvedTitle,
                              isLandscape: isLandscape,
                              isCommentLoading: isCommentLoading,
                              totalRepliedCount: totalRepliedCount,
                              displayReadableColor: displayReadableColor,
                            );

                            return isLandscape ?
                              GeneralContentLandscape(
                                mainScrollView: scrollContent,
                                authorUser: contentDetailData.userInformation,
                                repliedCount: totalRepliedCount,
                                commentFilterTypeNotifier: commentFilterTypeNotifier,
                                onFilterSelected: (filter) =>
                                  handleCommentFilterSelected(filter, contentDetailData),
                                onReplyTap: () => handleOpenReplyComposer(resolvedTitle),
                                readableThemeColor: displayReadableColor,
                              ) :
                              GeneralContentPortrait(mainScrollView: scrollContent);
                          },
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  String? resolveSourceTitle(I contentInfo, D contentDetailData) {
    if (widget.sourceTitle?.trim().isNotEmpty == true) {
      return widget.sourceTitle!.trim();
    }
    if (contentDetailData is GroupTopicDetails) {
      final String? title = contentDetailData.groupInfo?.groupTitle?.trim();
      if (title != null && title.isNotEmpty) return title;
    }
    if (contentInfo is GroupTopicInfo) {
      final String? title = contentInfo.groupInfo?.groupTitle?.trim();
      if (title != null && title.isNotEmpty) return title;
    }
    if (contentDetailData is TopicDetails) {
      final String? title = contentDetailData.sourceTitle?.trim();
      if (title != null && title.isNotEmpty) return title;
    }
    return null;
  }

  VoidCallback? resolveSourceTapAction(
    BuildContext context,
    I contentInfo,
    D contentDetailData,
    String? displaySourceTitle,
  ) {
    if (widget.onSourceTap != null) return widget.onSourceTap;

    switch (widget.postCommentType) {
      case PostCommentType.replyTopic:
      case PostCommentType.replyBlog:
        final int? detailSourceID =
          (contentDetailData is TopicDetails && (contentDetailData.sourceID ?? 0) > 0) ?
          contentDetailData.sourceID :
          null;
        final int? subjectID =
          (contentInfo.sourceID != null && contentInfo.sourceID! > 0) ?
          contentInfo.sourceID :
          (
            widget.contentModel.subjectID is int &&
            (widget.contentModel.subjectID as int) > 0
          ) ?
          widget.contentModel.subjectID as int :
          detailSourceID;
        if (subjectID == null) return null;
        return () {
          Navigator.pushNamed(
            context,
            Routes.subjectDetail,
            arguments: {'subjectID': subjectID},
          );
        };

      case PostCommentType.replyGroupTopic:
        GroupInfo? resolvedGroup;
        if (contentDetailData is GroupTopicDetails && contentDetailData.groupInfo != null) {
          resolvedGroup = contentDetailData.groupInfo;
        } else if (contentInfo is GroupTopicInfo && contentInfo.groupInfo != null) {
          resolvedGroup = contentInfo.groupInfo;
        } else if (
          widget.contentModel.subjectID is String &&
          (widget.contentModel.subjectID as String).isNotEmpty
        ) {
          final String groupName = widget.contentModel.subjectID as String;
          final GroupInfo? cachedGroup =
            context.read<TimelineFlowModel?>()?.groupInfoCache[groupName];
          resolvedGroup = cachedGroup ?? (
            GroupInfo()
              ..groupName = groupName
              ..groupTitle = displaySourceTitle
          );
        }
        if (resolvedGroup == null) return null;
        return () {
          Navigator.pushNamed(
            context,
            Routes.groups,
            arguments: {'selectedGroupInfo': resolvedGroup},
          );
        };

      default:
        return null;
    }
  }

  Widget buildMainScrollView({
    required BuildContext context,
    required AppSurfacePalette palette,
    required I contentInfo,
    required D contentDetailData,
    required String resolvedTitle,
    required bool isLandscape,
    required bool isCommentLoading,
    required int totalRepliedCount,
    required Color? displayReadableColor,
  }) {
    final EpCommentDetails authorCommentData = EpCommentDetails.fromContentDetail(
      contentDetailData,
      contentDetailData.firstPostID ?? targetContentID,
    );
    final String? displaySourceTitle = resolveSourceTitle(contentInfo, contentDetailData);
    final VoidCallback? sourceTapAction = resolveSourceTapAction(
      context,
      contentInfo,
      contentDetailData,
      displaySourceTitle,
    );

    return EasyRefresh.builder(
      childBuilder: (_, physic) {
        return Scrollbar(
          thumbVisibility: isLandscape,
          interactive: true,
          thickness: 4,
          controller: scrollController,
          child: CustomScrollView(
            controller: scrollController,
            physics: CustomDampingPhysic(parent: physic),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.only(top: isLandscape ? 18 : 12),
                sliver:
                  isCommentLoading ?
                  Skeletonizer.sliver(
                    enabled: true,
                    child: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (_, index) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: AppSurfaceCard(
                            radius: 16,
                            padding: Padding12,
                            child: SkeletonListTileTemplate(
                              scaleType: index == 0 ? ScaleType.medium : ScaleType.min,
                            ),
                          ),
                        ),
                        childCount: 4,
                      ),
                    ),
                  ) :
                  SliverToBoxAdapter(
                    child: KeyedSubtree(
                      key: authorContentKey,
                      child: GeneralContentAuthorContentCard(
                        contentID: contentInfo.id ?? 0,
                        titleText: resolvedTitle,
                        authorCommentData: authorCommentData,
                        postCommentType: widget.postCommentType,
                        isLandscape: isLandscape,
                        sourceTitle: displaySourceTitle,
                        onSourceTap: sourceTapAction,
                        readableThemeColor: displayReadableColor,
                        trailingPhotos: widget.getTrailingPhotosUri?.call(widget.contentModel),
                      ),
                    ),
                  ),
              ),

              if (!isCommentLoading)
                SliverPadding(
                  padding: EdgeInsets.only(
                    top: 12,
                    bottom: MediaQuery.paddingOf(context).bottom + 24,
                  ),
                  sliver: DecoratedSliver(
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(isLandscape ? 18 : 12),
                      border: Border.all(color: palette.border),
                      boxShadow: palette.sectionShadow,
                    ),
                    sliver: SliverMainAxisGroup(
                      slivers: [
                        SliverToBoxAdapter(
                          child: GeneralContentRepliesHeader(
                            repliedCount: totalRepliedCount,
                            commentFilterTypeNotifier: commentFilterTypeNotifier,
                            isLandscape: isLandscape,
                            readableThemeColor: displayReadableColor,
                            onFilterSelected: (filter) =>
                              handleCommentFilterSelected(filter, contentDetailData),
                          ),
                        ),

                        const SliverToBoxAdapter(
                          child: SocialHubDivider(),
                        ),

                        if (resultFilterCommentList.isEmpty && userCommentMap.isEmpty)
                          SliverToBoxAdapter(
                            child: SizedBox(
                              height: 96,
                              child: Center(
                                child: ScalableText(
                                  '暂无评论...',
                                  style: TextStyle(
                                    fontSize: AppFontSize.s14,
                                    color: palette.textTertiary,
                                  ),
                                ),
                              ),
                            ),
                          )
                        else
                          ValueListenableBuilder<BangumiCommentRelatedType>(
                            valueListenable: commentFilterTypeNotifier,
                            builder: (_, _, _) {
                              final int resultCommentCount = resultFilterCommentList.length;
                              final int itemCount = resultCommentCount + userCommentMap.length;

                              return SliverAnimatedList(
                                key: animatedSliverListKey,
                                initialItemCount: itemCount,
                                itemBuilder: (_, contentCommentIndex, animation) {
                                  if (contentCommentIndex >= resultCommentCount) {
                                    if (contentCommentIndex >= itemCount) {
                                      return const SizedBox.shrink();
                                    }

                                    return newRepliedContent(
                                      contentCommentIndex,
                                      contentInfo,
                                      animation,
                                    );
                                  }

                                  return RepaintBoundary(
                                    child: repliedContent(contentCommentIndex, contentDetailData),
                                  );
                                },
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  void initContent() {
    final contentModel = widget.contentModel;
    final contentInfo = widget.contentInfo;
    final D? contentDetail = contentModel.contentDetailData[targetContentID] as D?;
    final currentEpCommentDetails = contentDetail?.contentRepliedComment;

    debugPrint(
      'contentDetail?.detailID: ${contentDetail?.detailID} currentEpCommentDetails:${currentEpCommentDetails?.length}',
    );

    if (currentEpCommentDetails != null) {
      resultFilterCommentList = [...currentEpCommentDetails];

      HistoryRecorder.recordContentVisit(
        contentInfo: contentInfo,
        contentDetail: contentDetail,
        postCommentType: widget.postCommentType,
        subContentID: widget.subContentID,
        sourceTitle: widget.sourceTitle,
        modelSubjectID: contentModel.subjectID,
      );

      isContentInitialed = true;

      if (commentFilterTypeNotifier.value == BangumiCommentRelatedType.id) {
        debugPrint('trigged referContentID: ${widget.referPostContentID}');

        resultFilterCommentList = filterCommentList(
          commentFilterTypeNotifier.value,
          resultFilterCommentList,
          referID: widget.referPostContentID,
        );

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !scrollController.hasClients) return;

          scrollController.animateTo(
            max(
              0,
              (authorContentKey.currentContext?.size?.height ?? 300) -
                kToolbarHeight -
                MediaQuery.sizeOf(context).height / 3,
            ),
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeOut,
          );
        });
      }
    }
  }

  Widget repliedContent(int contentCommentIndex, D? contentDetail) {
    final currentEpCommentDetails = resultFilterCommentList[contentCommentIndex];
    final int uiFloorIndex =
      (contentCommentIndex + 1) +
      (widget.postCommentType == PostCommentType.replyEpComment ? 0 : 1);

    return Column(
      children: [
        MultiProvider(
          key: ValueKey(currentEpCommentDetails.commentID),
          providers: [
            Provider<EpCommentDetails>.value(
              value: currentEpCommentDetails..epCommentIndex = '$uiFloorIndex',
            ),
            Provider<EpCommentViewConfig>.value(
              value: EpCommentViewConfig(
                contentID: currentEpCommentDetails.contentID ?? widget.contentInfo.id ?? 0,
                postCommentType: widget.postCommentType,
                onUpdateComment: (content) {
                  if (content != null) {
                    context.read<IndexModel>().updateUserCommentMap(
                      currentEpCommentDetails.commentID ?? 0,
                      content,
                    );
                  } else {
                    removeCommentAction(contentCommentIndex, currentEpCommentDetails);
                  }
                },
                authorID: contentDetail?.userInformation?.userID,
                themeColor: widget.themeColor != null ? readableThemeColor : null,
              ),
            ),
          ],
          child: const EpCommentView(),
        ),

        if (contentCommentIndex < max(0, resultFilterCommentList.length) + userCommentMap.length - 1)
          const SocialHubDivider(),
      ],
    );
  }

  Widget newRepliedContent(
    int contentCommentIndex,
    I contentInfo,
    Animation<double> animation,
  ) {
    final D? contentDetail = widget.contentModel.contentDetailData[targetContentID] as D?;
    final int commentListCount = readCommentCount(contentDetail, false) ?? 0;
    final bool isFiltered = resultFilterCommentList.length != commentListCount;
    final int localIndex = contentCommentIndex - resultFilterCommentList.length;

    if (localIndex < 0 || localIndex >= userCommentMap.length) {
      return const SizedBox.shrink();
    }

    final int newFloor =
      isFiltered ?
      commentListCount + localIndex + 1 :
      contentCommentIndex + 1;

    final int newCommentID = userCommentMap.keys.elementAt(localIndex);
    final Color subjectThemeColor = getSubjectThemeColor(context);

    final currentEpCommentDetails = EpCommentDetails()
      ..userInformation = AccountModel.loginedUserInformations.userInformation
      ..contentID = contentInfo.id
      ..commentID = newCommentID
      ..comment = userCommentMap[newCommentID]
      ..epCommentIndex = '$newFloor'
      ..commentTimeStamp = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    return fadeSizeTransition(
      animation: animation,
      child: Column(
        children: [
          MultiProvider(
            providers: [
              Provider<EpCommentDetails>.value(value: currentEpCommentDetails),
              Provider<EpCommentViewConfig>.value(
                value: EpCommentViewConfig(
                  contentID: contentInfo.id ?? 0,
                  postCommentType: widget.postCommentType,
                  onUpdateComment: (content) {
                    if (content == null) {
                      userCommentMap.remove(currentEpCommentDetails.commentID);
                      removeCommentAction(contentCommentIndex, currentEpCommentDetails);
                    } else {
                      final int targetCommentID = currentEpCommentDetails.commentID ?? 0;
                      userCommentMap[targetCommentID] = content;
                      context.read<IndexModel>().updateUserCommentMap(targetCommentID, content);
                    }
                  },
                  themeColor: widget.themeColor != null ? subjectThemeColor : null,
                ),
              ),
            ],
            child: const EpCommentView(),
          ),

          if (contentCommentIndex != resultFilterCommentList.length + userCommentMap.length - 1)
            const SocialHubDivider(),
        ],
      ),
    );
  }

  void removeCommentAction(
    int contentCommentIndex,
    EpCommentDetails currentEpCommentDetails,
  ) {
    final accountModel = context.read<AccountModel>();
    final Color subjectThemeColor = getSubjectThemeColor(context);

    accountModel.toggleComment(
      contentID: currentEpCommentDetails.contentID,
      commentID: currentEpCommentDetails.commentID,
      actionType: UserContentActionType.delete,
      postCommentType: widget.postCommentType,
      fallbackAction: (message) {
        showRequestSnackBar(
          requestStatus: false,
          message: message,
          backgroundColor: getCurrentThemeColor(context),
        );
      },
    ).then((resultID) {
      if (resultID != 0) {
        animatedSliverListKey.currentState?.removeItem(
          contentCommentIndex,
          duration: const Duration(milliseconds: 300),
          (_, animation) {
            return fadeSizeTransition(
              animation: animation,
              child: MultiProvider(
                providers: [
                  Provider<EpCommentDetails>.value(value: currentEpCommentDetails),
                  Provider<EpCommentViewConfig>.value(
                    value: EpCommentViewConfig(
                      contentID: widget.contentInfo.id ?? 0,
                      postCommentType: widget.postCommentType,
                      themeColor: widget.themeColor != null ? subjectThemeColor : null,
                    ),
                  ),
                ],
                child: const EpCommentView(),
              ),
            );
          },
        );
      }
    });
  }
}
