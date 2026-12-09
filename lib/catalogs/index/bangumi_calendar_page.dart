import 'dart:async';
import 'dart:math';

import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/internal/lifecycle.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/providers/calendar_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/bangumi_tab_content_select.dart';
import 'package:bangu_lite/widgets/components/calendar_index_panels.dart';
import 'package:bangu_lite/widgets/dialogs/network_setup_guide_dialog.dart';
import 'package:bangu_lite/widgets/fragments/refresh_indicator.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:infinite_carousel/infinite_carousel.dart';
import 'package:provider/provider.dart';
import 'package:sliver_tools/sliver_tools.dart';

class const BangumiCalendarPage({super.key}) extends StatefulWidget {
  @override
  State<BangumiCalendarPage> createState() => BangumiCalendarPageState();
}

class BangumiCalendarPageState extends LifecycleState<BangumiCalendarPage>
  with AutomaticKeepAliveClientMixin {
  Future? calendarLoadFuture;
  Timer? carouselTimer;

  final InfiniteScrollController infiniteScrollController = InfiniteScrollController();

  final ValueNotifier<bool> transitionalSeasonNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<bool> weekdaySelectOffstageNotifier = ValueNotifier<bool>(true);
  final ValueNotifier<bool> weekdaySelectOffstageAnimatedNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<ViewType> dailyViewTypeNotifier = ValueNotifier<ViewType>(ViewType.gridView);
  final ValueNotifier<int> hotCarouselIndexNotifier = ValueNotifier<int>(0);

  int activeCarouselItemCount = 0;

  Timer generateScrollList() {
    return Timer.periodic(const Duration(milliseconds: 3600), (timer) {
      if (!infiniteScrollController.hasClients) {
        carouselTimer?.cancel();
        return;
      }

      if (activeCarouselItemCount <= 1) return;

      infiniteScrollController.nextItem(
        duration: const Duration(milliseconds: 800),
        curve: Curves.easeInOut,
      );
    });
  }

  void carouselSpinTimer() {
    carouselTimer?.cancel();
    carouselTimer = generateScrollList();
  }

  @override
  void initState() {
    carouselSpinTimer();
    final calendarModel = context.read<CalendarModel>();
    calendarLoadFuture = calendarModel.loadCalendar();
    calendarLoadFuture?.whenComplete(() => checkNetworkSetupGuide(calendarModel));
    super.initState();
  }

  void checkNetworkSetupGuide(CalendarModel calendarModel) {
    if (!mounted) return;
    if (!calendarModel.lastLoadTimedOut || calendarModel.hasShownNetworkGuideDialog) return;

    final indexModel = context.read<IndexModel>();
    if (!shouldGuideNetworkSetup(indexModel.userConfig)) return;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (calendarModel.hasShownNetworkGuideDialog) return;
      if (ModalRoute.of(context)?.isCurrent != true) return;

      final latestConfig = context.read<IndexModel>().userConfig;
      if (!shouldGuideNetworkSetup(latestConfig)) return;

      calendarModel.hasShownNetworkGuideDialog = true;

      final bool? shouldOpenNetworkConfig = await showNetworkSetupGuideDialog(context);

      if (shouldOpenNetworkConfig != true || !mounted) return;

      await Navigator.pushNamed(context, Routes.networkConfig);

      if (!mounted) return;

      final updatedConfig = context.read<IndexModel>().userConfig;
      if (!shouldGuideNetworkSetup(updatedConfig) && calendarModel.hotBangumis.isEmpty) {
        setState(() {
          calendarLoadFuture = calendarModel.reloadCalendar();
        });
      }
    });

    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void onPause() {
    debugPrint("caleandar pause");
    carouselTimer?.cancel();
    FocusScope.of(context).unfocus();
    super.onPause();
  }

  @override
  void onResume() {
    debugPrint("caleandar resume");
    carouselSpinTimer();
    super.onResume();
  }

  @override
  void dispose() {
    carouselTimer?.cancel();
    infiniteScrollController.dispose();

    transitionalSeasonNotifier.dispose();
    weekdaySelectOffstageNotifier.dispose();
    weekdaySelectOffstageAnimatedNotifier.dispose();
    dailyViewTypeNotifier.dispose();
    hotCarouselIndexNotifier.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    final calendarModel = context.read<CalendarModel>();
    final palette = AppSurfacePalette.of(context);
    final double viewportWidth = MediaQuery.sizeOf(context).width;
    final double horizontalPadding = indexHorizontalPadding(viewportWidth);
    final double contentWidth = max(280.0, viewportWidth - horizontalPadding * 2);

    return EasyRefresh.builder(
      header: const TextHeader(),
      onRefresh: () async {
        if (
          calendarModel.selectedYear == DateTime.now().year &&
          calendarModel.selectedSeason.seasonText ==
            getSeasonRange(DateTime.now().month).seasonText
        ) {
          calendarLoadFuture = calendarModel.reloadCalendar();
          await calendarLoadFuture;
          checkNetworkSetupGuide(calendarModel);
        }
      },
      childBuilder: (_, physic) {
        if (calendarLoadFuture == null) {
          return Scaffold(
            backgroundColor: palette.canvas,
            body: const Center(child: CircularProgressIndicator()),
          );
        }

        return Scaffold(
          backgroundColor: palette.canvas,
          body: Selector<CalendarModel, DateTime>(
            selector: (_, model) => model.dataTime,
            builder: (_, updateTime, _) {
              return FutureBuilder(
                future: calendarLoadFuture,
                builder: (_, snapshot) {
                  final hotBangumis = calendarModel.hotBangumis;
                  activeCarouselItemCount = hotBangumis.length;

                  return CustomScrollView(
                    physics: physic,
                    slivers: [
                      // Row 1: 当前放送季度 · Bangumi 广场 · 换季提醒
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          12,
                          horizontalPadding,
                          6,
                        ),
                        sliver: SliverToBoxAdapter(
                          child: CalendarTopControlRow(
                            contentWidth: contentWidth,
                            calendarLoadFuture: calendarLoadFuture,
                            transitionalSeasonNotifier: transitionalSeasonNotifier,
                          ),
                        ),
                      ),

                      // Row 2: 本季热番
                      MultiSliver(
                        pushPinnedChildren: true,
                        children: [
                          SliverPinnedHeader(
                            child: PinnedFrostedHeader(
                              padding: EdgeInsets.symmetric(
                                horizontal: horizontalPadding,
                                vertical: 6,
                              ),
                              child: SizedBox(
                                height: 42,
                                child: Row(
                                  children: [
                                    ScalableText(
                                      '本季热番',
                                      style: TextStyle(
                                        fontSize: AppFontSize.s16,
                                        color: palette.textPrimary,
                                      ),
                                    ),

                                    const Spacer(),

                                    ScalableText(
                                      'Bangumi 评分 ≥ 7.0',
                                      style: TextStyle(
                                        fontSize: AppFontSize.s12,
                                        color: palette.textTertiary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          SliverPadding(
                            padding: EdgeInsets.symmetric(
                              horizontal: horizontalPadding,
                              vertical: 6,
                            ),
                            sliver: SliverToBoxAdapter(
                              child: CalendarHotBangumiSection(
                                hotBangumis: hotBangumis,
                                infiniteScrollController: infiniteScrollController,
                                hotCarouselIndexNotifier: hotCarouselIndexNotifier,
                              ),
                            ),
                          ),
                        ],
                      ),

                      // Row 3: 每日放送
                      Selector<CalendarModel, int>(
                        selector: (_, model) => model.selectedWeekDay,
                        shouldRebuild: (previous, next) {
                          debugPrint("receive rebuild day:$previous => $next");
                          return previous != next;
                        },
                        builder: (_, weekday, _) {
                          final selectedDay = calendarModel.selectedWeekDay;
                          final weekdayBangumis = calendarModel.getWeekdayBangumis(selectedDay);
                          final DateTime now = DateTime.now();
                          final DateTime selectedDate = now.add(
                            Duration(days: selectedDay - now.weekday),
                          );

                          return MultiSliver(
                            pushPinnedChildren: true,
                            children: [
                              SliverPinnedHeader(
                                child: PinnedFrostedHeader(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: horizontalPadding,
                                    vertical: 6,
                                  ),
                                  child: Column(
                                    children: [
                                      SizedBox(
                                        height: 42,
                                        child: Row(
                                          crossAxisAlignment: CrossAxisAlignment.center,
                                          mainAxisSize: MainAxisSize.min,
                                          spacing: 6,
                                          children: [
                                            ScalableText(
                                              '每日放送',
                                              style: TextStyle(
                                                fontSize: AppFontSize.s16,
                                                color: palette.textPrimary,
                                              ),
                                            ),

                                            Expanded(
                                              child: Align(
                                                alignment: Alignment.centerLeft,
                                                child: CalendarWeekdayExpandButton(
                                                  selectedDay: selectedDay,
                                                  selectedDate: selectedDate,
                                                  weekdaySelectOffstageNotifier:
                                                    weekdaySelectOffstageNotifier,
                                                  weekdaySelectOffstageAnimatedNotifier:
                                                    weekdaySelectOffstageAnimatedNotifier,
                                                ),
                                              ),
                                            ),

                                            CalendarDailyViewToggle(
                                              dailyViewTypeNotifier: dailyViewTypeNotifier,
                                            ),
                                          ],
                                        ),
                                      ),

                                      BangumiTabContentSelect(
                                        selectOffstageNotifier: weekdaySelectOffstageNotifier,
                                        selectOffstageAnimatedNotifier:
                                          weekdaySelectOffstageAnimatedNotifier,
                                        selectedList: WeekDay.values,
                                        initialIndex: selectedDay - 1,
                                        onTap: (selectedIndex) {
                                          calendarModel.updateSelectedWeekDay(selectedIndex + 1);
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              ValueListenableBuilder<ViewType>(
                                valueListenable: dailyViewTypeNotifier,
                                builder: (_, viewType, _) {
                                  if (weekdayBangumis.isEmpty) {
                                    return SliverPadding(
                                      padding: EdgeInsets.fromLTRB(
                                        horizontalPadding,
                                        6,
                                        horizontalPadding,
                                        0,
                                      ),
                                      sliver: SliverToBoxAdapter(
                                        child: AppSurfaceCard(
                                          elevated: true,
                                          padding: Padding24,
                                          child: Center(
                                            child: ScalableText(
                                              '当日暂无放送番剧',
                                              style: TextStyle(
                                                fontSize: AppFontSize.s14,
                                                color: palette.textTertiary,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  }

                                  if (viewType == ViewType.listView) {
                                    return CalendarDailyListSliver(
                                      horizontalPadding: horizontalPadding,
                                      contentWidth: contentWidth,
                                      items: weekdayBangumis,
                                    );
                                  }

                                  return CalendarDailyGridSliver(
                                    horizontalPadding: horizontalPadding,
                                    contentWidth: contentWidth,
                                    items: weekdayBangumis,
                                  );
                                },
                              ),
                            ],
                          );
                        },
                      ),

                      SliverToBoxAdapter(
                        child: SizedBox(height: indexBottomSafePadding(context)),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        );
      },
    );
  }

  @override
  bool get wantKeepAlive => true;
}
