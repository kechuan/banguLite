import 'dart:ui';

import 'package:bangu_lite/internal/bangumi_define/content_status_const.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/models/informations/local/sort_filter_query.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/fragments/animated/animated_wave_footer.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_index_cards.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';

/// 筛选页顶部吸顶控制行：筛选条件展开胶囊 + 排序菜单 + 列表/网格切换。
class const SortControlRow({
  super.key,
  required final ValueNotifier<SortType> browserSortTypeNotifier,
  required final ValueNotifier<bool> filterShowNotifier,
  required final ValueNotifier<ViewType> viewTypeNotifier,
  required final ScrollController sortScrollController,
  required final ValueChanged<SortType> onSelectSortType,
}) extends StatelessWidget {
  static const sortOptions = [
    (type: SortType.rank, label: '排名', icon: Icons.leaderboard_outlined),
    (type: SortType.heat, label: '收藏', icon: Icons.favorite_outline),
    (type: SortType.score, label: '分数', icon: Icons.numbers),
  ];

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return ValueListenableBuilder<SortType>(
      valueListenable: browserSortTypeNotifier,
      builder: (_, browserSortType, _) {
        final currentOption = sortOptions.firstWhere(
          (option) => option.type == browserSortType,
          orElse: () => sortOptions.first,
        );

        return SizedBox(
          height: 42,
          child: Row(
            spacing: 6,
            children: [
              Expanded(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    Flexible(
                      child: ScalableText(
                        '筛选动画',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppFontSize.s16,
                          color: palette.textPrimary,
                        ),
                      ),
                    ),

                    ValueListenableBuilder<bool>(
                      valueListenable: filterShowNotifier,
                      builder: (_, isExpanded, _) {
                        return Material(
                          color: palette.accentSoft,
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () {
                              final bool next = !isExpanded;
                              filterShowNotifier.value = next;
                              if (
                                next &&
                                sortScrollController.hasClients &&
                                sortScrollController.offset > 24
                              ) {
                                sortScrollController.animateTo(
                                  0,
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOutCubic,
                                );
                              }
                            },
                            child: Padding(
                              padding: Padding6,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                spacing: 6,
                                children: [
                                  Icon(
                                    Icons.filter_list_rounded,
                                    size: 18,
                                    color: palette.accent,
                                  ),

                                  ScalableText(
                                    '筛选条件',
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: AppFontSize.s12,
                                      color: palette.accent,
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
                    ),
                  ],
                ),
              ),

              Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.end,
                spacing: 6,
                children: [
                  Semantics(
                    button: true,
                    label: '排序方式',
                    child: PopupMenuButton<SortType>(
                      tooltip: '',
                      initialValue: browserSortType,
                      position: PopupMenuPosition.under,
                      color: palette.surface,
                      surfaceTintColor: Colors.transparent,
                      elevation: 6,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: palette.border),
                      ),
                      onSelected: onSelectSortType,
                      itemBuilder: (_) => sortOptions.map((option) {
                        final bool active = option.type == browserSortType;
                        return PopupMenuItem<SortType>(
                          value: option.type,
                          height: 42,
                          child: Row(
                            spacing: 12,
                            children: [
                              Icon(
                                option.icon,
                                size: 18,
                                color: active ? palette.accent : palette.textSecondary,
                              ),

                              Expanded(
                                child: ScalableText(
                                  option.label,
                                  style: TextStyle(
                                    fontSize: AppFontSize.s14,
                                    fontWeight: active ? FontWeight.bold : null,
                                    color: active ? palette.accent : palette.textPrimary,
                                  ),
                                ),
                              ),

                              if (active)
                                Icon(
                                  Icons.check_rounded,
                                  size: 18,
                                  color: palette.accent,
                                ),
                            ],
                          ),
                        );
                      }).toList(),
                      child: Container(
                        height: 36,
                        padding: PaddingH6,
                        decoration: BoxDecoration(
                          color: palette.subtle,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 6,
                          children: [
                            Icon(
                              currentOption.icon,
                              size: 18,
                              color: palette.accent,
                            ),

                            ScalableText(
                              currentOption.label,
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: AppFontSize.s12,
                                color: palette.textPrimary,
                              ),
                            ),

                            Icon(
                              Icons.arrow_drop_down_rounded,
                              size: 18,
                              color: palette.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  BangumiViewModeToggle(
                    viewTypeNotifier: viewTypeNotifier,
                    gridFirst: false,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 筛选条件摘要胶囊行（筛选面板收起且存在筛选条件时展示）。
class const SortSummaryPillsBar({
  super.key,
  required final ValueNotifier<bool> filterShowNotifier,
  required final ValueNotifier<int> resultsRevisionNotifier,
  required final SortFilterQuery? Function() getCurrentFilterQuery,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return ValueListenableBuilder<bool>(
      valueListenable: filterShowNotifier,
      builder: (_, isFilterOpen, _) {
        if (isFilterOpen) return const SizedBox.shrink();

        return ValueListenableBuilder<int>(
          valueListenable: resultsRevisionNotifier,
          builder: (_, _, _) {
            final List<String> summaryPills =
              getCurrentFilterQuery()?.summaryPills ?? const [];
            if (summaryPills.isEmpty) return const SizedBox.shrink();

            return Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: summaryPills
                  .map(
                    (label) => Container(
                      padding: PaddingH12V6,
                      decoration: BoxDecoration(
                        color: palette.subtle,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: ScalableText(
                        label,
                        style: TextStyle(
                          fontSize: AppFontSize.s12,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                  )
                  .toList(),
              ),
            );
          },
        );
      },
    );
  }
}

/// 筛选页空态引导卡片。
class const SortEmptyGuideCard({
  super.key,
  required final ValueNotifier<bool> filterShowNotifier,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return AppSurfaceCard(
      padding: Padding24,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: palette.accentSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.filter_list_rounded,
              size: 24,
              color: palette.accent,
            ),
          ),

          Column(
            spacing: 6,
            children: [
              ScalableText(
                '透过筛选以获取番剧信息',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppFontSize.s16,
                  color: palette.textPrimary,
                ),
              ),

              ScalableText(
                '调整上方筛选条件并点击「开始筛选」，或使用右上角搜索直接查找条目',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppFontSize.s12,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),

          ValueListenableBuilder<bool>(
            valueListenable: filterShowNotifier,
            builder: (_, isExpanded, _) {
              if (isExpanded) return const SizedBox.shrink();
              return Material(
                color: palette.accentSoft,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => filterShowNotifier.value = true,
                  child: Padding(
                    padding: PaddingH16V6,
                    child: ScalableText(
                      '展开筛选条件',
                      style: TextStyle(
                        fontSize: AppFontSize.s12,
                        color: palette.accent,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// 筛选结果底部波浪提示。
class const SortWaveFooter({
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedWaveFooter(
            waveHeight: 60,
            painter: Paint(),
          ),

          SizedBox(
            height: 60,
            child: Center(
              child: ScalableText(
                '已经到底了 · 上滑载入更多信息',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppFontSize.s12,
                  color: palette.textTertiary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 筛选页悬浮回顶部按钮。
class const SortBackToTopButton({
  super.key,
  required final ValueNotifier<bool> showBackToTopNotifier,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Positioned(
      right: 12,
      bottom: 16 + MediaQuery.paddingOf(context).bottom,
      child: ValueListenableBuilder<bool>(
        valueListenable: showBackToTopNotifier,
        builder: (_, visible, child) {
          return IgnorePointer(
            ignoring: !visible,
            child: AnimatedOpacity(
              opacity: visible ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 160),
              child: child!,
            ),
          );
        },
        child: Semantics(
          button: true,
          label: '回顶部',
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: palette.dockShadow,
            ),
            child: ClipOval(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                child: Material(
                  color: palette.dockBg,
                  shape: CircleBorder(
                    side: BorderSide(color: palette.dockBorder),
                  ),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: onTap,
                    child: SizedBox(
                      width: 42,
                      height: 42,
                      child: Icon(
                        Icons.arrow_upward_rounded,
                        size: 18,
                        color: palette.accent,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
