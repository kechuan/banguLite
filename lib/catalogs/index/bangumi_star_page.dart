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
import 'package:bangu_lite/widgets/fragments/bangumi_tile.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sliver_tools/sliver_tools.dart';

List<SortType> valueList = const [
  SortType.joinTime,
  SortType.updateTime,
  SortType.airDate,
  SortType.score,
  SortType.rank,
];

List<Icon> iconList = const [
  Icon(MdiExtendsionIcons.calendarImport),
  Icon(Icons.history),
  Icon(Icons.calendar_month),
  Icon(Icons.numbers),
  Icon(Icons.leaderboard_outlined),
];

class BangumiStarPage extends StatefulWidget {
  const BangumiStarPage({super.key});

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
            fontWeight: FontWeight.w700,
            color: palette.textPrimary,
          ),
        ),
        actions: [
          Padding(
            padding: EdgeInsets.only(right: horizontalPadding),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                ValueListenableBuilder<SortType>(
                  valueListenable: sortTypeNotifier,
                  builder: (_, currentSortType, _) {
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
                        itemBuilder: (_) {
                          return List.generate(
                            valueList.length,
                            (index) {
                              final bool active = valueList[index] == currentSortType;
                              return PopupMenuItem<SortType>(
                                value: valueList[index],
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  spacing: 12,
                                  children: [
                                    IconTheme(
                                      data: IconThemeData(
                                        size: 18,
                                        color: active ? palette.accent : palette.textSecondary,
                                      ),
                                      child: iconList[index],
                                    ),

                                    Text(
                                      valueList[index].label,
                                      style: TextStyle(
                                        fontSize: AppFontSize.s14,
                                        fontWeight: active ? FontWeight.w700 : FontWeight.w400,
                                        color: active ? palette.accent : palette.textPrimary,
                                        fontFamilyFallback: convertSystemFontFamily(),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          );
                        },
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
                              IconTheme(
                                data: IconThemeData(size: 18, color: palette.accent),
                                child: iconList[valueList.indexOf(currentSortType)],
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
                            child: reversedStatus
                              ? Icon(Icons.sort_rounded, size: 18, color: palette.accent)
                              : Transform.rotate(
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
                      onTap: () {
                        showTransitionAlertDialog(
                          context,
                          title: '重置确认',
                          content: '要清空所有的订阅信息吗?',
                          cancelAction: () {},
                          confirmAction: () {
                            MyHive.starBangumisDataBase.clear();
                            indexModel.starsUpdateRating.clear();
                            indexModel.updateStar();
                          },
                        );
                      },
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
          ),
        ],
      ),
      body: Selector<IndexModel, int>(
        selector: (_, indexModel) => indexModel.starUpdateFlag,
        builder: (_, _, _) {
          return EasyRefresh(
            child: ValueListenableBuilder<bool>(
              valueListenable: reversedSortNotifier,
              builder: (_, reversedStatus, _) {
                return ValueListenableBuilder<SortType>(
                  valueListenable: sortTypeNotifier,
                  builder: (sortContext, sortType, _) {
                    SortStrategy currentStrategy = AirDateSortStrategy();

                    switch (sortType) {
                      case SortType.airDate:
                        currentStrategy = AirDateSortStrategy();
                      case SortType.joinTime:
                        currentStrategy = JoinTimeSortStrategy();
                      case SortType.updateTime:
                        currentStrategy = UpdateTimeSortStrategy();
                      case SortType.rank:
                        currentStrategy = RankSortStrategy();
                      case SortType.score:
                        currentStrategy = ScoreSortStrategy();
                      default:
                        break;
                    }

                    final List<Widget> slivers = seasonTypeSort(
                      context: sortContext,
                      sortStrategy: currentStrategy,
                      isReversed: reversedStatus,
                    );

                    return CustomScrollView(
                      physics: const ClampingScrollPhysics(),
                      slivers: [
                        if (slivers.isEmpty)
                          SliverPadding(
                            padding: EdgeInsets.fromLTRB(
                              horizontalPadding,
                              12,
                              horizontalPadding,
                              0,
                            ),
                            sliver: SliverToBoxAdapter(
                              child: AppSurfaceCard(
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
                                            fontSize: AppFontSize.s14,
                                            fontWeight: FontWeight.w700,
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
                              ),
                            ),
                          )
                        else
                          ...slivers,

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

// 重构后的主函数
List<Widget> seasonTypeSort({
  required BuildContext context,
  required SortStrategy sortStrategy,
  bool? isReversed,
}) {
  final indexModel = context.read<IndexModel>();
  List<StarBangumiDetails> dataSource = MyHive.starBangumisDataBase.values.toList();

  // 重排新获得的分数
  dataSource = List.generate(dataSource.length, (index) {
    int matchID = unExistID;

    indexModel.starsUpdateRating.keys.any((currentID) {
      if (dataSource[index].bangumiID == currentID) {
        matchID = currentID;
        return true;
      }
      return false;
    });

    if (matchID == -1) return dataSource[index];

    return dataSource[index]
      ..rank = indexModel.starsUpdateRating[matchID]!['rank']!.toInt()
      ..score = indexModel.starsUpdateRating[matchID]!['score']!.toDouble();
  });

  // 使用策略进行排序 本质是各种抽象的值划为比大小
  dataSource.sort(
    (prev, next) => sortStrategy.getSort(prev).compareTo(sortStrategy.getSort(next)),
  );

  // 根据排序内容 生成的分组信息(headerText) 其记录着排序过后的 每个分组的起始下标
  final Map<String, int> groupIndices = {};

  for (int starIndex = 0; starIndex < dataSource.length; starIndex++) {
    final String headerText = sortStrategy.generateHeaderText(
      sortStrategy.getSort(dataSource[starIndex]),
    );

    groupIndices[headerText] ??= starIndex;
  }

  // 计算各分组数量
  final List<int> groupCounts = calculateGroupCounts(groupIndices, dataSource.length);

  // 构建Sliver列表
  return List.generate(groupIndices.length, (index) {
    String headerText = '';
    int startIndex = 0;
    int itemCount = 0;

    if (isReversed == true) {
      headerText = groupIndices.keys.elementAt((groupIndices.length - 1) - index);
      startIndex = groupIndices.values.elementAt((groupIndices.length - 1) - index);
      itemCount = groupCounts[(groupIndices.length - 1) - index];
    } else {
      headerText = groupIndices.keys.elementAt(index);
      startIndex = groupIndices.values.elementAt(index);
      itemCount = groupCounts[index];
    }

    return MultiSliver(
      pushPinnedChildren: true,
      children: [
        buildSectionHeader(context, headerText),
        buildSectionList(
          context,
          data: dataSource,
          startIndex: startIndex,
          itemCount: itemCount,
          indexModel: indexModel,
          sortType: sortStrategy.currentSort,
          isReversed: isReversed,
        ),
      ],
    );
  });
}

// 分组数量计算逻辑
List<int> calculateGroupCounts(Map<String, int> groups, int total) {
  final indices = groups.values.toList()..add(total);
  return List.generate(groups.length, (i) => indices[i + 1] - indices[i]);
}

// 构建分区吸顶标题
Widget buildSectionHeader(BuildContext context, String text) {
  final palette = AppSurfacePalette.of(context);
  final double horizontalPadding = indexHorizontalPadding(MediaQuery.sizeOf(context).width);

  return SliverPinnedHeader(
    child: PinnedFrostedHeader(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: SizedBox(
        height: 48,
        child: Align(
          alignment: Alignment.centerLeft,
          child: ScalableText(
            text,
            style: TextStyle(
              fontSize: AppFontSize.s16,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
        ),
      ),
    ),
  );
}

// 构建分区列表
Widget buildSectionList(
  BuildContext context, {
  required List<StarBangumiDetails> data,
  required int startIndex,
  required int itemCount,
  required IndexModel indexModel,
  required SortType sortType,
  bool? isReversed,
}) {
  final palette = AppSurfacePalette.of(context);
  final double horizontalPadding = indexHorizontalPadding(MediaQuery.sizeOf(context).width);

  return SliverPadding(
    padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 6),
    sliver: SliverList.separated(
      itemCount: itemCount,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, index) {
        final StarBangumiDetails starBangumiDetail = isReversed == true
          ? data[startIndex + (itemCount - 1) - index]
          : data[startIndex + index];

        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: palette.cardShadow,
          ),
          child: Material(
            color: palette.cardSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: palette.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: MultiProvider(
              providers: [
                Provider<BangumiDetails?>.value(
                  value: loadStarDetailsData(starBangumiDetail),
                ),
                Provider<BangumiListTileConfig?>.value(
                  value: BangumiListTileConfig(
                    trailing: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      spacing: 6,
                      children: [
                        Builder(
                          builder: (_) {
                            final String resultText = getUpdateText(
                              starsUpdateRating: indexModel.starsUpdateRating,
                              item: starBangumiDetail,
                              sortType: sortType,
                            );

                            if (resultText.isEmpty) {
                              return const SizedBox.shrink();
                            }

                            return ScalableText(
                              resultText,
                              style: TextStyle(
                                fontSize: resultText.length > 6
                                  ? AppFontSize.s12
                                  : AppFontSize.s14,
                                color: palette.textSecondary,
                              ),
                              maxLines: 2,
                            );
                          },
                        ),

                        IconButton(
                          icon: Icon(Icons.star_rounded, color: palette.accent),
                          onPressed: () {
                            MyHive.starBangumisDataBase.delete(starBangumiDetail.bangumiID);
                            indexModel.updateStar();
                          },
                        ),
                      ],
                    ),
                    onTap: () => Navigator.pushNamed(
                      context,
                      Routes.subjectDetail,
                      arguments: {'subjectID': starBangumiDetail.bangumiID},
                    ),
                  ),
                ),
              ],
              child: const BangumiListTile(),
            ),
          ),
        );
      },
    ),
  );
}

String getUpdateText({
  required Map<int, Map<String, num>> starsUpdateRating,
  required StarBangumiDetails item,
  required SortType sortType,
}) {
  String resultContent = '';
  if (starsUpdateRating.isEmpty) return resultContent;

  final currentStarBangumiDetails = MyHive.starBangumisDataBase.values.firstWhere(
    (currentStarBangumiDetails) => currentStarBangumiDetails.bangumiID == item.bangumiID,
  );

  switch (sortType) {
    case SortType.rank:
      final int starRank = currentStarBangumiDetails.rank!;

      if (starRank == item.rank) {
        resultContent = '${item.rank}';
      } else {
        resultContent = '收藏时: $starRank\n现在时: ${item.rank}';
      }

    case SortType.score:
      final double starScore = currentStarBangumiDetails.score!;

      if (starScore == item.score) {
        resultContent = '${item.score}';
      } else {
        resultContent = '收藏时: $starScore\n现在时: ${item.score}';
      }

    case SortType.joinTime:
      resultContent = '${item.joinDate}';

    case SortType.airDate:
      resultContent = '${item.airDate}';

    default:
      break;
  }

  return resultContent;
}
