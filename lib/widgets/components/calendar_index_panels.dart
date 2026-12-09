import 'dart:math';

import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/catalogs/subject/bangumi_detail_page.dart';
import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/judge.dart';
import 'package:bangu_lite/models/informations/subjects/bangumi_details.dart';
import 'package:bangu_lite/models/providers/calendar_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/transition_container.dart';
import 'package:bangu_lite/widgets/dialogs/warp_season_dialog.dart';
import 'package:bangu_lite/widgets/fragments/cached_image_loader.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';
import 'package:infinite_carousel/infinite_carousel.dart';
import 'package:provider/provider.dart';

/// 首页顶部控制区：当前放送季度 · Bangumi 广场入口（时间线排第一位）· 可关闭换季提醒。
class const CalendarTopControlRow({
  super.key,
  required final double contentWidth,
  required final Future? calendarLoadFuture,
  required final ValueNotifier<bool> transitionalSeasonNotifier,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final bool isWide = contentWidth >= 820;

    return ValueListenableBuilder<bool>(
      valueListenable: transitionalSeasonNotifier,
      builder: (_, dismissed, _) {
        final bool showNotice = judgeTransitionalSeason() && !dismissed;

        final Widget seasonTile = Material(
          color: palette.accentSoft,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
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
                          style: TextStyle(
                            fontSize: AppFontSize.s12,
                            color: palette.textSecondary,
                          ),
                        ),

                        Consumer<CalendarModel>(
                          builder: (_, model, _) {
                            return ScalableText(
                              '${model.selectedYear} ${model.selectedSeason.seasonText}季番剧',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: AppFontSize.s16,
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
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ScalableText(
                          '切换',
                          style: TextStyle(
                            fontSize: AppFontSize.s12,
                            color: palette.accent,
                          ),
                        ),

                        Icon(
                          Icons.arrow_drop_down_rounded,
                          size: 18,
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
                            fontSize: AppFontSize.s15,
                            color: palette.textPrimary,
                          ),
                        ),

                        ScalableText(
                          '轻触直达社区，右侧查看历史',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: AppFontSize.s12,
                            color: palette.textTertiary,
                          ),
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
                  SocialHubEntryPill(
                    icon: BangumiSocialHubType.timeline.iconData,
                    label: BangumiSocialHubType.timeline.typeName,
                    backgroundColor: palette.machaSoft,
                    iconColor: palette.machaFg,
                    textColor: palette.textPrimary,
                    onTap: () => Navigator.pushNamed(context, Routes.timeline),
                  ),

                  SocialHubEntryPill(
                    icon: BangumiSocialHubType.group.iconData,
                    label: BangumiSocialHubType.group.typeName,
                    backgroundColor: palette.seaSoft,
                    iconColor: palette.seaFg,
                    textColor: palette.textPrimary,
                    onTap: () => Navigator.pushNamed(context, Routes.groups),
                  ),

                  SocialHubEntryPill(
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

        final Widget? noticeTile =
          showNotice ?
          Container(
            padding: Padding12,
            decoration: BoxDecoration(
              color: palette.rubySoft,
              borderRadius: BorderRadius.circular(18),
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
                          fontSize: AppFontSize.s15,
                          color: palette.rubyFg,
                        ),
                      ),

                      ScalableText(
                        '番剧信息正值刚换季,可能会带来频繁的榜单变化',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppFontSize.s12,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),

                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => transitionalSeasonNotifier.value = true,
                  icon: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ) :
          null;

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
}

/// 首页本季热番轮播区域（左侧非交互竖排圆点指示 + 横向 InfiniteCarousel）。
class const CalendarHotBangumiSection({
  super.key,
  required final List<BangumiDetails> hotBangumis,
  required final InfiniteScrollController infiniteScrollController,
  required final ValueNotifier<int> hotCarouselIndexNotifier,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    if (hotBangumis.isEmpty) {
      return AppSurfaceCard(
        padding: Padding24,
        child: Center(
          child: ScalableText(
            '暂无热门番剧',
            style: TextStyle(
              fontSize: AppFontSize.s14,
              color: palette.textTertiary,
            ),
          ),
        ),
      );
    }

    return AppSurfaceCard(
      padding: Padding6,
      child: LayoutBuilder(
        builder: (_, constraints) {
          final int visibleCount =
            (constraints.maxWidth >= 760 && hotBangumis.length > 1) ? 2 : 1;

          return CalendarHotCarousel(
            items: hotBangumis,
            visibleCount: visibleCount,
            infiniteScrollController: infiniteScrollController,
            hotCarouselIndexNotifier: hotCarouselIndexNotifier,
          );
        },
      ),
    );
  }
}

class const CalendarHotCarousel({
  super.key,
  required final List<BangumiDetails> items,
  required final int visibleCount,
  required final InfiniteScrollController infiniteScrollController,
  required final ValueNotifier<int> hotCarouselIndexNotifier,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return SizedBox(
      height: 132,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: 6,
        children: [
          IgnorePointer(
            child: ValueListenableBuilder<int>(
              valueListenable: hotCarouselIndexNotifier,
              builder: (_, activeIndex, _) {
                final int safeActive = items.isEmpty ? 0 : activeIndex % items.length;
                const int maxVisibleDots = 10;
                final int dotCount = min(items.length, maxVisibleDots);
                final int highlightedDot =
                  items.length <= maxVisibleDots ?
                  safeActive :
                  ((safeActive / max(1, items.length - 1)) * (dotCount - 1)).round();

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
                          borderRadius: BorderRadius.circular(18),
                        ),
                      );
                    }),
                  ),
                );
              },
            ),
          ),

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
                      return Padding(
                        padding: Padding6,
                        child: HotBangumiCard(item: items[safeIdx]),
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
}

/// 每日放送吸顶栏中的星期展开胶囊按钮。
class const CalendarWeekdayExpandButton({
  super.key,
  required final int selectedDay,
  required final DateTime selectedDate,
  required final ValueNotifier<bool> weekdaySelectOffstageNotifier,
  required final ValueNotifier<bool> weekdaySelectOffstageAnimatedNotifier,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return ValueListenableBuilder<bool>(
      valueListenable: weekdaySelectOffstageAnimatedNotifier,
      builder: (_, isExpanded, _) {
        return Material(
          color: palette.accentSoft,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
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
                  Flexible(
                    child: ScalableText(
                      '星期${WeekDay.values[selectedDay - 1].dayText} · ${selectedDate.month}/${selectedDate.day}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppFontSize.s12,
                        color: palette.accent,
                      ),
                    ),
                  ),

                  AnimatedRotation(
                    turns: isExpanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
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
}

/// 每日放送网格 / 列表视图切换开关。
class const CalendarDailyViewToggle({
  super.key,
  required final ValueNotifier<ViewType> dailyViewTypeNotifier,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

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
              CalendarViewModeChip(
                icon: Icons.grid_view_rounded,
                tooltip: '网格视图',
                active: currentView == ViewType.gridView,
                onTap: () => dailyViewTypeNotifier.value = ViewType.gridView,
              ),

              CalendarViewModeChip(
                icon: Icons.format_list_bulleted_rounded,
                tooltip: '列表视图',
                active: currentView == ViewType.listView,
                onTap: () => dailyViewTypeNotifier.value = ViewType.listView,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 每日放送网格 Sliver。
class const CalendarDailyGridSliver({
  super.key,
  required final double horizontalPadding,
  required final double contentWidth,
  required final List<BangumiDetails> items,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final int crossAxisCount =
      contentWidth >= 900 ?
      5 :
      (
        contentWidth >= 660 ?
        4 :
        (contentWidth >= 460 ? 3 : 2)
      );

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
          (_, index) => DailyGridCard(item: items[index]),
          childCount: items.length,
        ),
      ),
    );
  }
}

/// 每日放送列表 Sliver（宽屏双列、窄屏单列）。
class const CalendarDailyListSliver({
  super.key,
  required final double horizontalPadding,
  required final double contentWidth,
  required final List<BangumiDetails> items,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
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
            (_, index) => DailyListCard(item: items[index]),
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
          child: DailyListCard(item: items[index]),
        ),
      ),
    );
  }
}

/// Bangumi 广场入口胶囊按钮（时间线 / 小组 / 热点话题）。
class const SocialHubEntryPill({
  super.key,
  required final IconData icon,
  required final String label,
  required final Color backgroundColor,
  required final Color iconColor,
  required final Color textColor,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: PaddingH12V6,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Icon(icon, size: 18, color: iconColor),

              ScalableText(
                label,
                style: TextStyle(
                  fontSize: AppFontSize.s13,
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

/// 日历视图切换微按钮（网格 / 列表）。
class const CalendarViewModeChip({
  super.key,
  required final IconData icon,
  required final String tooltip,
  required final bool active,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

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
            size: 18,
            color: active ? palette.accent : palette.textTertiary,
          ),
        ),
      ),
    );
  }
}

/// 本季热番横向轮播卡片。
class const HotBangumiCard({
  super.key,
  required final BangumiDetails item,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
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
                              fontWeight: FontWeight.bold,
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

/// 每日放送网格卡片。
class const DailyGridCard({
  super.key,
  required final BangumiDetails item,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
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
                  spacing: 3,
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
                        fontSize: AppFontSize.s14,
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
                                fontWeight: FontWeight.bold,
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

/// 每日放送列表卡片。
class const DailyListCard({
  super.key,
  required final BangumiDetails item,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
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
                                    fontSize: AppFontSize.s15,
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
                                      fontWeight: FontWeight.bold,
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
                                  style: TextStyle(
                                    fontSize: AppFontSize.s12,
                                    color: palette.textSecondary,
                                  ),
                                ),

                              if (rank > 0)
                                Text(
                                  '#$rank',
                                  style: TextStyle(
                                    fontSize: AppFontSize.s12,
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
                              style: TextStyle(
                                fontSize: AppFontSize.s12,
                                color: palette.textTertiary,
                              ),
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
