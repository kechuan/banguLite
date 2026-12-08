import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/max_number_input_formatter.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class Searchfilter extends StatefulWidget {
  const Searchfilter({
    super.key,
    this.onSubmit,
  });

  final ValueChanged<Map<String, dynamic>>? onSubmit;

  @override
  State<Searchfilter> createState() => _SearchfilterState();
}

class _SearchfilterState extends State<Searchfilter> {
  RangeValues ratingRange = const RangeValues(0, 1);

  final TextEditingController yearEditingControllerStart =
    TextEditingController(text: '${DateTime.now().year}');
  final TextEditingController yearEditingControllerEnd =
    TextEditingController(text: '${DateTime.now().year}');

  final TextEditingController tagsEditingController = TextEditingController();
  final TextEditingController rankEditingControllerStart = TextEditingController();
  final TextEditingController rankEditingControllerEnd = TextEditingController();

  Map<String, dynamic> searchFilter = BangumiDatas.sortData;
  int startMonth = 1;
  int endMonth = DateTime.now().month;
  final List<String> tagsList = [];

  @override
  void dispose() {
    yearEditingControllerStart.dispose();
    yearEditingControllerEnd.dispose();
    tagsEditingController.dispose();
    rankEditingControllerStart.dispose();
    rankEditingControllerEnd.dispose();
    super.dispose();
  }

  void _addTag() {
    final String raw = tagsEditingController.text.trim();
    if (raw.isEmpty) return;

    setState(() {
      if (!tagsList.contains(raw)) {
        tagsList.add(raw);
      }
      tagsEditingController.clear();
    });
  }

  void _resetFilters() {
    final DateTime now = DateTime.now();
    setState(() {
      yearEditingControllerStart.text = '${now.year}';
      yearEditingControllerEnd.text = '${now.year}';
      startMonth = 1;
      endMonth = now.month;
      rankEditingControllerStart.clear();
      rankEditingControllerEnd.clear();
      ratingRange = const RangeValues(0, 1);
      tagsEditingController.clear();
      tagsList.clear();
    });
  }

  void _submitFilters() {
    FocusScope.of(context).unfocus();
    fadeToaster(
      color: getCurrentThemeColor(context),
      context: context,
      message: '开始搜索',
    );

    final String minScore = (ratingRange.start * 10).toStringAsFixed(1);
    final String maxScore = (ratingRange.end * 10).toStringAsFixed(1);

    final Map<String, dynamic> filterData = {
      'rank': [
        '>=${int.tryParse(rankEditingControllerStart.text) ?? 2}',
        '<${int.tryParse(rankEditingControllerEnd.text) ?? 99999}',
      ],
      'rating': [
        '>=$minScore',
        '<$maxScore',
      ],
      'air_date': [
        '>=${yearEditingControllerStart.text}-${convertDigitNumString(startMonth)}-01',
        '<=${yearEditingControllerEnd.text}-${convertDigitNumString(endMonth)}-01',
      ],
      'tag': List<String>.from(tagsList),
    };

    searchFilter['filter'] = filterData;
    debugPrint('[Searchfilter] submit: $filterData');
    widget.onSubmit?.call(filterData);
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
          builder: (context, constraints) {
            final bool isWide = constraints.maxWidth >= 680;
            final Widget dateCell = _buildDateCell(palette);
            final Widget rankCell = _buildRankCell(palette);
            final Widget ratingCell = _buildRatingCell(palette);
            final Widget tagCell = _buildTagCell(palette);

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

                // 紧凑底栏：重置 + 开始筛选
                Padding(
                  padding: PaddingH12V6,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    spacing: 6,
                    children: [
                      Material(
                        color: palette.subtle,
                        borderRadius: BorderRadius.circular(999),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: _resetFilters,
                          child: Padding(
                            padding: PaddingH12V6,
                            child: ScalableText(
                              '重置',
                              style: TextStyle(
                                fontSize: AppFontSize.s12,
                                fontWeight: FontWeight.w500,
                                color: palette.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),

                      Material(
                        color: palette.accent,
                        borderRadius: BorderRadius.circular(999),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: _submitFilters,
                          child: Padding(
                            padding: PaddingH12V6,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: 6,
                              children: [
                                const Icon(
                                  Icons.search_rounded,
                                  size: 16,
                                  color: Colors.white,
                                ),

                                ScalableText(
                                  '开始筛选',
                                  style: TextStyle(
                                    fontSize: AppFontSize.s12,
                                    fontWeight: FontWeight.w700,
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

  Widget _buildRowLabel(String label, AppSurfacePalette palette) {
    return SizedBox(
      width: 36,
      child: ScalableText(
        label,
        maxLines: 1,
        style: TextStyle(
          fontSize: AppFontSize.s12,
          fontWeight: FontWeight.w600,
          color: palette.textSecondary,
        ),
      ),
    );
  }

  Widget _buildDateCell(AppSurfacePalette palette) {
    return Padding(
      padding: PaddingH12V6,
      child: Row(
        spacing: 6,
        children: [
          _buildRowLabel('日期', palette),

          Expanded(
            child: Row(
              spacing: 6,
              children: [
                Expanded(
                  child: _buildCompactDatePill(
                    key: const ValueKey('monthStartSelect'),
                    palette: palette,
                    yearController: yearEditingControllerStart,
                    month: startMonth,
                    onMonthSelected: (month) => setState(() => startMonth = month),
                  ),
                ),

                Text(
                  '~',
                  style: TextStyle(fontSize: AppFontSize.s12, color: palette.textTertiary),
                ),

                Expanded(
                  child: _buildCompactDatePill(
                    key: const ValueKey('monthEndSelect'),
                    palette: palette,
                    yearController: yearEditingControllerEnd,
                    month: endMonth,
                    onMonthSelected: (month) => setState(() => endMonth = month),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactDatePill({
    required Key key,
    required AppSurfacePalette palette,
    required TextEditingController yearController,
    required int month,
    required ValueChanged<int> onMonthSelected,
  }) {
    return Container(
      key: key,
      height: 36,
      padding: PaddingH6,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(
            child: TextField(
              controller: yearController,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              maxLines: 1,
              style: TextStyle(
                fontSize: AppFontSize.s12,
                fontWeight: FontWeight.w600,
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

          PopupMenuButton<int>(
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
                    fontWeight: m == month ? FontWeight.w700 : FontWeight.w400,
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
                      fontWeight: FontWeight.w600,
                      color: palette.accent,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),

                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: palette.accent,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRankCell(AppSurfacePalette palette) {
    return Padding(
      padding: PaddingH12V6,
      child: Row(
        spacing: 6,
        children: [
          _buildRowLabel('排名', palette),

          Expanded(
            child: Row(
              spacing: 6,
              children: [
                Expanded(
                  child: _buildCompactNumberBox(
                    palette: palette,
                    controller: rankEditingControllerStart,
                    hintText: '起始',
                  ),
                ),

                Text(
                  '~',
                  style: TextStyle(fontSize: AppFontSize.s12, color: palette.textTertiary),
                ),

                Expanded(
                  child: _buildCompactNumberBox(
                    palette: palette,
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

  Widget _buildCompactNumberBox({
    required AppSurfacePalette palette,
    required TextEditingController controller,
    required String hintText,
  }) {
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
          fontWeight: FontWeight.w600,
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

  Widget _buildRatingCell(AppSurfacePalette palette) {
    final String readout =
      '${(ratingRange.start * 10).toStringAsFixed(1)}~${(ratingRange.end * 10).toStringAsFixed(1)}';

    return Padding(
      padding: PaddingH12V6,
      child: Row(
        spacing: 6,
        children: [
          _buildRowLabel('评分', palette),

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
                onChanged: (rankValues) {
                  setState(() {
                    ratingRange = rankValues;
                  });
                },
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
                fontWeight: FontWeight.w700,
                color: palette.machaFg,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTagCell(AppSurfacePalette palette) {
    return Padding(
      padding: PaddingH12V6,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            spacing: 6,
            children: [
              _buildRowLabel('标签', palette),

              Expanded(
                child: Container(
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
                        child: NotificationListener<ScrollNotification>(
                          onNotification: (_) => true,
                          child: TextField(
                            controller: tagsEditingController,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _addTag(),
                            style: TextStyle(
                              fontSize: AppFontSize.s12,
                              color: palette.textPrimary,
                              fontFamilyFallback: convertSystemFontFamily(),
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              contentPadding: PaddingV6,
                              hintText: '添加标签（回车或点 +）',
                              hintStyle: TextStyle(
                                fontSize: AppFontSize.s12,
                                color: palette.textTertiary,
                                fontFamilyFallback: convertSystemFontFamily(),
                              ),
                            ),
                          ),
                        ),
                      ),

                      Material(
                        color: palette.accentSoft,
                        borderRadius: BorderRadius.circular(6),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: _addTag,
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: Icon(
                              Icons.add_rounded,
                              size: 16,
                              color: palette.accent,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topLeft,
            child: tagsList.isEmpty
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(left: 42, top: 6),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: List.generate(tagsList.length, (index) {
                      final String tag = tagsList[index];
                      return Material(
                        color: palette.accentSoft,
                        borderRadius: BorderRadius.circular(999),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: () => setState(() => tagsList.removeAt(index)),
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
                                    fontWeight: FontWeight.w600,
                                    color: palette.accent,
                                  ),
                                ),

                                Icon(
                                  Icons.close_rounded,
                                  size: 16,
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
    );
  }
}
