import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';

/// 时间线桌面端右侧手风琴分类筛选面板。
class const TimelineFilterPanel({
  super.key,
  required final ValueNotifier<int> selectedIndexNotifier,
  required final ValueNotifier<BangumiSurfGroupType> groupTypeNotifier,
  required final ValueNotifier<BangumiTimelineSortType> timelineSortTypeNotifier,
  required final bool isLoggedIn,
  required final ValueChanged<int> onSelectCategory,
  required final ValueChanged<BangumiSurfGroupType> onSelectGroupScope,
  required final ValueChanged<BangumiTimelineSortType> onSelectTimelineScope,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return AppSurfaceCard(
      padding: Padding16,
      elevated: true,
      child: ValueListenableBuilder<int>(
        valueListenable: selectedIndexNotifier,
        builder: (_, selectedIndex, _) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  ScalableText(
                    '动态分类与筛选',
                    style: TextStyle(
                      fontSize: AppFontSize.s16,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),

                  ScalableText(
                    '选中带细则的分类将自动展开范围',
                    style: TextStyle(
                      fontSize: AppFontSize.s12,
                      color: palette.textTertiary,
                    ),
                  ),
                ],
              ),

              const SocialHubDivider(),

              Column(
                spacing: 6,
                children: [
                  TimelineCategoryAccordionTile(
                    type: BangumiSurfTimelineType.all,
                    icon: Icons.grid_view_rounded,
                    subtitle: '聚合全站最新动态与话题',
                    softColor: palette.machaSoft,
                    accentColor: palette.machaFg,
                    isActive: selectedIndex == BangumiSurfTimelineType.all.index,
                    onTap: () => onSelectCategory(BangumiSurfTimelineType.all.index),
                  ),

                  TimelineCategoryAccordionTile(
                    type: BangumiSurfTimelineType.subject,
                    icon: Icons.live_tv_rounded,
                    subtitle: '番剧与作品讨论帖',
                    softColor: palette.amberSoft,
                    accentColor: palette.amberFg,
                    isActive: selectedIndex == BangumiSurfTimelineType.subject.index,
                    onTap: () => onSelectCategory(BangumiSurfTimelineType.subject.index),
                  ),

                  ValueListenableBuilder<BangumiSurfGroupType>(
                    valueListenable: groupTypeNotifier,
                    builder: (_, currentGroupScope, _) {
                      final bool active = selectedIndex == BangumiSurfTimelineType.group.index;
                      return TimelineCategoryAccordionTile(
                        type: BangumiSurfTimelineType.group,
                        icon: BangumiSocialHubType.group.iconData,
                        subtitle: active ? '当前范围：${currentGroupScope.typeName}' : '小组话题流',
                        softColor: palette.seaSoft,
                        accentColor: palette.seaFg,
                        isActive: active,
                        hasSubOptions: true,
                        onTap: () => onSelectCategory(BangumiSurfTimelineType.group.index),
                        expandedChild: TimelineSubScopeGrid<BangumiSurfGroupType>(
                          accentColor: palette.seaFg,
                          options: BangumiSurfGroupType.values,
                          selectedOption: isLoggedIn ? currentGroupScope : BangumiSurfGroupType.all,
                          labelBuilder: (item) => item.typeName,
                          isOptionDisabled: (item) => !isLoggedIn && item != BangumiSurfGroupType.all,
                          onSelected: onSelectGroupScope,
                        ),
                      );
                    },
                  ),

                  ValueListenableBuilder<BangumiTimelineSortType>(
                    valueListenable: timelineSortTypeNotifier,
                    builder: (_, currentSortScope, _) {
                      final bool active = selectedIndex == BangumiSurfTimelineType.timeline.index;
                      return TimelineCategoryAccordionTile(
                        type: BangumiSurfTimelineType.timeline,
                        icon: BangumiSocialHubType.timeline.iconData,
                        subtitle: active ? '当前范围：${currentSortScope.typeName}' : '班友动态与吐槽',
                        softColor: palette.machaSoft,
                        accentColor: palette.machaFg,
                        isActive: active,
                        hasSubOptions: true,
                        onTap: () => onSelectCategory(BangumiSurfTimelineType.timeline.index),
                        expandedChild: TimelineSubScopeGrid<BangumiTimelineSortType>(
                          accentColor: palette.machaFg,
                          options: BangumiTimelineSortType.values,
                          selectedOption: isLoggedIn ? currentSortScope : BangumiTimelineSortType.all,
                          labelBuilder: (item) => item.typeName,
                          isOptionDisabled: (item) => !isLoggedIn && item != BangumiTimelineSortType.all,
                          onSelected: onSelectTimelineScope,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class const TimelineCategoryAccordionTile({
  super.key,
  required final BangumiSurfTimelineType type,
  required final IconData icon,
  required final String subtitle,
  required final Color softColor,
  required final Color accentColor,
  required final bool isActive,
  required final VoidCallback onTap,
  final bool hasSubOptions = false,
  final Widget? expandedChild,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final bool showExpanded = isActive && hasSubOptions && expandedChild != null;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: isActive ? softColor : palette.canvas,
        borderRadius: BorderRadius.circular(kSocialHubRadiusMd),
        border: Border.all(
          color:
            isActive ?
            accentColor.withValues(alpha: 0.55) :
            palette.border.withValues(alpha: 0.55),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: Padding12,
                child: Row(
                  spacing: 12,
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: isActive ? palette.surface : palette.subtle,
                        borderRadius: BorderRadius.circular(kSocialHubRadiusSm),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        icon,
                        size: 16,
                        color: isActive ? accentColor : palette.textSecondary,
                      ),
                    ),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          ScalableText(
                            type.typeName,
                            style: TextStyle(
                              fontSize: AppFontSize.s14,
                              fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                              color: isActive ? accentColor : palette.textPrimary,
                            ),
                          ),

                          ScalableText(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppFontSize.s12,
                              color:
                                isActive ?
                                accentColor.withValues(alpha: 0.85) :
                                palette.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (hasSubOptions)
                      AnimatedRotation(
                        turns: showExpanded ? 0.5 : 0,
                        duration: const Duration(milliseconds: 220),
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 18,
                          color: isActive ? accentColor : palette.textTertiary,
                        ),
                      )
                    else if (isActive)
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accentColor,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),

          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child:
              showExpanded ?
              Padding(
                padding: PaddingH12 + const EdgeInsetsDirectional.only(bottom: 12),
                child: Column(
                  spacing: 12,
                  children: [
                    SocialHubDivider(color: accentColor.withValues(alpha: 0.22)),

                    expandedChild!,
                  ],
                ),
              ) :
              const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class const TimelineSubScopeGrid<T>({
  super.key,
  required final Color accentColor,
  required final List<T> options,
  required final T selectedOption,
  required final String Function(T) labelBuilder,
  required final ValueChanged<T> onSelected,
  final bool Function(T)? isOptionDisabled,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final Color disabledTextColor = palette.textTertiary.withValues(
      alpha: palette.isDark ? 0.42 : 0.52,
    );

    return LayoutBuilder(
      builder: (_, constraints) {
        final double itemWidth = (constraints.maxWidth - 6) / 2;

        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: options.map((option) {
            final bool disabled = isOptionDisabled?.call(option) ?? false;
            final bool selected = !disabled && option == selectedOption;

            final Widget optionTile = DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(kSocialHubRadiusSm),
                boxShadow: selected ? palette.buttonShadow : null,
              ),
              child: Material(
                color:
                  disabled ?
                  palette.subtle.withValues(alpha: 0.72) :
                  palette.surface.withValues(alpha: selected ? 1.0 : 0.65),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(kSocialHubRadiusSm),
                  side: BorderSide(
                    color:
                      disabled ?
                      palette.border.withValues(alpha: 0.32) :
                      (
                        selected ?
                        accentColor.withValues(alpha: 0.75) :
                        palette.border.withValues(alpha: 0.45)
                      ),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: disabled ? null : () => onSelected(option),
                  child: Padding(
                    padding: PaddingV6,
                    child: Center(
                      child: ScalableText(
                        labelBuilder(option),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppFontSize.s12,
                          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                          color:
                            disabled ?
                            disabledTextColor :
                            (selected ? accentColor : palette.textSecondary),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );

            return SizedBox(
              width: itemWidth,
              child:
                disabled ?
                Tooltip(
                  message: '登录后可用',
                  child: optionTile,
                ) :
                optionTile,
            );
          }).toList(),
        );
      },
    );
  }
}

/// 时间线移动端顶部紧凑横向筛选条。
class const TimelineCompactFilterBar({
  super.key,
  required final ValueNotifier<int> selectedIndexNotifier,
  required final ValueNotifier<BangumiSurfGroupType> groupTypeNotifier,
  required final ValueNotifier<BangumiTimelineSortType> timelineSortTypeNotifier,
  required final bool isLoggedIn,
  required final ValueChanged<int> onSelectCategory,
  required final ValueChanged<BangumiSurfGroupType> onSelectGroupScope,
  required final ValueChanged<BangumiTimelineSortType> onSelectTimelineScope,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return ValueListenableBuilder<int>(
      valueListenable: selectedIndexNotifier,
      builder: (_, selectedIndex, _) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: 6,
          children: [
            TimelineFilterTabPill(
              label: BangumiSurfTimelineType.all.typeName,
              active: selectedIndex == BangumiSurfTimelineType.all.index,
              activeBg: palette.machaSoft,
              activeFg: palette.machaFg,
              onTap: () => onSelectCategory(BangumiSurfTimelineType.all.index),
            ),

            TimelineFilterTabPill(
              label: BangumiSurfTimelineType.subject.typeName,
              active: selectedIndex == BangumiSurfTimelineType.subject.index,
              activeBg: palette.amberSoft,
              activeFg: palette.amberFg,
              onTap: () => onSelectCategory(BangumiSurfTimelineType.subject.index),
            ),

            ValueListenableBuilder<BangumiSurfGroupType>(
              valueListenable: groupTypeNotifier,
              builder: (_, groupScope, _) {
                final bool active = selectedIndex == BangumiSurfTimelineType.group.index;
                final String label =
                  groupScope == BangumiSurfGroupType.all ?
                  BangumiSurfTimelineType.group.typeName :
                  groupScope.typeName;

                return TimelineFilterPopupPill<BangumiSurfGroupType>(
                  label: isLoggedIn ? label : BangumiSurfTimelineType.group.typeName,
                  active: active,
                  activeBg: palette.seaSoft,
                  activeFg: palette.seaFg,
                  items: BangumiSurfGroupType.values,
                  selectedValue: isLoggedIn ? groupScope : BangumiSurfGroupType.all,
                  itemLabelBuilder: (item) => item.typeName,
                  isOptionDisabled: (item) => !isLoggedIn && item != BangumiSurfGroupType.all,
                  onSelected: onSelectGroupScope,
                );
              },
            ),

            ValueListenableBuilder<BangumiTimelineSortType>(
              valueListenable: timelineSortTypeNotifier,
              builder: (_, sortScope, _) {
                final bool active = selectedIndex == BangumiSurfTimelineType.timeline.index;
                final String label =
                  sortScope == BangumiTimelineSortType.all ?
                  BangumiSurfTimelineType.timeline.typeName :
                  sortScope.typeName;

                return TimelineFilterPopupPill<BangumiTimelineSortType>(
                  label: isLoggedIn ? label : BangumiSurfTimelineType.timeline.typeName,
                  active: active,
                  activeBg: palette.machaSoft,
                  activeFg: palette.machaFg,
                  items: BangumiTimelineSortType.values,
                  selectedValue: isLoggedIn ? sortScope : BangumiTimelineSortType.all,
                  itemLabelBuilder: (item) => item.typeName,
                  isOptionDisabled: (item) => !isLoggedIn && item != BangumiTimelineSortType.all,
                  onSelected: onSelectTimelineScope,
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class const TimelineFilterTabPill({
  super.key,
  required final String label,
  required final bool active,
  required final Color activeBg,
  required final Color activeFg,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Material(
      color: active ? activeBg : Colors.transparent,
      borderRadius: BorderRadius.circular(kSocialHubRadiusPill),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: PaddingH12V6,
          child: ScalableText(
            label,
            style: TextStyle(
              fontSize: AppFontSize.s13,
              fontWeight: active ? FontWeight.w600 : FontWeight.w500,
              color: active ? activeFg : palette.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class const TimelineFilterPopupPill<T>({
  super.key,
  required final String label,
  required final bool active,
  required final Color activeBg,
  required final Color activeFg,
  required final List<T> items,
  required final T selectedValue,
  required final String Function(T) itemLabelBuilder,
  required final ValueChanged<T> onSelected,
  final bool Function(T)? isOptionDisabled,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final Color fg = active ? activeFg : palette.textSecondary;
    final Color disabledTextColor = palette.textTertiary.withValues(
      alpha: palette.isDark ? 0.42 : 0.52,
    );

    return PopupMenuButton<T>(
      tooltip: label,
      initialValue: selectedValue,
      color: palette.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kSocialHubRadiusMd),
        side: BorderSide(color: palette.border),
      ),
      onSelected: onSelected,
      itemBuilder: (_) => items.map((item) {
        final bool disabled = isOptionDisabled?.call(item) ?? false;
        final bool isCurrent = !disabled && item == selectedValue;
        return PopupMenuItem<T>(
          value: item,
          enabled: !disabled,
          child: ScalableText(
            itemLabelBuilder(item),
            style: TextStyle(
              fontSize: AppFontSize.s14,
              fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w400,
              color:
                disabled ?
                disabledTextColor :
                (isCurrent ? activeFg : palette.textPrimary),
            ),
          ),
        );
      }).toList(),
      child: Container(
        padding: PaddingH12V6,
        decoration: BoxDecoration(
          color: active ? activeBg : Colors.transparent,
          borderRadius: BorderRadius.circular(kSocialHubRadiusPill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 2,
          children: [
            ScalableText(
              label,
              style: TextStyle(
                fontSize: AppFontSize.s13,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color: fg,
              ),
            ),

            Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: fg),
          ],
        ),
      ),
    );
  }
}
