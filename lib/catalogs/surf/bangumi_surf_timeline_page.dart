import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/lifecycle.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/components/timeline_filter_panel.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:bangu_lite/widgets/views/timeline_list_view.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:ff_annotation_route_core/ff_annotation_route_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

@FFRoute(name: '/Timeline')
class const BangumiTimelinePage({super.key}) extends StatefulWidget {
  @override
  State<BangumiTimelinePage> createState() => BangumiTimelinePageState();
}

class BangumiTimelinePageState extends LifecycleRouteState<BangumiTimelinePage> {
  final ValueNotifier<BangumiSurfGroupType> groupTypeNotifier = ValueNotifier(BangumiSurfGroupType.all);
  final ValueNotifier<BangumiTimelineSortType> timelineSortTypeNotifier = ValueNotifier(BangumiTimelineSortType.all);
  final ValueNotifier<int> selectedIndexNotifier = ValueNotifier(BangumiSurfTimelineType.all.index);

  final PageController timelinePageController = PageController();

  late final Map<BangumiSurfTimelineType, EasyRefreshController> refreshControllers;

  @override
  void initState() {
    super.initState();

    refreshControllers = {
      for (final type in BangumiSurfTimelineType.values) type: EasyRefreshController(),
    };
  }

  @override
  void dispose() {
    timelinePageController.dispose();
    groupTypeNotifier.dispose();
    timelineSortTypeNotifier.dispose();
    selectedIndexNotifier.dispose();
    for (final controller in refreshControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void triggerCurrentRefresh() {
    final currentType = BangumiSurfTimelineType.values[selectedIndexNotifier.value];
    refreshControllers[currentType]?.callRefresh();
  }

  void selectCategory(int newIndex) {
    selectedIndexNotifier.value = newIndex;

    if (!timelinePageController.hasClients) return;
    final double currentPage = timelinePageController.page ?? 0;

    if ((newIndex - currentPage).abs().toInt() > 1) {
      timelinePageController.jumpToPage(newIndex);
    } else {
      timelinePageController.animateToPage(
        newIndex,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void selectGroupFilter(BangumiSurfGroupType value) {
    if (value != BangumiSurfGroupType.all && !context.read<AccountModel>().isLogined()) {
      return;
    }

    final int groupIndex = BangumiSurfTimelineType.group.index;
    selectCategory(groupIndex);
    groupTypeNotifier.value = value;

    Future.delayed(const Duration(milliseconds: 200), () {
      if (!mounted) return;
      refreshControllers[BangumiSurfTimelineType.group]?.callRefresh();
    });
  }

  void selectTimelineFilter(BangumiTimelineSortType value) {
    if (value != BangumiTimelineSortType.all && !context.read<AccountModel>().isLogined()) {
      return;
    }

    final int timelineIndex = BangumiSurfTimelineType.timeline.index;
    selectCategory(timelineIndex);
    timelineSortTypeNotifier.value = value;

    Future.delayed(const Duration(milliseconds: 200), () {
      if (!mounted) return;
      refreshControllers[BangumiSurfTimelineType.timeline]?.callRefresh();
    });
  }

  void handleComposeTimeline() {
    final accountModel = context.read<AccountModel>();
    final indexModel = context.read<IndexModel>();

    void invokeRequestSnackBar({String? message, bool? requestStatus}) => showRequestSnackBar(
      message: message,
      requestStatus: requestStatus,
      backgroundColor: getCurrentThemeColor(context),
    );

    Future<int> invokeSendComment(String message) => accountModel.postContent(
      content: message,
      postContentType: PostCommentType.postTimeline,
      actionType: UserContentActionType.post,
      fallbackAction: (errorMessage) => invokeRequestSnackBar(
        message: errorMessage,
        requestStatus: false,
      ),
    );

    void onPostContent(int timelineID, String message) => Navigator.pushNamed(
      context,
      Routes.timelineChat,
      arguments: {
        'timelineID': timelineID,
        'message': message,
      },
    );

    Navigator.pushNamed(
      context,
      Routes.sendComment,
      arguments: {
        'contentID': 0,
        'postCommentType': PostCommentType.postTimeline,
        'title': '发表时间线吐槽',
        'preservationContent': indexModel.draftContent[0],
      },
    ).then((content) async {
      if (content is String) {
        final int resultID = await invokeSendComment(content);
        debugPrint('[PostContent] sendMessageResultID:$resultID SendContent: $content');
        if (mounted && resultID != 0) {
          onPostContent(resultID, content);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final accountModel = context.watch<AccountModel>();
    final palette = AppSurfacePalette.of(context);
    final double viewportWidth = MediaQuery.sizeOf(context).width;
    final bool isWide = viewportWidth >= kSocialHubWideBreakpoint;
    final bool isLoggedIn = accountModel.isLogined();

    final Widget pageView = PageView.builder(
      itemCount: BangumiSurfTimelineType.values.length,
      controller: timelinePageController,
      onPageChanged: (value) {
        selectedIndexNotifier.value = value;
      },
      itemBuilder: (_, timelineIndex) {
        final type = BangumiSurfTimelineType.values[timelineIndex];
        return BangumiTimelineContentView(
          currentTimelineSurfType: type,
          groupTypeNotifier: groupTypeNotifier,
          timelineSortTypeNotifier: timelineSortTypeNotifier,
          timelineViewEasyRefreshController: refreshControllers[type]!,
        );
      },
    );

    return Scaffold(
      backgroundColor: palette.canvas,
      appBar: SocialHubAppBar(
        activeHub: BangumiSocialHubType.timeline,
        title: '浏览时间线',
        onRefresh: triggerCurrentRefresh,
      ),
      floatingActionButton:
        (!isWide && isLoggedIn) ?
        SocialHubPrimaryButton(
          label: '发帖',
          icon: Icons.edit_outlined,
          onTap: handleComposeTimeline,
        ) :
        null,
      body:
        isWide ?
        TimelineLandscape(
          viewportWidth: viewportWidth,
          isLoggedIn: isLoggedIn,
          feedView: pageView,
          selectedIndexNotifier: selectedIndexNotifier,
          groupTypeNotifier: groupTypeNotifier,
          timelineSortTypeNotifier: timelineSortTypeNotifier,
          onSelectCategory: selectCategory,
          onSelectGroupFilter: selectGroupFilter,
          onSelectTimelineFilter: selectTimelineFilter,
          onCompose: handleComposeTimeline,
        ) :
        TimelinePortrait(
          isLoggedIn: isLoggedIn,
          feedView: pageView,
          selectedIndexNotifier: selectedIndexNotifier,
          groupTypeNotifier: groupTypeNotifier,
          timelineSortTypeNotifier: timelineSortTypeNotifier,
          onSelectCategory: selectCategory,
          onSelectGroupFilter: selectGroupFilter,
          onSelectTimelineFilter: selectTimelineFilter,
        ),
    );
  }
}

/// 时间线宽屏 1-1 正式布局：左侧纯内容外层容器 + 右侧可展开分类筛选面板与等宽扁平「发帖」按钮。
class const TimelineLandscape({
  super.key,
  required final double viewportWidth,
  required final bool isLoggedIn,
  required final Widget feedView,
  required final ValueNotifier<int> selectedIndexNotifier,
  required final ValueNotifier<BangumiSurfGroupType> groupTypeNotifier,
  required final ValueNotifier<BangumiTimelineSortType> timelineSortTypeNotifier,
  required final ValueChanged<int> onSelectCategory,
  required final ValueChanged<BangumiSurfGroupType> onSelectGroupFilter,
  required final ValueChanged<BangumiTimelineSortType> onSelectTimelineFilter,
  required final VoidCallback onCompose,
}) extends StatelessWidget {

  @override
  Widget build(BuildContext context) {
    final double hPad = indexHorizontalPadding(viewportWidth);

    return Padding(
      padding: EdgeInsetsDirectional.symmetric(horizontal: hPad) + PaddingV16,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 24,
        children: [
          Expanded(
            child: AppSurfaceCard(
              padding: Padding16,
              elevated: true,
              child: feedView,
            ),
          ),

          SizedBox(
            width: kSocialHubSidebarWidth,
            child: SingleChildScrollView(
              child: Column(
                spacing: 12,
                children: [
                  TimelineFilterPanel(
                    selectedIndexNotifier: selectedIndexNotifier,
                    groupTypeNotifier: groupTypeNotifier,
                    timelineSortTypeNotifier: timelineSortTypeNotifier,
                    isLoggedIn: isLoggedIn,
                    onSelectCategory: onSelectCategory,
                    onSelectGroupFilter: onSelectGroupFilter,
                    onSelectTimelineFilter: onSelectTimelineFilter,
                  ),

                  if (isLoggedIn)
                    SocialHubPrimaryButton(
                      label: '发帖',
                      icon: Icons.edit_outlined,
                      expand: true,
                      onTap: onCompose,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 时间线窄屏移动端布局：外层 surface 容器包裹顶部水平筛选栏 + 淡分割线 + 内嵌帖子流。
class const TimelinePortrait({
  super.key,
  required final bool isLoggedIn,
  required final Widget feedView,
  required final ValueNotifier<int> selectedIndexNotifier,
  required final ValueNotifier<BangumiSurfGroupType> groupTypeNotifier,
  required final ValueNotifier<BangumiTimelineSortType> timelineSortTypeNotifier,
  required final ValueChanged<int> onSelectCategory,
  required final ValueChanged<BangumiSurfGroupType> onSelectGroupFilter,
  required final ValueChanged<BangumiTimelineSortType> onSelectTimelineFilter,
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
            TimelineCompactFilterBar(
              selectedIndexNotifier: selectedIndexNotifier,
              groupTypeNotifier: groupTypeNotifier,
              timelineSortTypeNotifier: timelineSortTypeNotifier,
              isLoggedIn: isLoggedIn,
              onSelectCategory: onSelectCategory,
              onSelectGroupFilter: onSelectGroupFilter,
              onSelectTimelineFilter: onSelectTimelineFilter,
            ),

            const SocialHubDivider(),

            Expanded(child: feedView),
          ],
        ),
      ),
    );
  }
}
