import 'dart:math';

import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/delegates/star_sort_strategy.dart';
import 'package:bangu_lite/internal/bangumi_define/content_status_const.dart';
import 'package:bangu_lite/internal/hive.dart';
import 'package:bangu_lite/internal/mdi_extendsion_icons.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/models/informations/local/star_details.dart';
import 'package:bangu_lite/models/informations/subjects/bangumi_details.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/dialogs/general_transition_dialog.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_index_cards.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sliver_tools/sliver_tools.dart';

class const StarDisplayEntry({
  required final StarBangumiDetails original,
  required final StarBangumiDetails display,
  required final BangumiDetails subjectDetails,
});

class const StarSectionData({
  required final String headerText,
  required final List<StarDisplayEntry> items,
});

class const BangumiStarPage({super.key}) extends StatefulWidget {
  @override
  State<BangumiStarPage> createState() => _BangumiStarPageState();
}

class _BangumiStarPageState extends State<BangumiStarPage> {
  final ValueNotifier<SortType> sortTypeNotifier =
    ValueNotifier<SortType>(SortType.joinTime);
  final ValueNotifier<bool> reversedSortNotifier = ValueNotifier<bool>(false);

  @override
  void dispose() {
    sortTypeNotifier.dispose();
    reversedSortNotifier.dispose();
    super.dispose();
  }

  static SortStrategy resolveSortStrategy(SortType sortType) => switch (sortType) {
    SortType.airDate => const AirDateSortStrategy(),
    SortType.joinTime => const JoinTimeSortStrategy(),
    SortType.updateTime => const UpdateTimeSortStrategy(),
    SortType.rank => const RankSortStrategy(),
    SortType.score => const ScoreSortStrategy(),
    _ => const AirDateSortStrategy(),
  };

  @override
  Widget build(BuildContext context) {
    final indexModel = context.read<IndexModel>();
    final palette = AppSurfacePalette.of(context);
    final double horizontalPadding = indexHorizontalPadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      backgroundColor: palette.canvas,
      appBar: AppBar(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        toolbarHeight: 54,
        titleSpacing: horizontalPadding,
        leading: const SizedBox.shrink(),
        leadingWidth: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: palette.border),
        ),
        title: ScalableText(
          '番剧收藏',
          style: TextStyle(
            fontSize: AppFontSize.s16,
            color: palette.textPrimary,
          ),
        ),
        actions: [
          StarAppBarActions(
            horizontalPadding: horizontalPadding,
            sortTypeNotifier: sortTypeNotifier,
            reversedSortNotifier: reversedSortNotifier,
            onClearAll: () {
              showTransitionAlertDialog(
                context,
                title: '重置确认',
                content: '要清空所有的订阅信息吗?',
                cancelAction: () {},
                confirmAction: () async {
                  await MyHive.starBangumisDataBase.clear();
                  indexModel.starsUpdateRating.clear();
                  indexModel.updateStar();
                },
              );
            },
          ),
        ],
      ),
      body: Selector<IndexModel, int>(
        selector: (_, model) => model.starUpdateFlag,
        builder: (_, _, _) {
          return EasyRefresh(
            child: ValueListenableBuilder<bool>(
              valueListenable: reversedSortNotifier,
              builder: (_, reversedStatus, _) {
                return ValueListenableBuilder<SortType>(
                  valueListenable: sortTypeNotifier,
                  builder: (_, sortType, _) {
                    final SortStrategy currentStrategy = resolveSortStrategy(sortType);
                    final List<StarSectionData> sections = buildStarSections(
                      rawItems: MyHive.starBangumisDataBase.values,
                      starsUpdateRating: indexModel.starsUpdateRating,
                      sortStrategy: currentStrategy,
                      isReversed: reversedStatus,
                    );

                    return CustomScrollView(
                      physics: const ClampingScrollPhysics(),
                      slivers: [
                        if (sections.isEmpty)
                          SliverPadding(
                            padding: EdgeInsets.fromLTRB(
                              horizontalPadding,
                              12,
                              horizontalPadding,
                              0,
                            ),
                            sliver: const SliverToBoxAdapter(
                              child: StarEmptyCard(),
                            ),
                          )
                        else
                          for (final section in sections)
                            MultiSliver(
                              pushPinnedChildren: true,
                              children: [
                                StarSectionHeader(
                                  title: section.headerText,
                                  horizontalPadding: horizontalPadding,
                                ),
                                StarSectionSliver(
                                  items: section.items,
                                  horizontalPadding: horizontalPadding,
                                  sortType: currentStrategy.currentSort,
                                  hasUpdateRating: indexModel.starsUpdateRating.isNotEmpty,
                                  onRemoveStar: (bangumiID) async {
                                    await MyHive.starBangumisDataBase.delete(bangumiID);
                                    indexModel.starsUpdateRating.remove(bangumiID);
                                    indexModel.updateStar();
                                  },
                                ),
                              ],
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
      ),
    );
  }
}

/// 收藏页顶部工具栏：排序方式菜单 + 正/倒序按钮 + 清空按钮。
class const StarAppBarActions({
  super.key,
  required final double horizontalPadding,
  required final ValueNotifier<SortType> sortTypeNotifier,
  required final ValueNotifier<bool> reversedSortNotifier,
  required final VoidCallback onClearAll,
}) extends StatelessWidget {
  static const List<({SortType type, IconData icon})> starSortOptions = [
    (type: SortType.joinTime, icon: MdiExtendsionIcons.calendarImport),
    (type: SortType.updateTime, icon: Icons.history),
    (type: SortType.airDate, icon: Icons.calendar_month),
    (type: SortType.score, icon: Icons.numbers),
    (type: SortType.rank, icon: Icons.leaderboard_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final List<String> fontFallback = convertSystemFontFamily();

    return Padding(
      padding: EdgeInsets.only(right: horizontalPadding),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          ValueListenableBuilder<SortType>(
            valueListenable: sortTypeNotifier,
            builder: (_, currentSortType, _) {
              final currentOption = starSortOptions.firstWhere(
                (option) => option.type == currentSortType,
                orElse: () => starSortOptions.first,
              );

              return Semantics(
                button: true,
                label: '排序方式',
                child: PopupMenuButton<SortType>(
                  tooltip: '',
                  initialValue: currentSortType,
                  position: PopupMenuPosition.under,
                  color: palette.surface,
                  surfaceTintColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: palette.border),
                  ),
                  itemBuilder: (_) => starSortOptions.map((option) {
                    final bool active = option.type == currentSortType;
                    return PopupMenuItem<SortType>(
                      value: option.type,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        spacing: 12,
                        children: [
                          Icon(
                            option.icon,
                            size: 18,
                            color: active ? palette.accent : palette.textSecondary,
                          ),

                          Text(
                            option.type.label,
                            style: TextStyle(
                              fontSize: AppFontSize.s14,
                              fontWeight: active ? FontWeight.bold : null,
                              color: active ? palette.accent : palette.textPrimary,
                              fontFamilyFallback: fontFallback,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                  onSelected: (selectedValue) => sortTypeNotifier.value = selectedValue,
                  child: Container(
                    height: 36,
                    padding: PaddingH12,
                    decoration: BoxDecoration(
                      color: palette.accentSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          currentOption.icon,
                          size: 18,
                          color: palette.accent,
                        ),

                        Icon(
                          Icons.arrow_drop_down_rounded,
                          size: 18,
                          color: palette.accent,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),

          ValueListenableBuilder<bool>(
            valueListenable: reversedSortNotifier,
            builder: (_, reversedStatus, _) {
              return Semantics(
                button: true,
                label: reversedStatus ? '倒序' : '正序',
                child: Material(
                  color: palette.subtle,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () =>
                      reversedSortNotifier.value = !reversedSortNotifier.value,
                    child: SizedBox(
                      width: 36,
                      height: 36,
                      child:
                        reversedStatus ?
                        Icon(Icons.sort_rounded, size: 18, color: palette.accent) :
                        Transform.rotate(
                          angle: 180 * pi / 180,
                          child: Icon(
                            Icons.sort_rounded,
                            size: 18,
                            color: palette.textSecondary,
                          ),
                        ),
                    ),
                  ),
                ),
              );
            },
          ),

          Semantics(
            button: true,
            label: '清空订阅',
            child: Material(
              color: palette.subtle,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onClearAll,
                child: SizedBox(
                  width: 36,
                  height: 36,
                  child: Icon(
                    Icons.delete_forever_outlined,
                    size: 18,
                    color: palette.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 收藏页空态卡片。
class const StarEmptyCard({
  super.key,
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
              Icons.star_border_rounded,
              size: 24,
              color: palette.accent,
            ),
          ),

          Column(
            spacing: 6,
            children: [
              ScalableText(
                '暂无本地收藏番剧',
                style: TextStyle(
                  fontSize: AppFontSize.s15,
                  color: palette.textPrimary,
                ),
              ),

              ScalableText(
                '在番剧详情页点击收藏后，会按时间或评分自动归类在此',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppFontSize.s12,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 收藏分区吸顶标题。
class const StarSectionHeader({
  super.key,
  required final String title,
  required final double horizontalPadding,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return SliverPinnedHeader(
      child: PinnedFrostedHeader(
        padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
        child: SizedBox(
          height: 48,
          child: Align(
            alignment: Alignment.centerLeft,
            child: ScalableText(
              title,
              style: TextStyle(
                fontSize: AppFontSize.s16,
                color: palette.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 收藏分区条目列表。
class const StarSectionSliver({
  super.key,
  required final List<StarDisplayEntry> items,
  required final double horizontalPadding,
  required final SortType sortType,
  required final bool hasUpdateRating,
  required final ValueChanged<int?> onRemoveStar,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 6),
      sliver: SliverList.separated(
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, index) {
          final StarDisplayEntry entry = items[index];
          final String resultText =
            hasUpdateRating ?
            formatStarUpdateText(
              original: entry.original,
              display: entry.display,
              sortType: sortType,
            ) :
            '';

          return BangumiSubjectListCard(
            item: entry.subjectDetails,
            trailing: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              spacing: 6,
              children: [
                if (resultText.isNotEmpty)
                  ScalableText(
                    resultText,
                    style: TextStyle(
                      fontSize:
                        resultText.length > 6 ?
                        AppFontSize.s12 :
                        AppFontSize.s14,
                      color: palette.textSecondary,
                    ),
                    maxLines: 2,
                  ),

                IconButton(
                  icon: Icon(Icons.star_rounded, color: palette.accent),
                  onPressed: () => onRemoveStar(entry.display.bangumiID),
                ),
              ],
            ),
            onTap: () => Navigator.pushNamed(
              context,
              Routes.subjectDetail,
              arguments: {'subjectID': entry.display.bangumiID},
            ),
          );
        },
      ),
    );
  }
}

/// 在不修改 Hive 缓存对象的前提下生成排序并分组后的收藏分区数据。
List<StarSectionData> buildStarSections({
  required Iterable<StarBangumiDetails> rawItems,
  required Map<int, Map<String, num>> starsUpdateRating,
  required SortStrategy sortStrategy,
  required bool isReversed,
}) {
  final List<StarDisplayEntry> entries = rawItems.map((original) {
    final Map<String, num>? updated =
      original.bangumiID == null ? null : starsUpdateRating[original.bangumiID];

    final StarBangumiDetails display =
      updated == null ?
      original :
      (StarBangumiDetails()
        ..bangumiID = original.bangumiID
        ..name = original.name
        ..coverUrl = original.coverUrl
        ..eps = original.eps
        ..airWeekday = original.airWeekday
        ..joinDate = original.joinDate
        ..airDate = original.airDate
        ..finishedDate = original.finishedDate
        ..rank = updated['rank']?.toInt() ?? original.rank
        ..score = updated['score']?.toDouble() ?? original.score);

    return StarDisplayEntry(
      original: original,
      display: display,
      subjectDetails: loadStarDetailsData(display),
    );
  }).toList();

  if (entries.isEmpty) return const [];

  entries.sort(
    (prev, next) =>
      sortStrategy.getSort(prev.display).compareTo(sortStrategy.getSort(next.display)),
  );

  final Map<String, int> groupIndices = {};
  for (int i = 0; i < entries.length; i++) {
    final String headerText = sortStrategy.generateHeaderText(
      sortStrategy.getSort(entries[i].display),
    );
    groupIndices[headerText] ??= i;
  }

  final List<int> groupCounts = calculateGroupCounts(groupIndices, entries.length);
  final List<MapEntry<String, int>> groupEntries = groupIndices.entries.toList();

  return List.generate(groupEntries.length, (index) {
    final int targetIndex = isReversed ? (groupEntries.length - 1) - index : index;
    final String headerText = groupEntries[targetIndex].key;
    final int startIndex = groupEntries[targetIndex].value;
    final int itemCount = groupCounts[targetIndex];
    final List<StarDisplayEntry> slice = entries.sublist(startIndex, startIndex + itemCount);

    return StarSectionData(
      headerText: headerText,
      items: isReversed ? slice.reversed.toList() : slice,
    );
  });
}

String formatStarUpdateText({
  required StarBangumiDetails original,
  required StarBangumiDetails display,
  required SortType sortType,
}) {
  switch (sortType) {
    case SortType.rank:
      final int starRank = original.rank ?? 0;
      final int latestRank = display.rank ?? 0;
      return starRank == latestRank ?
        '$latestRank' :
        '收藏时: $starRank\n现在时: $latestRank';

    case SortType.score:
      final double starScore = original.score ?? 0.0;
      final double latestScore = display.score ?? 0.0;
      return starScore == latestScore ?
        '$latestScore' :
        '收藏时: $starScore\n现在时: $latestScore';

    case SortType.joinTime:
      return display.joinDate ?? '';

    case SortType.airDate:
      return display.airDate ?? '';

    default:
      return '';
  }
}
