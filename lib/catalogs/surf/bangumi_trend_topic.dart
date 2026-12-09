import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/bangumi_define/content_status_const.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/informations/surf/surf_timeline_details.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/models/providers/timeline_flow_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/components/trend_topic_panels.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_timeline_tile.dart';
import 'package:bangu_lite/widgets/fragments/refresh_indicator.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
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
  final ValueNotifier<int> refreshNotifier = ValueNotifier(0);

  TrendSortMode sortMode = TrendSortMode.hot;

  @override
  void dispose() {
    scrollController.dispose();
    refreshController.dispose();
    refreshNotifier.dispose();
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

  /// 聚合当前热点列表涉及的条目（仅统计出现 2 帖及以上的条目），按出现帖数与总回复数排序。
  List<AggregatedSubject> aggregateHotSubjects(
    Iterable<SurfTimelineDetails> source,
    Map<int, SubjectType> subjectTypes,
  ) {
    final Map<int, AggregatedSubject> map = {};

    for (final item in source) {
      if (item.bangumiSurfTimelineType != BangumiSurfTimelineType.subject) continue;
      final dynamic rawID = item.sourceID;
      final int? subjectID = rawID is int ? rawID : int.tryParse(rawID?.toString() ?? '');
      final String title = item.sourceTitle?.trim() ?? '';
      if (subjectID == null || title.isEmpty) continue;

      final entry = map.putIfAbsent(
        subjectID,
        () => AggregatedSubject(
          subjectID: subjectID,
          title: title,
          subjectType: subjectTypes[subjectID],
        ),
      );
      entry.topicCount += 1;
      entry.totalReplies += item.replies ?? 0;
    }

    final result = map.values
      .where((entry) => entry.topicCount >= minAggregatedTopicCount)
      .toList()
      ..sort((a, b) {
        final int byCount = b.topicCount.compareTo(a.topicCount);
        if (byCount != 0) return byCount;
        return b.totalReplies.compareTo(a.totalReplies);
      });

    return result;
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

    await timelineFlowModel.requestTrendTopicTimeline(
      queryParameters: queryParameters,
      fallbackAction: (message) => showRequestSnackBar(
        requestStatus: false,
        message: message,
        backgroundColor: getCurrentThemeColor(context),
      ),
    ).then((result) {
      if (!mounted) return;
      if (result) {
        if (scrollController.hasClients) {
          final double recordOffset = scrollController.offset;
          if (recordOffset != 0) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!scrollController.hasClients) return;
              scrollController.animateTo(
                recordOffset + 3 * kToolbarHeight,
                duration: const Duration(milliseconds: 300),
                curve: Curves.ease,
              );
            });
          }
        }

        refreshNotifier.value += 1;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final double viewportWidth = MediaQuery.sizeOf(context).width;
    final bool isWide = viewportWidth >= kSocialHubWideBreakpoint;

    return Scaffold(
      backgroundColor: palette.canvas,
      appBar: SocialHubAppBar(
        activeHub: BangumiSocialHubType.trend,
        title: '热点话题',
        onRefresh: () => refreshController.callRefresh(),
      ),
      body: ValueListenableBuilder<int>(
        valueListenable: refreshNotifier,
        builder: (context, _, _) {
          final timelineFlowModel = context.read<TimelineFlowModel>();
          final List<SurfTimelineDetails> trendItems = sortedTrendItems(
            timelineFlowModel.trendTimelinesData,
          );
          final List<AggregatedSubject> hotSubjects = aggregateHotSubjects(
            timelineFlowModel.trendTimelinesData,
            timelineFlowModel.trendSubjectTypes,
          );

          final Widget feedList = TrendTopicFeedList(
            refreshController: refreshController,
            scrollController: scrollController,
            refreshOnStart: timelineFlowModel.trendTimelinesData.isEmpty,
            trendItems: trendItems,
            onRefresh: () => loadTrendTopicContent(context),
            onLoadMore: () => loadTrendTopicContent(context, isAppend: true),
          );

          return
            isWide ?
            TrendTopicLandscape(
              viewportWidth: viewportWidth,
              sortMode: sortMode,
              onSelectSortMode: selectSortMode,
              feedList: feedList,
              hotSubjects: hotSubjects,
              hasTrendData: trendItems.isNotEmpty,
              minTopicCount: minAggregatedTopicCount,
            ) :
            TrendTopicPortrait(
              sortMode: sortMode,
              onSelectSortMode: selectSortMode,
              feedList: feedList,
            );
        },
      ),
    );
  }
}

/// 热点话题宽屏双栏布局：左侧统一热议容器 + 右侧实时热议番剧聚合面板。
class const TrendTopicLandscape({
  super.key,
  required final double viewportWidth,
  required final TrendSortMode sortMode,
  required final ValueChanged<TrendSortMode> onSelectSortMode,
  required final Widget feedList,
  required final List<AggregatedSubject> hotSubjects,
  required final bool hasTrendData,
  required final int minTopicCount,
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
              child: Column(
                spacing: 12,
                children: [
                  TrendTopicHeaderBar(
                    sortMode: sortMode,
                    onSelectSortMode: onSelectSortMode,
                    compact: false,
                  ),

                  const SocialHubDivider(),

                  Expanded(child: feedList),
                ],
              ),
            ),
          ),

          SizedBox(
            width: kSocialHubSideRailWidth,
            child: TrendHotSubjectsPanel(
              hotSubjects: hotSubjects,
              hasTrendData: hasTrendData,
              minTopicCount: minTopicCount,
            ),
          ),
        ],
      ),
    );
  }
}

/// 热点话题窄屏单栏布局：外层容器包裹紧凑排序条 + 淡分割线 + 排名热议列表。
class const TrendTopicPortrait({
  super.key,
  required final TrendSortMode sortMode,
  required final ValueChanged<TrendSortMode> onSelectSortMode,
  required final Widget feedList,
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
            TrendTopicHeaderBar(
              sortMode: sortMode,
              onSelectSortMode: onSelectSortMode,
              compact: true,
            ),

            const SocialHubDivider(),

            Expanded(child: feedList),
          ],
        ),
      ),
    );
  }
}

class const TrendTopicFeedList({
  super.key,
  required final EasyRefreshController refreshController,
  required final ScrollController scrollController,
  required final bool refreshOnStart,
  required final List<SurfTimelineDetails> trendItems,
  required final Future<void> Function() onRefresh,
  required final Future<void> Function() onLoadMore,
}) extends StatelessWidget {

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return EasyRefresh(
      controller: refreshController,
      scrollController: scrollController,
      refreshOnStart: refreshOnStart,
      header: const TextHeader(),
      footer: const TextFooter(reverse: true),
      onRefresh: onRefresh,
      onLoad: onLoadMore,
      child:
        trendItems.isEmpty ?
        ListView(
          controller: scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            Padding(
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
            ),
          ],
        ) :
        ListView.separated(
          controller: scrollController,
          padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 12),
          itemCount: trendItems.length,
          separatorBuilder: (_, _) => const SizedBox(height: 6),
          itemBuilder: (_, index) {
            return MultiProvider(
              providers: [
                Provider<SurfTimelineDetails>.value(value: trendItems[index]),
                Provider<BangumiTimelineTileUIConfig>.value(
                  value: BangumiTimelineTileUIConfig(rank: index + 1),
                ),
              ],
              child: const BangumiTimelineTile(),
            );
          },
        ),
    );
  }
}
