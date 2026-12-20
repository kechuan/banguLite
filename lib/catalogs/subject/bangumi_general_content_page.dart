import 'dart:math';

import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/lifecycle.dart';
import 'package:bangu_lite/internal/services/comment_composer_action.dart';
import 'package:bangu_lite/internal/services/history_recorder.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/internal/utils/judge.dart';
import 'package:bangu_lite/models/informations/subjects/base_details.dart';
import 'package:bangu_lite/models/informations/subjects/base_info.dart';
import 'package:bangu_lite/models/informations/subjects/comment_details.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/base_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/bangumi_general_content_panels.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/fragments/animated/animated_transition.dart';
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
  final List<String>? Function(M model)? getTrailingPhotosUri,
  final String? Function(D contentDetail)? resolveSourceTitle,
  final VoidCallback? Function(BuildContext context, D contentDetail, String? sourceTitle)? resolveSourceTap,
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
  final Map<int, ({String content, int timestamp})> userCommentMap = {};

  int? get targetContentID => widget.subContentID ?? widget.contentInfo.id;

  int get replyStartFloor =>
    widget.postCommentType == PostCommentType.replyEpComment ? 1 : 2;

  bool checkContentLoading(int? contentID) {
    if (widget.isContentLoading != null) {
      return widget.isContentLoading!(widget.contentModel, contentID);
    }

    return widget.contentModel.isDetailLoading(contentID);
  }

  /// 页面内唯一可读主题色解析入口：未传专题色或启用「跟随主题色」时直接回退到 palette.accent。
  Color? resolveReadableColor(BuildContext context, AppSurfacePalette palette) {
    if (widget.themeColor == null || judgeIsFollowThemeColor(context)) {
      return null;
    }
    return convertFineTuneColor(
      getDetailRenderColor(context, widget.themeColor),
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
      assignOriginalCommentFloors(
        sourceComments,
        startFloor: replyStartFloor,
      );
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
        if (!mounted || content.$2 is! String) return;
        userCommentMap[content.$1 ?? 0] = (
          content: content.$2 as String,
          timestamp: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        );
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

  String? resolveDisplaySourceTitle(D contentDetailData) {
    if (widget.sourceTitle?.trim().isNotEmpty == true) {
      return widget.sourceTitle!.trim();
    }
    final String? resolved = widget.resolveSourceTitle?.call(contentDetailData)?.trim();
    return (resolved != null && resolved.isNotEmpty) ? resolved : null;
  }

  VoidCallback? resolveSourceTapAction(
    BuildContext context,
    D contentDetailData,
    String? displaySourceTitle,
  ) {
    if (widget.onSourceTap != null) return widget.onSourceTap;
    return widget.resolveSourceTap?.call(context, contentDetailData, displaySourceTitle);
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
    final String? displaySourceTitle = resolveDisplaySourceTitle(contentDetailData);
    final VoidCallback? sourceTapAction = resolveSourceTapAction(
      context,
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
                              scaleType: index == 0 ? ScaleType.max : ScaleType.min,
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
                                      displayReadableColor,
                                    );
                                  }

                                  return RepaintBoundary(
                                    child: repliedContent(
                                      contentCommentIndex,
                                      contentDetailData,
                                      displayReadableColor,
                                    ),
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
      assignOriginalCommentFloors(
        currentEpCommentDetails,
        startFloor: replyStartFloor,
      );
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

  Widget repliedContent(
    int contentCommentIndex,
    D? contentDetail,
    Color? displayReadableColor,
  ) {
    final currentEpCommentDetails = resultFilterCommentList[contentCommentIndex];
    if (currentEpCommentDetails.epCommentIndex == null) {
      final List<EpCommentDetails>? sourceComments = contentDetail?.contentRepliedComment;
      final int sourceIndex =
        sourceComments?.indexOf(currentEpCommentDetails) ?? contentCommentIndex;
      final int resolvedIndex = sourceIndex >= 0 ? sourceIndex : contentCommentIndex;
      currentEpCommentDetails.epCommentIndex = '${resolvedIndex + replyStartFloor}';
    }

    return Column(
      children: [
        EpCommentView(
          key: ValueKey(currentEpCommentDetails.commentID),
          commentData: currentEpCommentDetails,
          viewConfig: EpCommentViewConfig(
            contentID: currentEpCommentDetails.contentID ?? widget.contentInfo.id ?? 0,
            postCommentType: widget.postCommentType,
            onUpdateComment: (content) {
              if (content != null) {
                context.read<IndexModel>().updateUserCommentMap(
                  currentEpCommentDetails.commentID ?? 0,
                  content,
                );
              } else {
                removeCommentAction(
                  contentCommentIndex,
                  currentEpCommentDetails,
                  displayReadableColor,
                  isNewUserComment: false,
                );
              }
            },
            authorID: contentDetail?.userInformation?.userID,
            readableThemeColor: displayReadableColor,
          ),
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
    Color? displayReadableColor,
  ) {
    final D? contentDetail = widget.contentModel.contentDetailData[targetContentID] as D?;
    final int commentListCount = contentDetail?.contentRepliedComment?.length ?? 0;
    final int localIndex = contentCommentIndex - resultFilterCommentList.length;

    if (localIndex < 0 || localIndex >= userCommentMap.length) {
      return const SizedBox.shrink();
    }

    final int newFloor = commentListCount + localIndex + replyStartFloor;

    final int newCommentID = userCommentMap.keys.elementAt(localIndex);
    final entry = userCommentMap[newCommentID]!;

    final currentEpCommentDetails = EpCommentDetails()
      ..userInformation = AccountModel.loginedUserInformations.userInformation
      ..contentID = contentInfo.id
      ..commentID = newCommentID
      ..comment = entry.content
      ..epCommentIndex = '$newFloor'
      ..commentTimeStamp = entry.timestamp;

    return fadeSizeTransition(
      animation: animation,
      child: Column(
        children: [
          EpCommentView(
            commentData: currentEpCommentDetails,
            viewConfig: EpCommentViewConfig(
              contentID: contentInfo.id ?? 0,
              postCommentType: widget.postCommentType,
              onUpdateComment: (content) {
                if (content == null) {
                  removeCommentAction(
                    contentCommentIndex,
                    currentEpCommentDetails,
                    displayReadableColor,
                    isNewUserComment: true,
                  );
                } else {
                  final int targetCommentID = currentEpCommentDetails.commentID ?? 0;
                  userCommentMap[targetCommentID] = (
                    content: content,
                    timestamp: entry.timestamp,
                  );
                  context.read<IndexModel>().updateUserCommentMap(targetCommentID, content);
                }
              },
              readableThemeColor: displayReadableColor,
            ),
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
    Color? displayReadableColor, {
    required bool isNewUserComment,
  }) {
    final accountModel = context.read<AccountModel>();
    final Color snackColor = getCurrentThemeColor(context);

    accountModel.toggleComment(
      contentID: currentEpCommentDetails.contentID,
      commentID: currentEpCommentDetails.commentID,
      actionType: UserContentActionType.delete,
      postCommentType: widget.postCommentType,
      fallbackAction: (message) {
        showRequestSnackBar(
          requestStatus: false,
          message: message,
          backgroundColor: snackColor,
        );
      },
    ).then((resultID) {
      if (!mounted || resultID == 0) return;

      if (isNewUserComment) {
        userCommentMap.remove(currentEpCommentDetails.commentID);
      } else if (
        contentCommentIndex >= 0 &&
        contentCommentIndex < resultFilterCommentList.length
      ) {
        resultFilterCommentList.removeAt(contentCommentIndex);
      }

      animatedSliverListKey.currentState?.removeItem(
        contentCommentIndex,
        duration: const Duration(milliseconds: 300),
        (_, animation) {
          return fadeSizeTransition(
            animation: animation,
            child: EpCommentView(
              commentData: currentEpCommentDetails,
              viewConfig: EpCommentViewConfig(
                contentID: widget.contentInfo.id ?? 0,
                postCommentType: widget.postCommentType,
                readableThemeColor: displayReadableColor,
              ),
            ),
          );
        },
      );
      refreshNotifier.value += 1;
    });
  }
}
