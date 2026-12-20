import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/informations/surf/surf_timeline_details.dart';
import 'package:bangu_lite/models/providers/timeline_flow_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/components/trend_topic_panels.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_timeline_tile.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:ff_annotation_route_library/ff_annotation_route_library.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

@FFRoute(name: '/TrendTopic')
class const BangumiTrendTopic({super.key}) extends StatefulWidget {
  @override
  State<BangumiTrendTopic> createState() => BangumiTrendTopicState();
}

class BangumiTrendTopicState extends State<BangumiTrendTopic> {
  static const int minAggregatedTopicCount = 2;

  final ScrollController scrollController = ScrollController();
  final EasyRefreshController refreshController = EasyRefreshController();

  TrendSortMode sortMode = TrendSortMode.hot;

  @override
  void dispose() {
    scrollController.dispose();
    refreshController.dispose();
    super.dispose();
  }

  void selectSortMode(TrendSortMode mode) {
    if (sortMode == mode) return;
    setState(() => sortMode = mode);
  }

  List<SurfTimelineDetails> sortedTrendItems(Iterable<SurfTimelineDetails> source) {
    final List<SurfTimelineDetails> list = source.toList();
    switch (sortMode) {
      case TrendSortMode.hot:
        return list;
      case TrendSortMode.replies:
        list.sort((a, b) => (b.replies ?? 0).compareTo(a.replies ?? 0));
        return list;
      case TrendSortMode.recent:
        list.sort((a, b) => (b.updatedAt ?? 0).compareTo(a.updatedAt ?? 0));
        return list;
    }
  }

  Future<void> loadTrendTopicContent(
    BuildContext context, {
    bool? isAppend,
  }) async {
    final timelineFlowModel = context.read<TimelineFlowModel>();
    timelineFlowModel.requestTrendTopicTimelineFuture = null;

    final Map<String, dynamic>? queryParameters =
      isAppend == true ?
      (BangumiQuerys.trendTopicQuery..['offset'] = timelineFlowModel.trendTimelinesData.length) :
      null;

    final bool result = await timelineFlowModel.requestTrendTopicTimeline(
      queryParameters: queryParameters,
      fallbackAction: (message) => showRequestSnackBar(
        requestStatus: false,
        message: message,
        backgroundColor: getCurrentThemeColor(context),
      ),
    );
    if (!mounted) return;
    if (result) {
      nudgeScrollAfterAppend(scrollController);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final timelineFlowModel = context.watch<TimelineFlowModel>();
    final double viewportWidth = MediaQuery.sizeOf(context).width;
    final List<SurfTimelineDetails> trendItems = sortedTrendItems(
      timelineFlowModel.trendTimelinesData,
    );
    final List<AggregatedSubject> hotSubjects = timelineFlowModel.getAggregatedHotSubjects(
      minTopicCount: minAggregatedTopicCount,
    );

    final Widget feedList = SocialHubFeedList(
      refreshController: refreshController,
      scrollController: scrollController,
      refreshOnStart: timelineFlowModel.trendTimelinesData.isEmpty,
      items: trendItems,
      onRefresh: () => loadTrendTopicContent(context),
      onLoadMore: () => loadTrendTopicContent(context, isAppend: true),
      tileConfigBuilder: (index, _) => BangumiTimelineTileUIConfig(rank: index + 1),
    );

    return Scaffold(
      backgroundColor: palette.canvas,
      appBar: SocialHubAppBar(
        activeHub: BangumiSocialHubType.trend,
        title: '热点话题',
        onRefresh: () => refreshController.callRefresh(
          scrollController: scrollController,
          duration: null,
          overOffset: 6,
        ),
      ),
      body: SocialHubBodyLayout(
        viewportWidth: viewportWidth,
        feed: feedList,
        landscapeHeader: TrendTopicHeaderLandscape(
          sortMode: sortMode,
          onSelectSortMode: selectSortMode,
        ),
        portraitHeader: TrendTopicHeaderPortrait(
          sortMode: sortMode,
          onSelectSortMode: selectSortMode,
        ),
        sidebar: SingleChildScrollView(
          child: TrendHotSubjectsPanel(
            hotSubjects: hotSubjects,
            hasTrendData: trendItems.isNotEmpty,
            minTopicCount: minAggregatedTopicCount,
          ),
        ),
      ),
    );
  }
}
