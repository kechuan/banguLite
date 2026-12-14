import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/max_number_input_formatter.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 结构化番剧筛选条件，统一 API 参数组装与顶部摘要胶囊展示。
class const SortFilterQuery({
  required final int startYear,
  required final int startMonth,
  required final int endYear,
  required final int endMonth,
  final int? minRank,
  final int? maxRank,
  final double minScore = 0.0,
  final double maxScore = 10.0,
  final List<String> tags = const [],
}) {
  static const int defaultMinRank = 2;
  static const int defaultMaxRank = 99999;

  List<String> get airDateRange => [
    '>=$startYear-${convertDigitNumString(startMonth)}-01',
    '<=$endYear-${convertDigitNumString(endMonth)}-01',
  ];

  List<String> get rankRange => [
    '>=${minRank ?? defaultMinRank}',
    '<${maxRank ?? defaultMaxRank}',
  ];

  List<String> get ratingRange => [
    '>=${minScore.toStringAsFixed(1)}',
    '<${maxScore.toStringAsFixed(1)}',
  ];

  Map<String, dynamic> toApiFilter() => {
    'rank': rankRange,
    'rating': ratingRange,
    'air_date': airDateRange,
    'tag': List<String>.of(tags),
  };

  List<String> get summaryPills {
    final List<String> pills = [
      '$startYear-${convertDigitNumString(startMonth)} ~ '
      '$endYear-${convertDigitNumString(endMonth)}',
    ];

    final int effectiveMinRank = minRank ?? defaultMinRank;
    final int effectiveMaxRank = maxRank ?? defaultMaxRank;
    if (effectiveMinRank != defaultMinRank || effectiveMaxRank != defaultMaxRank) {
      final String maxLabel =
        effectiveMaxRank == defaultMaxRank ? '∞' : '$effectiveMaxRank';
      pills.add('排名 #$effectiveMinRank~$maxLabel');
    }

    final String minScoreText = minScore.toStringAsFixed(1);
    final String maxScoreText = maxScore.toStringAsFixed(1);
    if (minScoreText != '0.0' || maxScoreText != '10.0') {
      pills.add('评分 $minScoreText~$maxScoreText');
    }

    for (final tag in tags) {
      pills.add('#$tag');
    }
    return pills;
  }
}

class const Searchfilter({
  super.key,
  final ValueChanged<SortFilterQuery>? onSubmit,
}) extends StatefulWidget {
  @override
  State<Searchfilter> createState() => SearchfilterState();
}

class SearchfilterState extends State<Searchfilter> {
  final ValueNotifier<RangeValues> ratingRangeNotifier =
    ValueNotifier<RangeValues>(const RangeValues(0, 1));

  final TextEditingController yearEditingControllerStart =
    TextEditingController(text: '${DateTime.now().year}');
  final TextEditingController yearEditingControllerEnd =
    TextEditingController(text: '${DateTime.now().year}');

  final TextEditingController tagsEditingController = TextEditingController();
  final TextEditingController rankEditingControllerStart = TextEditingController();
  final TextEditingController rankEditingControllerEnd = TextEditingController();

  int startMonth = 1;
  int endMonth = DateTime.now().month;
  final List<String> tagsList = [];

  @override
  void dispose() {
    ratingRangeNotifier.dispose();
    yearEditingControllerStart.dispose();
    yearEditingControllerEnd.dispose();
    tagsEditingController.dispose();
    rankEditingControllerStart.dispose();
    rankEditingControllerEnd.dispose();
    super.dispose();
  }

  void addTag() {
    final String raw = tagsEditingController.text.trim();
    if (raw.isEmpty) return;

    setState(() {
      if (!tagsList.contains(raw)) {
        tagsList.add(raw);
      }
      tagsEditingController.clear();
    });
  }

  void resetFilters() {
    final DateTime now = DateTime.now();
    ratingRangeNotifier.value = const RangeValues(0, 1);
    setState(() {
      yearEditingControllerStart.text = '${now.year}';
      yearEditingControllerEnd.text = '${now.year}';
      startMonth = 1;
      endMonth = now.month;
      rankEditingControllerStart.clear();
      rankEditingControllerEnd.clear();
      tagsEditingController.clear();
      tagsList.clear();
    });
  }

  void submitFilters() {
    FocusScope.of(context).unfocus();
    fadeToaster(
      color: getCurrentThemeColor(context),
      context: context,
      message: '开始搜索',
    );

    final int fallbackYear = DateTime.now().year;
    final int startYear =
      int.tryParse(yearEditingControllerStart.text.trim()) ?? fallbackYear;
    final int endYear =
      int.tryParse(yearEditingControllerEnd.text.trim()) ?? fallbackYear;

    if (yearEditingControllerStart.text.trim().isEmpty) {
      yearEditingControllerStart.text = '$startYear';
    }
    if (yearEditingControllerEnd.text.trim().isEmpty) {
      yearEditingControllerEnd.text = '$endYear';
    }

    final RangeValues currentRating = ratingRangeNotifier.value;
    final SortFilterQuery query = SortFilterQuery(
      startYear: startYear,
      startMonth: startMonth,
      endYear: endYear,
      endMonth: endMonth,
      minRank: int.tryParse(rankEditingControllerStart.text.trim()),
      maxRank: int.tryParse(rankEditingControllerEnd.text.trim()),
      minScore: currentRating.start * 10,
      maxScore: currentRating.end * 10,
      tags: List<String>.unmodifiable(tagsList),
    );

    debugPrint('[Searchfilter] submit: ${query.toApiFilter()}');
    widget.onSubmit?.call(query);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.canvas,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: LayoutBuilder(
          builder: (_, constraints) {
            final bool isWide = constraints.maxWidth >= 680;
            final Widget dateCell = SearchFilterDateCell(
              yearEditingControllerStart: yearEditingControllerStart,
              yearEditingControllerEnd: yearEditingControllerEnd,
              startMonth: startMonth,
              endMonth: endMonth,
              onStartMonthSelected: (month) => setState(() => startMonth = month),
              onEndMonthSelected: (month) => setState(() => endMonth = month),
            );
            final Widget rankCell = SearchFilterRankCell(
              rankEditingControllerStart: rankEditingControllerStart,
              rankEditingControllerEnd: rankEditingControllerEnd,
            );
            final Widget ratingCell = SearchFilterRatingCell(
              ratingRangeNotifier: ratingRangeNotifier,
            );
            final Widget tagCell = SearchFilterTagCell(
              tagsEditingController: tagsEditingController,
              tagsList: tagsList,
              onAddTag: addTag,
              onRemoveTagAt: (index) => setState(() => tagsList.removeAt(index)),
            );

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isWide) ...[
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: dateCell),
                        VerticalDivider(width: 1, thickness: 1, color: palette.border),
                        Expanded(child: rankCell),
                      ],
                    ),
                  ),

                  Divider(height: 1, thickness: 1, color: palette.border),

                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: ratingCell),
                        VerticalDivider(width: 1, thickness: 1, color: palette.border),
                        Expanded(child: tagCell),
                      ],
                    ),
                  ),
                ] else ...[
                  dateCell,
                  Divider(height: 1, thickness: 1, color: palette.border),
                  rankCell,
                  Divider(height: 1, thickness: 1, color: palette.border),
                  ratingCell,
                  Divider(height: 1, thickness: 1, color: palette.border),
                  tagCell,
                ],

                Divider(height: 1, thickness: 1, color: palette.border),

                Padding(
                  padding: PaddingH12V6,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    spacing: 6,
                    children: [
                      Material(
                        color: palette.subtle,
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: resetFilters,
                          child: Padding(
                            padding: PaddingH12V6,
                            child: ScalableText(
                              '重置',
                              style: TextStyle(
                                fontSize: AppFontSize.s12,
                                color: palette.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),

                      Material(
                        color: palette.accent,
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: submitFilters,
                          child: Padding(
                            padding: PaddingH12V6,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: 6,
                              children: [
                                const Icon(
                                  Icons.search_rounded,
                                  size: 18,
                                  color: Colors.white,
                                ),

                                ScalableText(
                                  '开始筛选',
                                  style: TextStyle(
                                    fontSize: AppFontSize.s12,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 筛选行左侧固定宽度标签。
class const SearchFilterRowLabel({
  super.key,
  required final String label,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return SizedBox(
      width: 36,
      child: ScalableText(
        label,
        maxLines: 1,
        style: TextStyle(
          fontSize: AppFontSize.s12,
          color: palette.textSecondary,
        ),
      ),
    );
  }
}

/// 日期筛选区间单元。
class const SearchFilterDateCell({
  super.key,
  required final TextEditingController yearEditingControllerStart,
  required final TextEditingController yearEditingControllerEnd,
  required final int startMonth,
  required final int endMonth,
  required final ValueChanged<int> onStartMonthSelected,
  required final ValueChanged<int> onEndMonthSelected,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Padding(
      padding: PaddingH12V6,
      child: Row(
        spacing: 6,
        children: [
          const SearchFilterRowLabel(label: '日期'),

          Expanded(
            child: Row(
              spacing: 6,
              children: [
                Expanded(
                  child: SearchFilterCompactDatePill(
                    key: const ValueKey('monthStartSelect'),
                    yearController: yearEditingControllerStart,
                    month: startMonth,
                    onMonthSelected: onStartMonthSelected,
                  ),
                ),

                Text(
                  '~',
                  style: TextStyle(fontSize: AppFontSize.s12, color: palette.textTertiary),
                ),

                Expanded(
                  child: SearchFilterCompactDatePill(
                    key: const ValueKey('monthEndSelect'),
                    yearController: yearEditingControllerEnd,
                    month: endMonth,
                    onMonthSelected: onEndMonthSelected,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 紧凑年/月输入胶囊。
class const SearchFilterCompactDatePill({
  super.key,
  required final TextEditingController yearController,
  required final int month,
  required final ValueChanged<int> onMonthSelected,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Container(
      height: 36,
      padding: PaddingH6,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          Flexible(
            flex: 2,
            child: TextField(
              controller: yearController,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              maxLines: 1,
              style: TextStyle(
                fontSize: AppFontSize.s13,
                color: palette.textPrimary,
                fontFamilyFallback: convertSystemFontFamily(),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              decoration: const InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4),
                MaxValueFormatter(DateTime.now().year),
              ],
            ),
          ),

          Text(
            '/',
            style: TextStyle(fontSize: AppFontSize.s12, color: palette.textTertiary),
          ),

          Flexible(
            flex: 3,
            child: PopupMenuButton<int>(
              tooltip: '',
              initialValue: month,
              color: palette.surface,
              surfaceTintColor: Colors.transparent,
              constraints: const BoxConstraints(maxHeight: 240, minWidth: 84),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: palette.border),
              ),
              onSelected: onMonthSelected,
              itemBuilder: (_) => List.generate(12, (idx) {
                final int m = idx + 1;
                return PopupMenuItem<int>(
                  value: m,
                  height: 36,
                  child: Text(
                    '${convertDigitNumString(m)} 月',
                    style: TextStyle(
                      fontSize: AppFontSize.s14,
                      fontWeight: m == month ? FontWeight.bold : null,
                      color: m == month ? palette.accent : palette.textPrimary,
                      fontFamilyFallback: convertSystemFontFamily(),
                    ),
                  ),
                );
              }),
              child: Padding(
                padding: const EdgeInsets.only(left: 6, top: 6, bottom: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      convertDigitNumString(month),
                      style: TextStyle(
                        fontSize: AppFontSize.s12,
                        color: palette.accent,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
            
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: palette.accent,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 排名筛选区间单元。
class const SearchFilterRankCell({
  super.key,
  required final TextEditingController rankEditingControllerStart,
  required final TextEditingController rankEditingControllerEnd,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Padding(
      padding: PaddingH12V6,
      child: Row(
        spacing: 6,
        children: [
          const SearchFilterRowLabel(label: '排名'),

          Expanded(
            child: Row(
              spacing: 6,
              children: [
                Expanded(
                  child: SearchFilterCompactNumberBox(
                    controller: rankEditingControllerStart,
                    hintText: '起始',
                  ),
                ),

                Text(
                  '~',
                  style: TextStyle(fontSize: AppFontSize.s12, color: palette.textTertiary),
                ),

                Expanded(
                  child: SearchFilterCompactNumberBox(
                    controller: rankEditingControllerEnd,
                    hintText: '不限',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 紧凑数字输入框。
class const SearchFilterCompactNumberBox({
  super.key,
  required final TextEditingController controller,
  required final String hintText,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Container(
      height: 36,
      alignment: Alignment.center,
      padding: PaddingH6,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: palette.border),
      ),
      child: TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        maxLines: 1,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: TextStyle(
          fontSize: AppFontSize.s12,
          color: palette.textPrimary,
          fontFamilyFallback: convertSystemFontFamily(),
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
        decoration: InputDecoration(
          isDense: true,
          border: InputBorder.none,
          contentPadding: EdgeInsets.zero,
          hintText: hintText,
          hintStyle: TextStyle(
            fontSize: AppFontSize.s12,
            color: palette.textTertiary,
            fontFamilyFallback: convertSystemFontFamily(),
          ),
        ),
      ),
    );
  }
}

/// 评分区间滑块单元：独立监听 [ratingRangeNotifier]，拖动时不触发表单整体重建。
class const SearchFilterRatingCell({
  super.key,
  required final ValueNotifier<RangeValues> ratingRangeNotifier,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Padding(
      padding: PaddingH12V6,
      child: ValueListenableBuilder<RangeValues>(
        valueListenable: ratingRangeNotifier,
        builder: (context, ratingRange, _) {
          final String readout =
            '${(ratingRange.start * 10).toStringAsFixed(1)}~${(ratingRange.end * 10).toStringAsFixed(1)}';

          return Row(
            spacing: 6,
            children: [
              const SearchFilterRowLabel(label: '评分'),

              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 4,
                    activeTrackColor: palette.accent,
                    inactiveTrackColor: palette.subtle,
                    thumbColor: palette.surface,
                    overlayColor: palette.accent.withValues(alpha: 0.14),
                    rangeThumbShape: const RoundRangeSliderThumbShape(
                      enabledThumbRadius: 6,
                      elevation: 2,
                    ),
                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                    tickMarkShape: const RoundSliderTickMarkShape(tickMarkRadius: 0),
                    rangeTrackShape: const RoundedRectRangeSliderTrackShape(),
                  ),
                  child: RangeSlider(
                    values: ratingRange,
                    divisions: 20,
                    onChanged: (values) => ratingRangeNotifier.value = values,
                  ),
                ),
              ),

              Container(
                padding: PaddingH6,
                decoration: BoxDecoration(
                  color: palette.machaSoft,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  readout,
                  style: TextStyle(
                    fontSize: AppFontSize.s12,
                    fontWeight: FontWeight.bold,
                    color: palette.machaFg,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 标签输入与已选标签芯片单元。
class const SearchFilterTagCell({
  super.key,
  required final TextEditingController tagsEditingController,
  required final List<String> tagsList,
  required final VoidCallback onAddTag,
  required final ValueChanged<int> onRemoveTagAt,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Padding(
      padding: PaddingH12V6,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          const SizedBox(
            height: 36,
            child: Align(
              alignment: Alignment.centerLeft,
              child: SearchFilterRowLabel(label: '标签'),
            ),
          ),

          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  height: 36,
                  padding: const EdgeInsets.only(left: 12, right: 6),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: palette.border),
                  ),
                  child: Row(
                    spacing: 6,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: tagsEditingController,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => onAddTag(),
                          style: TextStyle(
                            fontSize: AppFontSize.s12,
                            color: palette.textPrimary,
                            fontFamilyFallback: convertSystemFontFamily(),
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            border: InputBorder.none,
                            contentPadding: PaddingV6,
                            hintText: '添加标签',
                            hintStyle: TextStyle(
                              fontSize: AppFontSize.s12,
                              color: palette.textTertiary,
                              fontFamilyFallback: convertSystemFontFamily(),
                            ),
                          ),
                        ),
                      ),

                      Material(
                        color: palette.accentSoft,
                        borderRadius: BorderRadius.circular(6),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: onAddTag,
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: Icon(
                              Icons.add_rounded,
                              size: 18,
                              color: palette.accent,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                AnimatedSize(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topLeft,
                  child:
                    tagsList.isEmpty ?
                    const SizedBox.shrink() :
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: List.generate(tagsList.length, (index) {
                          final String tag = tagsList[index];
                          return Material(
                            color: palette.accentSoft,
                            borderRadius: BorderRadius.circular(16),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => onRemoveTagAt(index),
                              child: Padding(
                                padding: PaddingH12V6,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  spacing: 6,
                                  children: [
                                    ScalableText(
                                      '#$tag',
                                      style: TextStyle(
                                        fontSize: AppFontSize.s12,
                                        color: palette.accent,
                                      ),
                                    ),

                                    Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: palette.accent,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
