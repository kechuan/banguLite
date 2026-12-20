import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/services/comment_composer_action.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/components/timeline_filter_panel.dart';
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

class BangumiTimelinePageState extends State<BangumiTimelinePage> {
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
    refreshControllers[currentType]?.callRefresh(duration: null, overOffset: 6);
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

    selectCategory(BangumiSurfTimelineType.group.index);
    if (groupTypeNotifier.value != value) {
      groupTypeNotifier.value = value;
    } else {
      refreshControllers[BangumiSurfTimelineType.group]?.callRefresh(
        duration: null,
        overOffset: 6,
      );
    }
  }

  void selectTimelineFilter(BangumiTimelineSortType value) {
    if (value != BangumiTimelineSortType.all && !context.read<AccountModel>().isLogined()) {
      return;
    }

    selectCategory(BangumiSurfTimelineType.timeline.index);
    if (timelineSortTypeNotifier.value != value) {
      timelineSortTypeNotifier.value = value;
    } else {
      refreshControllers[BangumiSurfTimelineType.timeline]?.callRefresh(
        duration: null,
        overOffset: 6,
      );
    }
  }

  void handleComposeTimeline() {
    openCommentComposerAction(
      context,
      contentID: 0,
      titleText: '发表时间线吐槽',
      postCommentType: PostCommentType.postTimeline,
      usePostContentForString: true,
      showSuccessSnackBar: false,
      notLoggedInMessage: '请先登录以发布内容',
      onSendMessage: (result) {
        if (!mounted || result.$1 == null || result.$2 is! String) return;
        Navigator.pushNamed(
          context,
          Routes.timelineChat,
          arguments: {
            'timelineID': result.$1!,
            'message': result.$2 as String,
          },
        );
      },
    );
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
      body: SocialHubBodyLayout(
        viewportWidth: viewportWidth,
        feed: pageView,
        portraitHeader: TimelineCompactFilterBar(
          selectedIndexNotifier: selectedIndexNotifier,
          groupTypeNotifier: groupTypeNotifier,
          timelineSortTypeNotifier: timelineSortTypeNotifier,
          isLoggedIn: isLoggedIn,
          onSelectCategory: selectCategory,
          onSelectGroupFilter: selectGroupFilter,
          onSelectTimelineFilter: selectTimelineFilter,
        ),
        sidebar: SingleChildScrollView(
          child: Column(
            spacing: 12,
            children: [
              TimelineFilterPanel(
                selectedIndexNotifier: selectedIndexNotifier,
                groupTypeNotifier: groupTypeNotifier,
                timelineSortTypeNotifier: timelineSortTypeNotifier,
                isLoggedIn: isLoggedIn,
                onSelectCategory: selectCategory,
                onSelectGroupFilter: selectGroupFilter,
                onSelectTimelineFilter: selectTimelineFilter,
              ),

              if (isLoggedIn)
                SocialHubPrimaryButton(
                  label: '发帖',
                  icon: Icons.edit_outlined,
                  expand: true,
                  onTap: handleComposeTimeline,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
