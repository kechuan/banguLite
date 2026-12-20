import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/services/comment_composer_action.dart';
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

  bool isMobilePickerExpanded = false;
  bool isRefreshingTopics = false;
  int activeTopicRequestToken = 0;

  @override
  void dispose() {
    topicScrollController.dispose();
    refreshController.dispose();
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
      if (!mounted || !context.mounted) return;
      final int tokenBefore = activeTopicRequestToken;
      // 使用 duration: null 避免在竖屏收起小组面板的 AnimatedSize 动画期间，
      // 视口尺寸变化触发 goBallistic 把 userOffsetNotifier 提前置为 false，导致 callRefresh 闪退不触发 onRefresh。
      refreshController.callRefresh(
        scrollController: topicScrollController,
        duration: null,
        overOffset: 6,
      );
      if (activeTopicRequestToken == tokenBefore) {
        loadUIGroupTopics(context, isRefresh: true);
      }
    });
  }

  void selectAllGroups(BuildContext context) {
    final groupsModel = context.read<GroupsModel>();
    final bool wasSelected = groupsModel.selectedGroupInfo != null;

    groupsModel.selectGroup(null);

    if (wasSelected || isMobilePickerExpanded) {
      setState(() {
        if (wasSelected) isRefreshingTopics = true;
        isMobilePickerExpanded = false;
      });
    }

    if (wasSelected) {
      triggerTopicsRefresh(context);
    }
  }

  void selectGroup(BuildContext context, GroupInfo group) {
    final groupsModel = context.read<GroupsModel>();
    final bool isSwitchingGroup = groupsModel.selectedGroupInfo?.groupName != group.groupName;

    groupsModel.selectGroup(group);

    if (isSwitchingGroup || isMobilePickerExpanded) {
      setState(() {
        if (isSwitchingGroup) isRefreshingTopics = true;
        isMobilePickerExpanded = false;
      });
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

    openCommentComposerAction(
      context,
      contentID: selectedGroup.groupName,
      draftKey: selectedGroup.groupID,
      titleText: '在 ${selectedGroup.groupTitle} 发布帖子',
      postCommentType: PostCommentType.postGroupTopic,
      showLoadingSnackBar: true,
      showSuccessSnackBar: false,
      notLoggedInMessage: '请先登录以发布内容',
      onSendMessage: (result) {
        if (!mounted || result.$1 == null || result.$2 is! (String, String)) return;
        final (String title, _) = result.$2 as (String, String);
        Navigator.pushNamed(
          context,
          Routes.groupTopic,
          arguments: {
            'groupsModel': groupsModel,
            'groupTopicInfo': GroupTopicInfo()
              ..createdTime = DateTime.now().millisecondsSinceEpoch
              ..contentTitle = title
              ..topicID = result.$1!
              ..userInformation = AccountModel.loginedUserInformations.userInformation
              ..groupInfo = selectedGroup,
            'themeColor': getCurrentThemeColor(context),
          },
        );
      },
    );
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
      setState(() => isRefreshingTopics = true);
    }

    final Iterable<dynamic> currentItems =
      isAllGroupsMode ?
      interceptSelectedSurfTimelineType(
        timelineFlowModel.timelinesData,
        bangumiSurfTimelineType: BangumiSurfTimelineType.group,
      ) :
      groupsModel.contentListData;

    final int initialLength = isRefresh ? 0 : currentItems.length;

    bool result = false;
    try {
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
    } finally {
      if (mounted && requestToken == activeTopicRequestToken && isRefreshingTopics) {
        setState(() => isRefreshingTopics = false);
      }
    }

    if (!context.mounted || requestToken != activeTopicRequestToken) return;

    if (!result && !isRefresh) {
      fadeToaster(
        color: getCurrentThemeColor(context),
        context: context,
        message: '没有更多内容了',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final double viewportWidth = MediaQuery.sizeOf(context).width;

    return ChangeNotifierProvider(
      key: ValueKey(widget.selectedGroupInfo?.groupName),
      create: (context) {
        final GroupInfo? initialGroup = resolveInitialGroupInfo(
          context,
          widget.selectedGroupInfo,
        );
        return GroupsModel(
          subjectID: 'groupsTopic',
          selectedGroupInfo: initialGroup,
          autoLoadGroups: true,
        );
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
            body: Consumer2<GroupsModel, TimelineFlowModel>(
              builder: (context, groupsModel, timelineFlowModel, _) {
                final GroupInfo? selectedGroup = groupsModel.selectedGroupInfo;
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

                final Widget feedView = SocialHubFeedList(
                  refreshController: refreshController,
                  scrollController: topicScrollController,
                  refreshOnStart: true,
                  isRefreshing: isRefreshingTopics,
                  items: topicItems,
                  onRefresh: () => loadUIGroupTopics(context, isRefresh: true),
                  onLoadMore: () => loadUIGroupTopics(context),
                  tileConfigBuilder: (_, _) => BangumiTimelineTileUIConfig(
                    hideSource: selectedGroup != null,
                    onSourceTap: (details) => selectGroupFromSource(context, details),
                  ),
                );

                return SocialHubBodyLayout(
                  viewportWidth: viewportWidth,
                  sidebarOnLeft: true,
                  sidebarWidth: kSocialHubGroupsSidebarWidth,
                  stretchCrossAxis: true,
                  feed: feedView,
                  landscapeHeader: GroupFeedHeaderLandscape(
                    selectedGroup: selectedGroup,
                    isLoggedIn: isLoggedIn,
                    onCompose: () => handleComposeGroupTopic(context),
                  ),
                  portraitHeader: Column(
                    spacing: 12,
                    children: [
                      GroupFeedHeaderPortrait(
                        selectedGroup: selectedGroup,
                        isLoggedIn: isLoggedIn,
                        isPickerExpanded: isMobilePickerExpanded,
                        onBackHome: () => selectAllGroups(context),
                        onCompose: () => handleComposeGroupTopic(context),
                        onTogglePicker: () => toggleMobilePicker(context),
                      ),

                      AnimatedSize(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topCenter,
                        child:
                          isMobilePickerExpanded ?
                          GroupsSelectView(
                            selectedGroupName: selectedGroup?.groupName,
                            isSidebarLayout: false,
                            onGroupSelected: (group) => selectGroup(context, group),
                          ) :
                          const SizedBox.shrink(),
                      ),
                    ],
                  ),
                  sidebar: GroupsDirectorySidebar(
                    selectedGroup: selectedGroup,
                    onSelectGroup: (group) => selectGroup(context, group),
                    onBackHome: () => selectAllGroups(context),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

/// 小组页宽屏左侧常驻「选择小组」目录面板。
class const GroupsDirectorySidebar({
  super.key,
  required final GroupInfo? selectedGroup,
  required final ValueChanged<GroupInfo> onSelectGroup,
  required final VoidCallback onBackHome,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return AppSurfaceCard(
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
    );
  }
}
