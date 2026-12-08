import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';

class const BangumiTabContentSelect({
  super.key,
  required final ValueNotifier<bool> selectOffstageNotifier,
  required final ValueNotifier<bool> selectOffstageAnimatedNotifier,
  required final List selectedList,
  final int initialIndex = 0,
  final Function(int)? onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final currentTime = DateTime.now();
    final int todayIndex = currentTime.weekday - 1;

    return ValueListenableBuilder<bool>(
      valueListenable: selectOffstageAnimatedNotifier,
      builder: (_, isExpanded, _) {
        return AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          onEnd: () {
            if (!isExpanded && !selectOffstageNotifier.value) {
              selectOffstageNotifier.value = true;
            }
          },
          child: isExpanded
            ? Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Container(
                  padding: Padding6,
                  decoration: BoxDecoration(
                    color: palette.canvas,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: palette.border),
                  ),
                  child: Row(
                    spacing: 6,
                    children: List.generate(WeekDay.values.length, (dayIdx) {
                      final DateTime date = currentTime.add(
                        Duration(days: dayIdx - todayIndex),
                      );
                      final bool isSelected = dayIdx == initialIndex;
                      final bool isToday = dayIdx == todayIndex;

                      return Expanded(
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => onTap?.call(dayIdx),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              curve: Curves.easeOutCubic,
                              padding: PaddingV6,
                              decoration: BoxDecoration(
                                color: isSelected ? palette.accentSoft : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                spacing: 3,
                                children: [
                                  ScalableText(
                                    WeekDay.values[dayIdx].dayText,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: AppFontSize.s14,
                                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                      color: isSelected ? palette.accent : palette.textPrimary,
                                    ),
                                  ),

                                  Text(
                                    '${date.month}/${date.day}',
                                    maxLines: 1,
                                    softWrap: false,
                                    overflow: TextOverflow.fade,
                                    style: TextStyle(
                                      fontSize: AppFontSize.s12,
                                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                                      fontFamilyFallback: convertSystemFontFamily(),
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                      color: isSelected ? palette.accent : palette.textTertiary,
                                    ),
                                  ),

                                  Container(
                                    width: 4,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: isToday ? palette.accent : Colors.transparent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              )
            : const SizedBox.shrink(),
        );
      },
    );
  }
}
