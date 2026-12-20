import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/informations/surf/surf_timeline_details.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/timeline_flow_model.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class const BangumiTimelineContentView({
  super.key,
  required final BangumiSurfTimelineType currentTimelineSurfType,
  required final ValueNotifier<BangumiSurfGroupType> groupTypeNotifier,
  required final ValueNotifier<BangumiTimelineSortType> timelineSortTypeNotifier,
  required final EasyRefreshController timelineViewEasyRefreshController,
}) extends StatefulWidget {
  @override
  State<BangumiTimelineContentView> createState() => BangumiTimelineContentViewState();
}

class BangumiTimelineContentViewState extends State<BangumiTimelineContentView>
    with AutomaticKeepAliveClientMixin {
  final ScrollController scrollController = ScrollController();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    if (widget.currentTimelineSurfType == BangumiSurfTimelineType.group) {
      widget.groupTypeNotifier.addListener(handleSubFilterChanged);
    } else if (widget.currentTimelineSurfType == BangumiSurfTimelineType.timeline) {
      widget.timelineSortTypeNotifier.addListener(handleSubFilterChanged);
    }
  }

  void handleSubFilterChanged() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.timelineViewEasyRefreshController.callRefresh(
        scrollController: scrollController,
        duration: null,
        overOffset: 6,
      );
    });
  }

  @override
  void dispose() {
    if (widget.currentTimelineSurfType == BangumiSurfTimelineType.group) {
      widget.groupTypeNotifier.removeListener(handleSubFilterChanged);
    } else if (widget.currentTimelineSurfType == BangumiSurfTimelineType.timeline) {
      widget.timelineSortTypeNotifier.removeListener(handleSubFilterChanged);
    }
    scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final timelineFlowModel = context.watch<TimelineFlowModel>();
    final currentTimelineTypeDetails = interceptSelectedSurfTimelineType(
      timelineFlowModel.timelinesData,
      bangumiSurfTimelineType: widget.currentTimelineSurfType,
    ).toList()
      ..sort(
        (prev, next) => next.updatedAt?.compareTo(prev.updatedAt ?? 0) ?? 0,
      );

    return SocialHubFeedList(
      refreshController: widget.timelineViewEasyRefreshController,
      scrollController: scrollController,
      triggerAxis: Axis.vertical,
      refreshOnStart: currentTimelineTypeDetails.isEmpty,
      items: currentTimelineTypeDetails,
      emptySubtitle: '下拉刷新或切换其他分类查看动态',
      onRefresh: () => loadTimelineContent(context),
      onLoadMore: () => loadTimelineContent(context, isAppend: true),
    );
  }

  Future<void> loadTimelineContent(
    BuildContext context, {
    bool? isAppend,
  }) async {
    final timelineFlowModel = context.read<TimelineFlowModel>();
    final accountModel = context.read<AccountModel>();

    timelineFlowModel.requestTimelineFuture = null;

    void invokeToaster({String? message}) => fadeToaster(
      color: getCurrentThemeColor(context),
      context: context,
      message: message ?? '没有更多内容了',
    );

    if (!accountModel.isLogined()) {
      final bool requiresLogin =
        (
          widget.currentTimelineSurfType == BangumiSurfTimelineType.group &&
          widget.groupTypeNotifier.value != BangumiSurfGroupType.all
        ) ||
        (
          widget.currentTimelineSurfType == BangumiSurfTimelineType.timeline &&
          widget.timelineSortTypeNotifier.value != BangumiTimelineSortType.all
        );
      if (requiresLogin) {
        invokeToaster(message: '登录以获取更多内容');
        return;
      }
    }

    List<Map<String, dynamic>> queryParameters = [];

    final selectedSurfTypeTimelines = interceptSelectedSurfTimelineType(
      timelineFlowModel.timelinesData,
      bangumiSurfTimelineType: widget.currentTimelineSurfType,
    );

    final latestSelectedSurfTypeTimeline =
      selectedSurfTypeTimelines.isEmpty ?
      null :
      selectedSurfTypeTimelines.reduce(
        (prev, next) => (prev.updatedAt ?? 0) > (next.updatedAt ?? 0) ? prev : next,
      );

    if (isAppend == true) {
      switch (widget.currentTimelineSurfType) {
        case BangumiSurfTimelineType.all:
          queryParameters = [
            BangumiQuerys.topicsQuery..['offset'] = selectedSurfTypeTimelines.length,
            BangumiQuerys.groupsTopicsQuery(
              mode: widget.groupTypeNotifier.value,
              offset: selectedSurfTypeTimelines.length,
            ),
            BangumiQuerys.timelineQuery(
              mode: widget.timelineSortTypeNotifier.value,
              until: latestSelectedSurfTypeTimeline?.detailID ?? 0,
            ),
          ];

        case BangumiSurfTimelineType.subject:
          queryParameters = [
            BangumiQuerys.topicsQuery..['offset'] = selectedSurfTypeTimelines.length,
          ];

        case BangumiSurfTimelineType.group:
          queryParameters = [
            BangumiQuerys.groupsTopicsQuery(
              mode: widget.groupTypeNotifier.value,
              offset: selectedSurfTypeTimelines.length,
            ),
          ];

        case BangumiSurfTimelineType.timeline:
          queryParameters = [
            BangumiQuerys.timelineQuery(
              mode: widget.timelineSortTypeNotifier.value,
              until: latestSelectedSurfTypeTimeline?.detailID ?? 0,
            ),
          ];
      }
    } else {
      switch (widget.currentTimelineSurfType) {
        case BangumiSurfTimelineType.group:
          timelineFlowModel.timelinesData.removeWhere(
            (item) => item.bangumiSurfTimelineType == BangumiSurfTimelineType.group,
          );
          queryParameters = [
            BangumiQuerys.groupsTopicsQuery(mode: widget.groupTypeNotifier.value),
          ];

        case BangumiSurfTimelineType.timeline:
          timelineFlowModel.timelinesData.removeWhere(
            (item) => item.bangumiSurfTimelineType == BangumiSurfTimelineType.timeline,
          );
          queryParameters = [
            BangumiQuerys.timelineQuery(mode: widget.timelineSortTypeNotifier.value),
          ];

        default:
          break;
      }
    }

    await timelineFlowModel.requestSelectedTimeLineType(
      widget.currentTimelineSurfType,
      queryParameters: queryParameters.isEmpty ? null : queryParameters,
      fallbackAction: (message) => showRequestSnackBar(
        message: message,
        requestStatus: false,
      ),
    ).then((result) {
      if (!mounted) return;
      if (result) {
        nudgeScrollAfterAppend(scrollController);
      }
    });
  }
}
