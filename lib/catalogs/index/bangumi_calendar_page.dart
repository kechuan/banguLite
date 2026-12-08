import 'dart:async';
import 'dart:math';

import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/catalogs/subject/bangumi_detail_page.dart';
import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/lifecycle.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/internal/utils/judge.dart';
import 'package:bangu_lite/models/informations/subjects/bangumi_details.dart';
import 'package:bangu_lite/models/providers/calendar_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/bangumi_tab_content_select.dart';
import 'package:bangu_lite/widgets/components/transition_container.dart';
import 'package:bangu_lite/widgets/dialogs/network_setup_guide_dialog.dart';
import 'package:bangu_lite/widgets/dialogs/warp_season_dialog.dart';
import 'package:bangu_lite/widgets/fragments/cached_image_loader.dart';
import 'package:bangu_lite/widgets/fragments/refresh_indicator.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:infinite_carousel/infinite_carousel.dart';
import 'package:provider/provider.dart';
import 'package:sliver_tools/sliver_tools.dart';

class BangumiCalendarPage extends StatefulWidget {
  const BangumiCalendarPage({super.key});

  @override
  State<BangumiCalendarPage> createState() => _BangumiCalendarPageState();
}

class _BangumiCalendarPageState extends LifecycleState<BangumiCalendarPage>
  with AutomaticKeepAliveClientMixin {
  Future? calendarLoadFuture;
  Timer? carouselTimer;

  final InfiniteScrollController infiniteScrollController = InfiniteScrollController();

  final ValueNotifier<bool> transitionalSeasonNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<bool> weekdaySelectOffstageNotifier = ValueNotifier<bool>(true);
  final ValueNotifier<bool> weekdaySelectOffstageAnimatedNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<ViewType> dailyViewTypeNotifier = ValueNotifier<ViewType>(ViewType.gridView);
  final ValueNotifier<int> hotCarouselIndexNotifier = ValueNotifier<int>(0);

  int _activeCarouselItemCount = 0;

  Timer generateScrollList() {
    return Timer.periodic(const Duration(milliseconds: 3600), (timer) {
      if (!infiniteScrollController.hasClients) {
        carouselTimer?.cancel();
        return;
      }

      if (_activeCarouselItemCount <= 1) return;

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
        if (calendarModel.selectedYear == DateTime.now().year &&
            calendarModel.selectedSeason.seasonText ==
                getSeasonRange(DateTime.now().month).seasonText) {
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
                          child: _buildTopControlRow(
                            context: context,
                            palette: palette,
                            contentWidth: contentWidth,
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
                                height: 30,
                                child: Row(
                                  children: [
                                    ScalableText(
                                      '本季热番',
                                      style: TextStyle(
                                        fontSize: AppFontSize.s16,
                                        fontWeight: FontWeight.w700,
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
                              child: _buildHotBangumiSection(
                                context: context,
                                palette: palette,
                                hotBangumis: hotBangumis,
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
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        spacing: 12,
                                        children: [
                                          ScalableText(
                                            '每日放送',
                                            style: TextStyle(
                                              fontSize: AppFontSize.s16,
                                              fontWeight: FontWeight.w700,
                                              color: palette.textPrimary,
                                            ),
                                          ),

                                          _buildWeekdayExpandButton(
                                            palette: palette,
                                            selectedDay: selectedDay,
                                            selectedDate: selectedDate,
                                          ),

                                          const Spacer(),

                                          _buildDailyViewToggle(palette),
                                        ],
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
                                    return _buildDailyListSliver(
                                      horizontalPadding: horizontalPadding,
                                      contentWidth: contentWidth,
                                      palette: palette,
                                      items: weekdayBangumis,
                                    );
                                  }

                                  return _buildDailyGridSliver(
                                    horizontalPadding: horizontalPadding,
                                    contentWidth: contentWidth,
                                    palette: palette,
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

  Widget _buildTopControlRow({
    required BuildContext context,
    required AppSurfacePalette palette,
    required double contentWidth,
  }) {
    final bool isWide = contentWidth >= 820;

    return ValueListenableBuilder<bool>(
      valueListenable: transitionalSeasonNotifier,
      builder: (_, dismissed, _) {
        final bool showNotice = judgeTransitionalSeason() && !dismissed;

        final Widget seasonTile = Material(
          color: palette.accentSoft,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => showSeasonDialog(
              context,
              calendarLoadFuture: calendarLoadFuture,
            ),
            child: Padding(
              padding: Padding12,
              child: Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      spacing: 6,
                      children: [
                        ScalableText(
                          '当前放送季度',
                          style: TextStyle(fontSize: AppFontSize.s12, color: palette.textSecondary),
                        ),

                        Consumer<CalendarModel>(
                          builder: (_, model, _) {
                            return ScalableText(
                              '${model.selectedYear} ${model.selectedSeason.seasonText}季番剧',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: AppFontSize.s16,
                                fontWeight: FontWeight.w700,
                                color: palette.textPrimary,
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),

                  Container(
                    padding: PaddingH12V6,
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ScalableText(
                          '切换',
                          style: TextStyle(
                            fontSize: AppFontSize.s12,
                            fontWeight: FontWeight.w600,
                            color: palette.accent,
                          ),
                        ),

                        Icon(
                          Icons.arrow_drop_down_rounded,
                          size: 16,
                          color: palette.accent,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        final Widget plazaTile = AppSurfaceCard(
          padding: Padding12,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 12,
            children: [
              Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ScalableText(
                          'Bangumi 广场',
                          style: TextStyle(
                            fontSize: AppFontSize.s14,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),

                        ScalableText(
                          '轻触直达社区，右侧查看历史',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: AppFontSize.s12, color: palette.textTertiary),
                        ),
                      ],
                    ),
                  ),

                  Semantics(
                    button: true,
                    label: '历史记录',
                    child: Material(
                      color: palette.subtle,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => Navigator.pushNamed(context, Routes.history),
                        child: SizedBox(
                          width: 36,
                          height: 36,
                          child: Icon(
                            Icons.history_rounded,
                            size: 18,
                            color: palette.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _SocialHubPill(
                    icon: BangumiSocialHubType.group.iconData,
                    label: BangumiSocialHubType.group.typeName,
                    backgroundColor: palette.seaSoft,
                    iconColor: palette.seaFg,
                    textColor: palette.textPrimary,
                    onTap: () => Navigator.pushNamed(context, Routes.groups),
                  ),

                  _SocialHubPill(
                    icon: BangumiSocialHubType.timeline.iconData,
                    label: BangumiSocialHubType.timeline.typeName,
                    backgroundColor: palette.machaSoft,
                    iconColor: palette.machaFg,
                    textColor: palette.textPrimary,
                    onTap: () => Navigator.pushNamed(context, Routes.timeline),
                  ),

                  _SocialHubPill(
                    icon: BangumiSocialHubType.trend.iconData,
                    label: BangumiSocialHubType.trend.typeName,
                    backgroundColor: palette.rubySoft,
                    iconColor: palette.rubyFg,
                    textColor: palette.textPrimary,
                    onTap: () => Navigator.pushNamed(context, Routes.trendTopic),
                  ),
                ],
              ),
            ],
          ),
        );

        final Widget? noticeTile = showNotice
          ? Container(
              padding: Padding12,
              decoration: BoxDecoration(
                color: palette.rubySoft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                spacing: 6,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      spacing: 6,
                      children: [
                        ScalableText(
                          '换季提醒',
                          style: TextStyle(
                            fontSize: AppFontSize.s14,
                            fontWeight: FontWeight.w700,
                            color: palette.rubyFg,
                          ),
                        ),

                        ScalableText(
                          '番剧信息正值刚换季,可能会带来频繁的榜单变化',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: AppFontSize.s12, color: palette.textSecondary),
                        ),
                      ],
                    ),
                  ),

                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => transitionalSeasonNotifier.value = true,
                    icon: Icon(Icons.close_rounded, size: 18, color: palette.textSecondary),
                  ),
                ],
              ),
            )
          : null;

        if (!isWide) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              seasonTile,
              plazaTile,
              ?noticeTile,
            ],
          );
        }

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Expanded(flex: showNotice ? 4 : 5, child: seasonTile),
              Expanded(flex: showNotice ? 5 : 7, child: plazaTile),
              if (noticeTile != null) Expanded(flex: 3, child: noticeTile),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHotBangumiSection({
    required BuildContext context,
    required AppSurfacePalette palette,
    required List<BangumiDetails> hotBangumis,
  }) {
    if (hotBangumis.isEmpty) {
      _activeCarouselItemCount = 0;
      return AppSurfaceCard(
        padding: Padding24,
        child: Center(
          child: ScalableText(
            '暂无热门番剧',
            style: TextStyle(fontSize: AppFontSize.s14, color: palette.textTertiary),
          ),
        ),
      );
    }

    _activeCarouselItemCount = hotBangumis.length;

    return AppSurfaceCard(
      padding: Padding6,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final int visibleCount =
            (constraints.maxWidth >= 760 && hotBangumis.length > 1) ? 2 : 1;

          return _buildHotCarouselWithDots(
            palette: palette,
            items: hotBangumis,
            visibleCount: visibleCount,
          );
        },
      ),
    );
  }

  Widget _buildHotCarouselWithDots({
    required AppSurfacePalette palette,
    required List<BangumiDetails> items,
    required int visibleCount,
  }) {
    return SizedBox(
      height: 132,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: 6,
        children: [
          // 最左侧非交互纵向圆点进度条（横/竖屏统一位置）
          IgnorePointer(
            child: ValueListenableBuilder<int>(
              valueListenable: hotCarouselIndexNotifier,
              builder: (_, activeIndex, _) {
                final int safeActive = items.isEmpty ? 0 : activeIndex % items.length;
                const int maxVisibleDots = 10;
                final int dotCount = min(items.length, maxVisibleDots);
                final int highlightedDot = items.length <= maxVisibleDots
                  ? safeActive
                  : ((safeActive / max(1, items.length - 1)) * (dotCount - 1)).round();

                return SizedBox(
                  width: 6,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 6,
                    children: List.generate(dotCount, (dotIdx) {
                      final bool active = dotIdx == highlightedDot;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        width: 6,
                        height: active ? 12 : 6,
                        decoration: BoxDecoration(
                          color: active ? palette.accent : palette.border,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      );
                    }),
                  ),
                );
              },
            ),
          ),

          // 右侧横向 InfiniteCarousel：横屏展示 2 张，竖屏展示 1 张
          Expanded(
            child: ExcludeSemantics(
              child: LayoutBuilder(
                builder: (_, carouselConstraints) {
                  final double slotWidth = max(
                    180.0,
                    (carouselConstraints.maxWidth / visibleCount).floorToDouble(),
                  );

                  return InfiniteCarousel.builder(
                    axisDirection: Axis.horizontal,
                    center: false,
                    loop: items.length > visibleCount,
                    itemCount: items.length,
                    itemExtent: slotWidth,
                    velocityFactor: 0.8,
                    controller: infiniteScrollController,
                    onIndexChanged: (index) {
                      hotCarouselIndexNotifier.value = index;
                    },
                    itemBuilder: (_, currentIndex, _) {
                      final int safeIdx = currentIndex % items.length;
                      final BangumiDetails item = items[safeIdx];

                      return Padding(
                        padding: Padding6,
                        child: _HotBangumiCard(
                          palette: palette,
                          item: item,
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeekdayExpandButton({
    required AppSurfacePalette palette,
    required int selectedDay,
    required DateTime selectedDate,
  }) {
    return ValueListenableBuilder<bool>(
      valueListenable: weekdaySelectOffstageAnimatedNotifier,
      builder: (_, isExpanded, _) {
        return Material(
          color: palette.accentSoft,
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () {
              if (weekdaySelectOffstageNotifier.value) {
                weekdaySelectOffstageNotifier.value = false;
              }
              weekdaySelectOffstageAnimatedNotifier.value = !isExpanded;
            },
            child: Padding(
              padding: PaddingH12V6,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  ScalableText(
                    '星期${WeekDay.values[selectedDay - 1].dayText} · ${selectedDate.month}/${selectedDate.day}',
                    style: TextStyle(
                      fontSize: AppFontSize.s12,
                      fontWeight: FontWeight.w600,
                      color: palette.accent,
                    ),
                  ),

                  AnimatedRotation(
                    turns: isExpanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: palette.accent,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDailyViewToggle(AppSurfacePalette palette) {
    return ValueListenableBuilder<ViewType>(
      valueListenable: dailyViewTypeNotifier,
      builder: (_, currentView, _) {
        return Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: palette.subtle,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 3,
            children: [
              _ViewModeChip(
                icon: Icons.grid_view_rounded,
                tooltip: '网格视图',
                active: currentView == ViewType.gridView,
                palette: palette,
                onTap: () => dailyViewTypeNotifier.value = ViewType.gridView,
              ),

              _ViewModeChip(
                icon: Icons.format_list_bulleted_rounded,
                tooltip: '列表视图',
                active: currentView == ViewType.listView,
                palette: palette,
                onTap: () => dailyViewTypeNotifier.value = ViewType.listView,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDailyGridSliver({
    required double horizontalPadding,
    required double contentWidth,
    required AppSurfacePalette palette,
    required List<BangumiDetails> items,
  }) {
    final int crossAxisCount = contentWidth >= 900
      ? 5
      : contentWidth >= 660
        ? 4
        : contentWidth >= 460
          ? 3
          : 2;

    return SliverPadding(
      padding: EdgeInsets.fromLTRB(horizontalPadding, 6, horizontalPadding, 0),
      sliver: SliverGrid(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossAxisCount,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.62,
        ),
        delegate: SliverChildBuilderDelegate(
          (_, index) => _DailyGridCard(
            palette: palette,
            item: items[index],
          ),
          childCount: items.length,
        ),
      ),
    );
  }

  Widget _buildDailyListSliver({
    required double horizontalPadding,
    required double contentWidth,
    required AppSurfacePalette palette,
    required List<BangumiDetails> items,
  }) {
    if (contentWidth >= 740) {
      return SliverPadding(
        padding: EdgeInsets.fromLTRB(horizontalPadding, 6, horizontalPadding, 0),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: 114,
          ),
          delegate: SliverChildBuilderDelegate(
            (_, index) => _DailyListCard(
              palette: palette,
              item: items[index],
            ),
            childCount: items.length,
          ),
        ),
      );
    }

    return SliverPadding(
      padding: EdgeInsets.fromLTRB(horizontalPadding, 6, horizontalPadding, 0),
      sliver: SliverList.separated(
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, index) => SizedBox(
          height: 114,
          child: _DailyListCard(
            palette: palette,
            item: items[index],
          ),
        ),
      ),
    );
  }

  @override
  bool get wantKeepAlive => true;
}

class _SocialHubPill extends StatelessWidget {
  const _SocialHubPill({
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.iconColor,
    required this.textColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color backgroundColor;
  final Color iconColor;
  final Color textColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: PaddingH12V6,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Icon(icon, size: 16, color: iconColor),

              ScalableText(
                label,
                style: TextStyle(
                  fontSize: AppFontSize.s12,
                  fontWeight: FontWeight.w500,
                  color: textColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ViewModeChip extends StatelessWidget {
  const _ViewModeChip({
    required this.icon,
    required this.tooltip,
    required this.active,
    required this.palette,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool active;
  final AppSurfacePalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      label: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: Padding6,
          decoration: BoxDecoration(
            color: active ? palette.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(
            icon,
            size: 16,
            color: active ? palette.accent : palette.textTertiary,
          ),
        ),
      ),
    );
  }
}

class _HotBangumiCard extends StatelessWidget {
  const _HotBangumiCard({
    required this.palette,
    required this.item,
  });

  final AppSurfacePalette palette;
  final BangumiDetails item;

  @override
  Widget build(BuildContext context) {
    final double score = (item.ratingList['score'] as num?)?.toDouble() ?? 0.0;
    final int rank = (item.ratingList['rank'] as num?)?.toInt() ?? 0;
    final int votes = (item.ratingList['total'] as num?)?.toInt() ?? 0;
    final String airDate = item.informationList['air_date']?.toString() ?? '';
    final String airWeekday = item.informationList['air_weekday']?.toString() ?? '';
    final String alias = item.informationList['alias']?.toString() ?? '';

    final String subtitleText = [
      if (airDate.isNotEmpty) airDate,
      if (airWeekday.isNotEmpty) airWeekday,
    ].join(' · ');

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        boxShadow: palette.cardShadow,
      ),
      child: TransitionContainer(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        next: BangumiDetailPage(
          subjectID: item.id ?? 0,
          injectBangumiInfoDetail: item,
        ),
        builder: (_, openAction) {
          return Material(
            color: palette.hotCardSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: palette.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: openAction,
              child: Padding(
                padding: Padding12,
                child: Row(
                  spacing: 12,
                  children: [
                    SizedBox(
                      width: 72,
                      height: 96,
                      child: CachedImageLoader(
                        imageUrl: item.coverUrl,
                        borderDecoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: 6,
                        children: [
                          ScalableText(
                            item.name ?? 'loading',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppFontSize.s16,
                              height: 1.25,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                          ),

                          if (subtitleText.isNotEmpty || alias.isNotEmpty)
                            ScalableText(
                              subtitleText.isNotEmpty ? subtitleText : alias,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: AppFontSize.s12,
                                color: palette.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),

                    Container(
                      width: 1,
                      height: 48,
                      color: palette.border.withValues(alpha: 0.7),
                    ),

                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      spacing: 6,
                      children: [
                        Container(
                          padding: PaddingH6,
                          decoration: BoxDecoration(
                            color: palette.machaSoft,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            score > 0 ? convertDecimalDigitNumString(score) : '-.-',
                            style: TextStyle(
                              fontSize: AppFontSize.s16,
                              fontWeight: FontWeight.w800,
                              color: palette.machaFg,
                              fontFamilyFallback: convertSystemFontFamily(),
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),

                        if (rank > 0)
                          Text(
                            'Rank #$rank',
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: AppFontSize.s12,
                              fontWeight: FontWeight.w600,
                              color: palette.accent,
                              fontFamilyFallback: convertSystemFontFamily(),
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),

                        if (votes > 0)
                          Text(
                            '$votes votes',
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: AppFontSize.s12,
                              fontWeight: FontWeight.w500,
                              color: palette.textTertiary,
                              fontFamilyFallback: convertSystemFontFamily(),
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DailyGridCard extends StatelessWidget {
  const _DailyGridCard({
    required this.palette,
    required this.item,
  });

  final AppSurfacePalette palette;
  final BangumiDetails item;

  @override
  Widget build(BuildContext context) {
    final double score = (item.ratingList['score'] as num?)?.toDouble() ?? 0.0;
    final int rank = (item.ratingList['rank'] as num?)?.toInt() ?? 0;
    final String airDate = item.informationList['air_date']?.toString() ?? '';

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        boxShadow: palette.cardShadow,
      ),
      child: TransitionContainer(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        next: BangumiDetailPage(
          subjectID: item.id ?? 0,
          injectBangumiInfoDetail: item,
        ),
        builder: (_, openAction) {
          return Material(
            color: palette.cardSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: palette.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                if (item.name != null) openAction();
              },
              child: Padding(
                padding: Padding6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 6,
                  children: [
                    Expanded(
                      child: SizedBox.expand(
                        child: CachedImageLoader(
                          imageUrl: item.coverUrl,
                          borderDecoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),

                    ScalableText(
                      item.name ?? 'loading',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppFontSize.s12,
                        fontWeight: FontWeight.w600,
                        color: palette.textPrimary,
                      ),
                    ),

                    Row(
                      spacing: 6,
                      children: [
                        Expanded(
                          child: Text(
                            rank > 0 ? '#$rank' : airDate,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppFontSize.s12,
                              color: rank > 0 ? palette.accent : palette.textTertiary,
                              fontFamilyFallback: convertSystemFontFamily(),
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),

                        if (score > 0)
                          Container(
                            padding: PaddingH6,
                            decoration: BoxDecoration(
                              color: palette.machaSoft,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              convertDecimalDigitNumString(score),
                              style: TextStyle(
                                fontSize: AppFontSize.s12,
                                fontWeight: FontWeight.w700,
                                color: palette.machaFg,
                                fontFamilyFallback: convertSystemFontFamily(),
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DailyListCard extends StatelessWidget {
  const _DailyListCard({
    required this.palette,
    required this.item,
  });

  final AppSurfacePalette palette;
  final BangumiDetails item;

  @override
  Widget build(BuildContext context) {
    final double score = (item.ratingList['score'] as num?)?.toDouble() ?? 0.0;
    final int rank = (item.ratingList['rank'] as num?)?.toInt() ?? 0;
    final String airDate = item.informationList['air_date']?.toString() ?? '';
    final String alias = item.informationList['alias']?.toString() ?? '';

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        boxShadow: palette.cardShadow,
      ),
      child: TransitionContainer(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        next: BangumiDetailPage(
          subjectID: item.id ?? 0,
          injectBangumiInfoDetail: item,
        ),
        builder: (_, openAction) {
          return Material(
            color: palette.cardSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: palette.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                if (item.name != null) openAction();
              },
              child: Padding(
                padding: Padding12,
                child: Row(
                  spacing: 12,
                  children: [
                    SizedBox(
                      width: 66,
                      height: 90,
                      child: CachedImageLoader(
                        imageUrl: item.coverUrl,
                        borderDecoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: 6,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 6,
                            children: [
                              Expanded(
                                child: ScalableText(
                                  item.name ?? 'loading',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: AppFontSize.s14,
                                    fontWeight: FontWeight.w700,
                                    color: palette.textPrimary,
                                  ),
                                ),
                              ),

                              if (score > 0)
                                Container(
                                  padding: PaddingH6,
                                  decoration: BoxDecoration(
                                    color: palette.machaSoft,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    convertDecimalDigitNumString(score),
                                    style: TextStyle(
                                      fontSize: AppFontSize.s12,
                                      fontWeight: FontWeight.w700,
                                      color: palette.machaFg,
                                      fontFamilyFallback: convertSystemFontFamily(),
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                    ),
                                  ),
                                ),
                            ],
                          ),

                          Row(
                            spacing: 6,
                            children: [
                              if (airDate.isNotEmpty)
                                ScalableText(
                                  airDate,
                                  style: TextStyle(fontSize: AppFontSize.s12, color: palette.textSecondary),
                                ),

                              if (rank > 0)
                                Text(
                                  '#$rank',
                                  style: TextStyle(
                                    fontSize: AppFontSize.s12,
                                    fontWeight: FontWeight.w600,
                                    color: palette.accent,
                                    fontFamilyFallback: convertSystemFontFamily(),
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                            ],
                          ),

                          if (alias.isNotEmpty && alias != item.name)
                            ScalableText(
                              alias,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: AppFontSize.s12, color: palette.textTertiary),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
