import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/get.dart';
@FFAutoImport()
import 'package:bangu_lite/models/informations/subjects/group_details.dart';
import 'package:bangu_lite/models/informations/subjects/group_topic_info.dart';
import 'package:bangu_lite/models/informations/surf/surf_timeline_details.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/groups_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/models/providers/timeline_flow_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/group_feed_header.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_timeline_tile.dart';
import 'package:bangu_lite/widgets/fragments/refresh_indicator.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:bangu_lite/widgets/views/groups_select_view.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:ff_annotation_route_core/ff_annotation_route_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

@FFRoute(name: '/Groups')
class const BangumiGroupsPage({
  super.key,
  final GroupInfo? selectedGroupInfo,
}) extends StatefulWidget {
  @override
  State<BangumiGroupsPage> createState() => BangumiGroupsPageState();
}

class BangumiGroupsPageState extends State<BangumiGroupsPage> {
  final ScrollController topicScrollController = ScrollController();
  final EasyRefreshController refreshController = EasyRefreshController();
  final ValueNotifier<int> allTopicsRefreshNotifier = ValueNotifier(0);

  bool isMobilePickerExpanded = false;
  bool isRefreshingTopics = false;
  int activeTopicRequestToken = 0;

  @override
  void dispose() {
    topicScrollController.dispose();
    refreshController.dispose();
    allTopicsRefreshNotifier.dispose();
    super.dispose();
  }

  /// 触发可见的下拉刷新指示器，并由 EasyRefresh 统一执行 loadUIGroupTopics。
  void triggerTopicsRefresh(BuildContext context) {
    if (topicScrollController.hasClients && topicScrollController.offset > 0) {
      topicScrollController.jumpTo(0);
    }

    final IndicatorMode? currentMode = refreshController.headerState?.mode;
    final bool headerBusy = currentMode != null &&
      currentMode != IndicatorMode.inactive &&
      currentMode != IndicatorMode.done;

    if (headerBusy) {
      loadUIGroupTopics(context, isRefresh: true);
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      refreshController.callRefresh(scrollController: topicScrollController);
    });
  }

  void selectAllGroups(BuildContext context) {
    final groupsModel = context.read<GroupsModel>();
    final bool wasSelected = groupsModel.selectedGroupInfo != null;

    groupsModel.selectedGroupInfo = null;
    if (wasSelected) {
      isRefreshingTopics = true;
    }
    groupsModel.notifyGroupDataChanged();

    if (isMobilePickerExpanded) {
      setState(() => isMobilePickerExpanded = false);
    }

    if (wasSelected) {
      triggerTopicsRefresh(context);
    }
  }

  void selectGroup(BuildContext context, GroupInfo group) {
    final groupsModel = context.read<GroupsModel>();
    final String? previousGroupName = groupsModel.selectedGroupInfo?.groupName;
    final bool isSwitchingGroup = previousGroupName != group.groupName;

    if (isSwitchingGroup) {
      groupsModel.contentListData.clear();
      isRefreshingTopics = true;
    }
    groupsModel.selectedGroupInfo = group;
    groupsModel.notifyGroupDataChanged();

    if (isMobilePickerExpanded) {
      setState(() => isMobilePickerExpanded = false);
    }

    triggerTopicsRefresh(context);
  }

  /// 在小组页内点击帖子来源小组时，就地切换当前选中小组，不再 push 新的小组页面。
  void selectGroupFromSource(BuildContext context, SurfTimelineDetails details) {
    if (details.bangumiSurfTimelineType != BangumiSurfTimelineType.group) return;
    final String? groupName = details.sourceID?.toString();
    if (groupName == null || groupName.isEmpty) return;

    final groupsModel = context.read<GroupsModel>();
    final timelineFlowModel = context.read<TimelineFlowModel>();
    final GroupInfo resolvedGroup =
      groupsModel.findGroupByName(groupName) ??
      timelineFlowModel.groupInfoCache[groupName] ??
      (GroupInfo()
        ..groupName = groupName
        ..groupTitle = details.sourceTitle);

    selectGroup(context, resolvedGroup);
  }

  GroupInfo? resolveInitialGroupInfo(BuildContext context, GroupInfo? incoming) {
    if (incoming == null) return null;
    final bool hasAvatar = incoming.groupAvatar?.trim().isNotEmpty == true;
    if (hasAvatar && incoming.membersCount != null) return incoming;

    final GroupInfo? cached =
      incoming.groupName != null ?
      context.read<TimelineFlowModel>().groupInfoCache[incoming.groupName!] :
      null;
    if (cached == null) return incoming;

    return GroupInfo(id: incoming.groupID ?? cached.groupID)
      ..groupName = incoming.groupName ?? cached.groupName
      ..groupTitle =
        incoming.groupTitle?.trim().isNotEmpty == true ?
        incoming.groupTitle :
        cached.groupTitle
      ..groupAvatar = hasAvatar ? incoming.groupAvatar : cached.groupAvatar
      ..membersCount = incoming.membersCount ?? cached.membersCount
      ..accessible = incoming.accessible ?? cached.accessible;
  }

  void toggleMobilePicker(BuildContext context) {
    final groupsModel = context.read<GroupsModel>();
    if (
      !isMobilePickerExpanded &&
      (groupsModel.groupsData[BangumiSurfGroupType.all]?.isEmpty ?? true)
    ) {
      groupsModel.loadGroups();
    }
    setState(() => isMobilePickerExpanded = !isMobilePickerExpanded);
  }

  void handleComposeGroupTopic(BuildContext context) {
    final indexModel = context.read<IndexModel>();
    final accountModel = context.read<AccountModel>();
    final groupsModel = context.read<GroupsModel>();
    final GroupInfo? selectedGroup = groupsModel.selectedGroupInfo;

    if (selectedGroup == null || selectedGroup.groupName == null) {
      fadeToaster(
        color: getCurrentThemeColor(context),
        context: context,
        message: '请先选择对应的小组',
      );
      return;
    }

    if (!accountModel.isLogined()) {
      fadeToaster(
        color: getCurrentThemeColor(context),
        context: context,
        message: '请先登录以发布内容',
      );
      return;
    }

    void invokeRequestSnackBar({String? message, bool? requestStatus}) => showRequestSnackBar(
      message: message,
      requestStatus: requestStatus,
      backgroundColor: getCurrentThemeColor(context),
    );

    Future<int> invokeSendComment((String, String) message) => accountModel.postContent(
      subjectID: selectedGroup.groupName,
      title: message.$1,
      content: message.$2,
      postContentType: PostCommentType.postGroupTopic,
      actionType: UserContentActionType.post,
      fallbackAction: (errorMessage) => invokeRequestSnackBar(
        message: errorMessage,
        requestStatus: false,
      ),
    );

    void onPostContent(int resultID, (String, String) message) => Navigator.pushNamed(
      context,
      Routes.groupTopic,
      arguments: {
        'groupsModel': groupsModel,
        'groupTopicInfo': GroupTopicInfo()
          ..createdTime = DateTime.now().millisecondsSinceEpoch
          ..contentTitle = message.$1
          ..topicID = resultID
          ..userInformation = AccountModel.loginedUserInformations.userInformation
          ..groupInfo = selectedGroup,
        'themeColor': getCurrentThemeColor(context),
      },
    );

    Navigator.pushNamed(
      context,
      Routes.sendComment,
      arguments: {
        'contentID': selectedGroup.groupName,
        'postCommentType': PostCommentType.postGroupTopic,
        'title': '在 ${selectedGroup.groupTitle} 发布帖子',
        'preservationContent': indexModel.draftContent[selectedGroup.groupID],
      },
    ).then((content) async {
      if (content is (String, String)) {
        invokeRequestSnackBar();
        final int result = await invokeSendComment(content);
        debugPrint('[PostContent] sendMessageResult:$result SendContent: $content');
        if (mounted && result != 0) {
          onPostContent(result, content);
        }
      }
    });
  }

  Future<void> loadUIGroupTopics(
    BuildContext context, {
    bool isRefresh = false,
  }) async {
    final timelineFlowModel = context.read<TimelineFlowModel>();
    final groupsModel = context.read<GroupsModel>();
    final bool isAllGroupsMode = groupsModel.selectedGroupInfo == null;
    final int requestToken = ++activeTopicRequestToken;

    if (isRefresh && !isRefreshingTopics) {
      isRefreshingTopics = true;
      allTopicsRefreshNotifier.value += 1;
    }

    final Iterable<dynamic> currentItems =
      isAllGroupsMode ?
      interceptSelectedSurfTimelineType(
        timelineFlowModel.timelinesData,
        bangumiSurfTimelineType: BangumiSurfTimelineType.group,
      ) :
      groupsModel.contentListData;

    final int initialLength = isRefresh ? 0 : currentItems.length;

    bool result;
    if (isAllGroupsMode) {
      timelineFlowModel.requestTimelineFuture = null;
      result = await timelineFlowModel.requestSelectedTimeLineType(
        BangumiSurfTimelineType.group,
        queryParameters:
          isRefresh ?
          null :
          [BangumiQuerys.groupsTopicsQuery(offset: initialLength)],
        fallbackAction: (message) => showRequestSnackBar(
          requestStatus: false,
          message: message,
          backgroundColor: getCurrentThemeColor(context),
        ),
      );
    } else {
      result = await groupsModel.loadGroupTopics(offset: initialLength);
    }

    if (!context.mounted || requestToken != activeTopicRequestToken) return;

    isRefreshingTopics = false;

    if (!result && !isRefresh) {
      fadeToaster(
        color: getCurrentThemeColor(context),
        context: context,
        message: '没有更多内容了',
      );
    }

    allTopicsRefreshNotifier.value += 1;
    groupsModel.notifyGroupDataChanged();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final double viewportWidth = MediaQuery.sizeOf(context).width;
    final bool isWide = viewportWidth >= kSocialHubWideBreakpoint;

    return ChangeNotifierProvider(
      key: ValueKey(widget.selectedGroupInfo?.groupName),
      create: (context) {
        final GroupInfo? initialGroup = resolveInitialGroupInfo(
          context,
          widget.selectedGroupInfo,
        );
        final model = GroupsModel(
          subjectID: 'groupsTopic',
          selectedGroupInfo: initialGroup,
        );
        // GroupsModel 构造仅在未选定小组时自动拉取目录；选定小组进入时补拉一次以填充侧边栏并补全头像/成员数
        if (initialGroup?.groupName != null) {
          model.loadGroups();
        }
        return model;
      },
      child: Builder(
        builder: (context) {
          final bool isLoggedIn = context.watch<AccountModel>().isLogined();

          return Scaffold(
            backgroundColor: palette.canvas,
            appBar: SocialHubAppBar(
              activeHub: BangumiSocialHubType.group,
              title: 'Bangumi 小组',
              onRefresh: () => triggerTopicsRefresh(context),
            ),
            body: Consumer<GroupsModel>(
              builder: (context, groupsModel, _) {
                final GroupInfo? selectedGroup = groupsModel.selectedGroupInfo;
                final Widget feedView = GroupTopicsFeedView(
                  selectedGroup: selectedGroup,
                  refreshController: refreshController,
                  scrollController: topicScrollController,
                  refreshNotifier: allTopicsRefreshNotifier,
                  isRefreshing: isRefreshingTopics,
                  onRefresh: () => loadUIGroupTopics(context, isRefresh: true),
                  onLoadMore: () => loadUIGroupTopics(context),
                  onSourceTap: (details) => selectGroupFromSource(context, details),
                );

                return
                  isWide ?
                  GroupsLandscape(
                    viewportWidth: viewportWidth,
                    selectedGroup: selectedGroup,
                    isLoggedIn: isLoggedIn,
                    feedView: feedView,
                    onSelectGroup: (group) => selectGroup(context, group),
                    onBackHome: () => selectAllGroups(context),
                    onCompose: () => handleComposeGroupTopic(context),
                  ) :
                  GroupsPortrait(
                    selectedGroup: selectedGroup,
                    isLoggedIn: isLoggedIn,
                    isPickerExpanded: isMobilePickerExpanded,
                    feedView: feedView,
                    onSelectGroup: (group) => selectGroup(context, group),
                    onBackHome: () => selectAllGroups(context),
                    onCompose: () => handleComposeGroupTopic(context),
                    onTogglePicker: () => toggleMobilePicker(context),
                  );
              },
            ),
          );
        },
      ),
    );
  }
}

/// 小组页宽屏双栏布局：左侧常驻「选择小组」目录 + 右侧统一外层容器包裹头部与话题流。
class const GroupsLandscape({
  super.key,
  required final double viewportWidth,
  required final GroupInfo? selectedGroup,
  required final bool isLoggedIn,
  required final Widget feedView,
  required final ValueChanged<GroupInfo> onSelectGroup,
  required final VoidCallback onBackHome,
  required final VoidCallback onCompose,
}) extends StatelessWidget {

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final double hPad = indexHorizontalPadding(viewportWidth);

    return Padding(
      padding: EdgeInsetsDirectional.symmetric(horizontal: hPad) + PaddingV16,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 24,
        children: [
          SizedBox(
            width: kSocialHubGroupsSidebarWidth,
            child: AppSurfaceCard(
              padding: Padding16,
              elevated: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    spacing: 6,
                    children: [
                      ScalableText(
                        '选择小组',
                        style: TextStyle(
                          fontSize: AppFontSize.s16,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),

                      if (selectedGroup != null)
                        GroupBackHomeButton(onTap: onBackHome),
                    ],
                  ),

                  Expanded(
                    child: GroupsSelectView(
                      selectedGroupName: selectedGroup?.groupName,
                      isSidebarLayout: true,
                      onGroupSelected: onSelectGroup,
                    ),
                  ),
                ],
              ),
            ),
          ),

          Expanded(
            child: AppSurfaceCard(
              padding: Padding16,
              elevated: true,
              child: Column(
                spacing: 12,
                children: [
                  GroupFeedHeaderLandscape(
                    selectedGroup: selectedGroup,
                    isLoggedIn: isLoggedIn,
                    onCompose: onCompose,
                  ),

                  const SocialHubDivider(),

                  Expanded(child: feedView),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 小组页窄屏单栏布局：统一外层容器包裹可展开小组切换面板 + 淡分割线 + 内嵌话题流。
class const GroupsPortrait({
  super.key,
  required final GroupInfo? selectedGroup,
  required final bool isLoggedIn,
  required final bool isPickerExpanded,
  required final Widget feedView,
  required final ValueChanged<GroupInfo> onSelectGroup,
  required final VoidCallback onBackHome,
  required final VoidCallback onCompose,
  required final VoidCallback onTogglePicker,
}) extends StatelessWidget {

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: Padding12,
      child: AppSurfaceCard(
        padding: Padding12,
        elevated: true,
        child: Column(
          spacing: 12,
          children: [
            GroupFeedHeaderPortrait(
              selectedGroup: selectedGroup,
              isLoggedIn: isLoggedIn,
              isPickerExpanded: isPickerExpanded,
              onBackHome: onBackHome,
              onCompose: onCompose,
              onTogglePicker: onTogglePicker,
            ),

            AnimatedSize(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child:
                isPickerExpanded ?
                GroupsSelectView(
                  selectedGroupName: selectedGroup?.groupName,
                  isSidebarLayout: false,
                  onGroupSelected: onSelectGroup,
                ) :
                const SizedBox.shrink(),
            ),

            const SocialHubDivider(),

            Expanded(child: feedView),
          ],
        ),
      ),
    );
  }
}

/// 小组话题列表视图（承载 EasyRefresh 与连续 ScrollPosition，避免切组时打断刷新指示器动画）。
class const GroupTopicsFeedView({
  super.key,
  required final GroupInfo? selectedGroup,
  required final EasyRefreshController refreshController,
  required final ScrollController scrollController,
  required final ValueNotifier<int> refreshNotifier,
  required final bool isRefreshing,
  required final Future<void> Function() onRefresh,
  required final Future<void> Function() onLoadMore,
  required final ValueChanged<SurfTimelineDetails> onSourceTap,
}) extends StatelessWidget {

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final timelineFlowModel = context.read<TimelineFlowModel>();
    final groupsModel = context.read<GroupsModel>();

    return EasyRefresh(
      controller: refreshController,
      scrollController: scrollController,
      header: const TextHeader(),
      footer: const TextFooter(),
      callRefreshOverOffset: 15,
      callLoadOverOffset: 15,
      refreshOnStart: true,
      onRefresh: onRefresh,
      onLoad: onLoadMore,
      child: ValueListenableBuilder<int>(
        valueListenable: refreshNotifier,
        builder: (_, _, _) {
          final List<SurfTimelineDetails> topicItems = (
            selectedGroup == null ?
            interceptSelectedSurfTimelineType(
              timelineFlowModel.timelinesData,
              bangumiSurfTimelineType: BangumiSurfTimelineType.group,
            ) :
            loadSurfTimelineDetails(
              groupsModel.contentListData,
              bangumiSurfTimelineType: BangumiSurfTimelineType.group,
            )
          ).toList();

          return ListView.separated(
            controller: scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 12),
            itemCount: topicItems.isEmpty ? 1 : topicItems.length,
            separatorBuilder: (_, _) => const SizedBox(height: 6),
            itemBuilder: (_, index) {
              if (topicItems.isEmpty) {
                if (isRefreshing) {
                  return const SizedBox(height: 120);
                }

                return Padding(
                  padding: PaddingV24,
                  child: Center(
                    child: ScalableText(
                      '¯\\_(ツ)_/¯',
                      style: TextStyle(
                        fontSize: AppFontSize.s16,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                );
              }

              return MultiProvider(
                providers: [
                  Provider<SurfTimelineDetails>.value(value: topicItems[index]),
                  Provider<BangumiTimelineTileUIConfig>.value(
                    value: BangumiTimelineTileUIConfig(
                      hideSource: selectedGroup != null,
                      onSourceTap: onSourceTap,
                    ),
                  ),
                ],
                child: const BangumiTimelineTile(),
              );
            },
          );
        },
      ),
    );
  }
}
