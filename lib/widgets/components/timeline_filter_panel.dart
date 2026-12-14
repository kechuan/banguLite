import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';

/// 时间线桌面端右侧可展开分类筛选面板。
class const TimelineFilterPanel({
  super.key,
  required final ValueNotifier<int> selectedIndexNotifier,
  required final ValueNotifier<BangumiSurfGroupType> groupTypeNotifier,
  required final ValueNotifier<BangumiTimelineSortType> timelineSortTypeNotifier,
  required final bool isLoggedIn,
  required final ValueChanged<int> onSelectCategory,
  required final ValueChanged<BangumiSurfGroupType> onSelectGroupFilter,
  required final ValueChanged<BangumiTimelineSortType> onSelectTimelineFilter,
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
                  TimelineCategoryExpandableTile(
                    type: BangumiSurfTimelineType.all,
                    icon: Icons.grid_view_rounded,
                    subtitle: '聚合全站最新动态与话题',
                    isActive: selectedIndex == BangumiSurfTimelineType.all.index,
                    onTap: () => onSelectCategory(BangumiSurfTimelineType.all.index),
                  ),

                  TimelineCategoryExpandableTile(
                    type: BangumiSurfTimelineType.subject,
                    icon: Icons.live_tv_rounded,
                    subtitle: '番剧与作品讨论帖',
                    isActive: selectedIndex == BangumiSurfTimelineType.subject.index,
                    onTap: () => onSelectCategory(BangumiSurfTimelineType.subject.index),
                  ),

                  ValueListenableBuilder<BangumiSurfGroupType>(
                    valueListenable: groupTypeNotifier,
                    builder: (_, currentGroupType, _) {
                      final bool active = selectedIndex == BangumiSurfTimelineType.group.index;
                      final groupColors = resolveTimelineTypeColor(
                        BangumiSurfTimelineType.group,
                        palette,
                      );
                      return TimelineCategoryExpandableTile(
                        type: BangumiSurfTimelineType.group,
                        icon: BangumiSocialHubType.group.iconData,
                        subtitle: active ? '当前范围：${currentGroupType.typeName}' : '小组话题流',
                        isActive: active,
                        onTap: () => onSelectCategory(BangumiSurfTimelineType.group.index),
                        expandedChild: TimelineSubFilterGrid<BangumiSurfGroupType>(
                          accentColor: groupColors.foregroundColor,
                          options: BangumiSurfGroupType.values,
                          selectedOption: isLoggedIn ? currentGroupType : BangumiSurfGroupType.all,
                          labelBuilder: (item) => item.typeName,
                          isOptionDisabled: (item) => !isLoggedIn && item != BangumiSurfGroupType.all,
                          onSelected: onSelectGroupFilter,
                        ),
                      );
                    },
                  ),

                  ValueListenableBuilder<BangumiTimelineSortType>(
                    valueListenable: timelineSortTypeNotifier,
                    builder: (_, currentSortType, _) {
                      final bool active = selectedIndex == BangumiSurfTimelineType.timeline.index;
                      final timelineColors = resolveTimelineTypeColor(
                        BangumiSurfTimelineType.timeline,
                        palette,
                      );
                      return TimelineCategoryExpandableTile(
                        type: BangumiSurfTimelineType.timeline,
                        icon: BangumiSocialHubType.timeline.iconData,
                        subtitle: active ? '当前范围：${currentSortType.typeName}' : '班友动态与吐槽',
                        isActive: active,
                        onTap: () => onSelectCategory(BangumiSurfTimelineType.timeline.index),
                        expandedChild: TimelineSubFilterGrid<BangumiTimelineSortType>(
                          accentColor: timelineColors.foregroundColor,
                          options: BangumiTimelineSortType.values,
                          selectedOption: isLoggedIn ? currentSortType : BangumiTimelineSortType.all,
                          labelBuilder: (item) => item.typeName,
                          isOptionDisabled: (item) => !isLoggedIn && item != BangumiTimelineSortType.all,
                          onSelected: onSelectTimelineFilter,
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

class const TimelineCategoryExpandableTile({
  super.key,
  required final BangumiSurfTimelineType type,
  required final IconData icon,
  required final String subtitle,
  required final bool isActive,
  required final VoidCallback onTap,
  final Widget? expandedChild,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final typeColors = resolveTimelineTypeColor(type, palette);
    final Color softColor = typeColors.backgroundColor;
    final Color accentColor = typeColors.foregroundColor;
    final bool hasSubOptions = expandedChild != null;
    final bool showExpanded = isActive && hasSubOptions;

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
                        size: 18,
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
                              fontWeight: isActive ? FontWeight.bold : null,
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

class const TimelineSubFilterGrid<T>({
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
    final Color disabledTextColor = palette.textDisabled;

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
                          fontWeight: selected ? FontWeight.bold : null,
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
  required final ValueChanged<BangumiSurfGroupType> onSelectGroupFilter,
  required final ValueChanged<BangumiTimelineSortType> onSelectTimelineFilter,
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
              activeBackgroundColor: palette.machaSoft,
              activeForegroundColor: palette.machaFg,
              onTap: () => onSelectCategory(BangumiSurfTimelineType.all.index),
            ),

            TimelineFilterTabPill(
              label: BangumiSurfTimelineType.subject.typeName,
              active: selectedIndex == BangumiSurfTimelineType.subject.index,
              activeBackgroundColor: palette.amberSoft,
              activeForegroundColor: palette.amberFg,
              onTap: () => onSelectCategory(BangumiSurfTimelineType.subject.index),
            ),

            ValueListenableBuilder<BangumiSurfGroupType>(
              valueListenable: groupTypeNotifier,
              builder: (_, groupType, _) {
                final bool active = selectedIndex == BangumiSurfTimelineType.group.index;
                final String label =
                  groupType == BangumiSurfGroupType.all ?
                  BangumiSurfTimelineType.group.typeName :
                  groupType.typeName;

                return TimelineFilterPopupPill<BangumiSurfGroupType>(
                  label: isLoggedIn ? label : BangumiSurfTimelineType.group.typeName,
                  active: active,
                  activeBackgroundColor: palette.seaSoft,
                  activeForegroundColor: palette.seaFg,
                  items: BangumiSurfGroupType.values,
                  selectedValue: isLoggedIn ? groupType : BangumiSurfGroupType.all,
                  onTap: () => onSelectCategory(BangumiSurfTimelineType.group.index),
                  itemLabelBuilder: (item) => item.typeName,
                  isOptionDisabled: (item) => !isLoggedIn && item != BangumiSurfGroupType.all,
                  onSelected: onSelectGroupFilter,
                );
              },
            ),

            ValueListenableBuilder<BangumiTimelineSortType>(
              valueListenable: timelineSortTypeNotifier,
              builder: (_, sortType, _) {
                final bool active = selectedIndex == BangumiSurfTimelineType.timeline.index;
                final String label =
                  sortType == BangumiTimelineSortType.all ?
                  BangumiSurfTimelineType.timeline.typeName :
                  sortType.typeName;

                return TimelineFilterPopupPill<BangumiTimelineSortType>(
                  label: isLoggedIn ? label : BangumiSurfTimelineType.timeline.typeName,
                  active: active,
                  activeBackgroundColor: palette.machaSoft,
                  activeForegroundColor: palette.machaFg,
                  items: BangumiTimelineSortType.values,
                  selectedValue: isLoggedIn ? sortType : BangumiTimelineSortType.all,
                  itemLabelBuilder: (item) => item.typeName,
                  onTap: () => onSelectCategory(BangumiSurfTimelineType.timeline.index),
                  isOptionDisabled: (item) => !isLoggedIn && item != BangumiTimelineSortType.all,
                  onSelected: onSelectTimelineFilter,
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
  required final Color activeBackgroundColor,
  required final Color activeForegroundColor,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {

    return TimelineFilterPopupPill(
      label: label,
      active: active,
      activeBackgroundColor: activeBackgroundColor,
      activeForegroundColor: activeForegroundColor,
      onTap: onTap,
    );

  }
}

class const TimelineFilterPopupPill<T>({
  super.key,
  required final String label,
  required final bool active,
  required final Color activeBackgroundColor,
  required final Color activeForegroundColor,
  required final VoidCallback onTap,

  final List<T>? items,
  final T? selectedValue,
  final String Function(T)? itemLabelBuilder,
  final ValueChanged<T>? onSelected,
  final bool Function(T)? isOptionDisabled,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final Color foregroundColor = active ? activeForegroundColor : palette.textSecondary;
    final Color disabledTextColor = palette.textDisabled;

    return Material(
      color: active ? activeBackgroundColor : Colors.transparent,
      borderRadius: BorderRadius.circular(kSocialHubRadiusPill),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: PaddingH12V6,
          
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 2,
            children: [
        
              ScalableText(
                label,
                style: TextStyle(
                  fontSize: AppFontSize.s13,
                  fontWeight: active ? FontWeight.bold : null,
                  color: foregroundColor,
                ),
              ),

              if(items != null)
              PopupMenuButton<T>(
                initialValue: selectedValue,
                color: palette.surface,
                surfaceTintColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(kSocialHubRadiusMd),
                  side: BorderSide(color: palette.border),
                ),
                onSelected: onSelected,
                itemBuilder: (_) => items!.map((item) {
                  final bool disabled = isOptionDisabled?.call(item) ?? false;
                  final bool isCurrent = !disabled && item == selectedValue;
                  return PopupMenuItem<T>(
                    value: item,
                    enabled: !disabled,
                    child: ScalableText(
                      itemLabelBuilder!(item),
                      style: TextStyle(
                        fontSize: AppFontSize.s14,
                        fontWeight: isCurrent ? FontWeight.bold : null,
                        color:
                          disabled ?
                          disabledTextColor :
                          (isCurrent ? activeForegroundColor : palette.textPrimary),
                      ),
                    ),
                  );
                }).toList(),
                    
                child: Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: foregroundColor)
              ),
            ],
          ),
        ),
      ),
    );

  }
}
