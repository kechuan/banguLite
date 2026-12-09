import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/lifecycle.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/informations/surf/surf_timeline_details.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/models/providers/timeline_flow_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_timeline_tile.dart';
import 'package:bangu_lite/widgets/fragments/refresh_indicator.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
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

class BangumiTimelineContentViewState extends LifecycleRouteState<BangumiTimelineContentView>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  final ScrollController scrollController = ScrollController();

  final ValueNotifier<int> refreshNotifier = ValueNotifier(0);

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    scrollController.dispose();
    refreshNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final timelineFlowModel = context.read<TimelineFlowModel>();
    final palette = AppSurfacePalette.of(context);

    return EasyRefresh(
      controller: widget.timelineViewEasyRefreshController,
      triggerAxis: Axis.vertical,
      header: const TextHeader(),
      footer: const TextFooter(reverse: true),
      refreshOnStart: interceptSelectedSurfTimelineType(
        timelineFlowModel.timelinesData,
        bangumiSurfTimelineType: widget.currentTimelineSurfType,
      ).isEmpty,
      callRefreshOverOffset: 15,
      onRefresh: () => loadTimelineContent(context),
      onLoad: () => loadTimelineContent(context, isAppend: true),
      child: ValueListenableBuilder<int>(
        valueListenable: refreshNotifier,
        builder: (_, _, _) {
          final currentTimelineTypeDetails = interceptSelectedSurfTimelineType(
            timelineFlowModel.timelinesData,
            bangumiSurfTimelineType: widget.currentTimelineSurfType,
          ).toList()
            ..sort(
              (prev, next) => next.updatedAt?.compareTo(prev.updatedAt ?? 0) ?? 0,
            );

          if (currentTimelineTypeDetails.isEmpty) {
            return ListView(
              controller: scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                Padding(
                  padding: PaddingV24,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 6,
                      children: [
                        ScalableText(
                          '¯\\_(ツ)_/¯',
                          style: TextStyle(
                            fontSize: AppFontSize.s16,
                            color: palette.textSecondary,
                          ),
                        ),

                        ScalableText(
                          '下拉刷新或切换其他分类查看动态',
                          style: TextStyle(
                            fontSize: AppFontSize.s12,
                            color: palette.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }

          return ListView.separated(
            controller: scrollController,
            padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 12),
            itemCount: currentTimelineTypeDetails.length,
            separatorBuilder: (_, _) => const SizedBox(height: 6),
            itemBuilder: (_, index) {
              return Provider<SurfTimelineDetails>.value(
                value: currentTimelineTypeDetails[index],
                child: const BangumiTimelineTile(),
              );
            },
          );
        },
      ),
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

    if (accountModel.isLogined() == false) {
      if (widget.currentTimelineSurfType == BangumiSurfTimelineType.group &&
          widget.groupTypeNotifier.value != BangumiSurfGroupType.all) {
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
}
