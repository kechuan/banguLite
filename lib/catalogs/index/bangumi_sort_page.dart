import 'dart:math';
import 'dart:ui';

import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/catalogs/subject/bangumi_detail_page.dart';
import 'package:bangu_lite/internal/bangumi_define/content_status_const.dart';
import 'package:bangu_lite/internal/search_handler.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/models/informations/subjects/bangumi_details.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/search_filter.dart';
import 'package:bangu_lite/widgets/components/transition_container.dart';
import 'package:bangu_lite/widgets/fragments/animated/animated_wave_footer.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_tile.dart';
import 'package:bangu_lite/widgets/fragments/cached_image_loader.dart';
import 'package:bangu_lite/widgets/fragments/refresh_indicator.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sliver_tools/sliver_tools.dart';

class const BangumiSortPage({super.key}) extends StatefulWidget {
  @override
  State<BangumiSortPage> createState() => BangumiSortPageState();
}

class BangumiSortPageState extends State<BangumiSortPage>
  with AutomaticKeepAliveClientMixin {

  final GlobalKey<SliverAnimatedListState> messageListStreamKey =
    GlobalKey<SliverAnimatedListState>();
  final GlobalKey<SliverAnimatedGridState> messageGridStreamKey =
    GlobalKey<SliverAnimatedGridState>();

  final ScrollController sortScrollController = ScrollController();

  final ValueNotifier<ViewType> viewTypeNotifier =
    ValueNotifier<ViewType>(ViewType.listView);
  final ValueNotifier<SortType> browserSortTypeNotifier =
    ValueNotifier<SortType>(SortType.rank);

  final ValueNotifier<String> appBarTitleNotifier = ValueNotifier<String>('');
  final ValueNotifier<bool> filterShowNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<int> loadCountNotifier = ValueNotifier<int>(0);

  final List<BangumiDetails> messageList = [];
  final Map<String, dynamic> currentSearchConfig = {};

  @override
  void dispose() {
    sortScrollController.dispose();
    viewTypeNotifier.dispose();
    browserSortTypeNotifier.dispose();
    appBarTitleNotifier.dispose();
    filterShowNotifier.dispose();
    loadCountNotifier.dispose();

    super.dispose();
  }

  List<String> collectActiveSummaryPills() {
    if (currentSearchConfig.isEmpty) return const [];
    final List<String> pills = [];

    final List<String>? airDates = currentSearchConfig['air_date'] as List<String>?;
    if (airDates != null && airDates.length == 2) {
      final start = airDates[0].replaceAll('>=', '').replaceAll('-01', '');
      final end = airDates[1].replaceAll('<=', '').replaceAll('-01', '');
      pills.add('$start ~ $end');
    }

    final List<String>? ranks = currentSearchConfig['rank'] as List<String>?;
    if (ranks != null && ranks.length == 2) {
      final start = ranks[0].replaceAll('>=', '');
      final end = ranks[1].replaceAll('<', '');
      if (start != '2' || end != '99999') {
        pills.add('排名 #$start~${end == '99999' ? '∞' : end}');
      }
    }

    final List<String>? ratings = currentSearchConfig['rating'] as List<String>?;
    if (ratings != null && ratings.length == 2) {
      final start = ratings[0].replaceAll('>=', '');
      final end = ratings[1].replaceAll('<', '');
      if (start != '0.0' || end != '10.0') {
        pills.add('评分 $start~$end');
      }
    }

    final List<String>? tags = currentSearchConfig['tag'] as List<String>?;
    if (tags != null) {
      for (final tag in tags) {
        pills.add('#$tag');
      }
    }

    return pills;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    final palette = AppSurfacePalette.of(context);
    final double viewportWidth = MediaQuery.sizeOf(context).width;
    final double horizontalPadding = indexHorizontalPadding(viewportWidth);
    final double contentWidth = max(280.0, viewportWidth - horizontalPadding * 2);

    return EasyRefresh.builder(
      scrollController: sortScrollController,
      footer: const TextFooter(),
      onLoad: () {
        if (messageList.isEmpty) return;
        loadMoreData(currentSearchConfig);
      },
      childBuilder: (_, physic) {
        return Scaffold(
          backgroundColor: palette.canvas,
          body: Stack(
            children: [
              NotificationListener<ScrollUpdateNotification>(
                onNotification: (notification) {
                  final double scrollOffset = notification.metrics.pixels;
                  final String nextTitle = scrollOffset >= 95 ? '筛选动画' : '';
                  if (appBarTitleNotifier.value != nextTitle) {
                    appBarTitleNotifier.value = nextTitle;
                  }
                  return true;
                },
                child: CustomScrollView(
                  controller: sortScrollController,
                  physics: physic,
                  slivers: [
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
                            SortControlRow(
                              browserSortTypeNotifier: browserSortTypeNotifier,
                              filterShowNotifier: filterShowNotifier,
                              viewTypeNotifier: viewTypeNotifier,
                              sortScrollController: sortScrollController,
                              onSelectSortType: selectSortType,
                            ),

                            ValueListenableBuilder<bool>(
                              valueListenable: filterShowNotifier,
                              builder: (_, isFilterOpen, _) {
                                return ValueListenableBuilder<int>(
                                  valueListenable: loadCountNotifier,
                                  builder: (_, _, _) {
                                    if (isFilterOpen) return const SizedBox.shrink();
                                    final summaryPills = collectActiveSummaryPills();
                                    if (summaryPills.isEmpty) {
                                      return const SizedBox.shrink();
                                    }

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
                            ),
                          ],
                        ),
                      ),
                    ),

                    SliverToBoxAdapter(
                      child: ValueListenableBuilder<bool>(
                        valueListenable: filterShowNotifier,
                        builder: (_, filterShow, child) {
                          return AnimatedSize(
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOutCubic,
                            alignment: Alignment.topCenter,
                            child: Visibility(
                              visible: filterShow,
                              maintainState: true,
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: horizontalPadding,
                                  vertical: 6,
                                ),
                                child: child!,
                              ),
                            ),
                          );
                        },
                        child: Searchfilter(
                          onSubmit: (configData) {
                            filterShowNotifier.value = false;
                            loadNewData(configData);
                          },
                        ),
                      ),
                    ),

                    ValueListenableBuilder<ViewType>(
                      valueListenable: viewTypeNotifier,
                      builder: (_, viewType, _) {
                        return ValueListenableBuilder<int>(
                          valueListenable: loadCountNotifier,
                          builder: (_, loadCount, _) {
                            return SliverStack(
                              children: [
                                SliverOffstage(
                                  offstage: loadCount != 0,
                                  sliver: SliverPadding(
                                    padding: EdgeInsets.fromLTRB(
                                      horizontalPadding,
                                      6,
                                      horizontalPadding,
                                      0,
                                    ),
                                    sliver: SliverToBoxAdapter(
                                      child: SortEmptyGuideCard(
                                        filterShowNotifier: filterShowNotifier,
                                      ),
                                    ),
                                  ),
                                ),

                                SliverOffstage(
                                  offstage: viewType != ViewType.listView || loadCount == 0,
                                  sliver: SliverPadding(
                                    padding: EdgeInsets.fromLTRB(
                                      horizontalPadding,
                                      6,
                                      horizontalPadding,
                                      0,
                                    ),
                                    sliver: SliverAnimatedList(
                                      key: messageListStreamKey,
                                      initialItemCount:
                                        messageList.isEmpty ? 1 : messageList.length,
                                      itemBuilder: (_, index, animation) {
                                        if (viewType != ViewType.listView) {
                                          return const SizedBox.shrink();
                                        }

                                        if (messageList.isEmpty) {
                                          return Padding(
                                            padding: PaddingV24,
                                            child: Center(
                                              child: ScalableText(
                                                '没有搜索到内容..',
                                                style: TextStyle(
                                                  fontSize: AppFontSize.s14,
                                                  color: palette.textTertiary,
                                                ),
                                              ),
                                            ),
                                          );
                                        }

                                        if (index > messageList.length - 1) {
                                          debugPrint('prevent strangeOverFlow rebuild');
                                          return const SizedBox.shrink();
                                        }

                                        return FadeTransition(
                                          opacity: animation,
                                          child: Padding(
                                            padding: const EdgeInsets.only(bottom: 12),
                                            child: DecoratedBox(
                                              decoration: BoxDecoration(
                                                borderRadius: BorderRadius.circular(16),
                                                boxShadow: palette.cardShadow,
                                              ),
                                              child: TransitionContainer(
                                                shape: RoundedRectangleBorder(
                                                  borderRadius: BorderRadius.circular(16),
                                                ),
                                                builder: (_, openAction) {
                                                  return Material(
                                                    color: palette.cardSurface,
                                                    shape: RoundedRectangleBorder(
                                                      borderRadius: BorderRadius.circular(16),
                                                      side: BorderSide(color: palette.border),
                                                    ),
                                                    clipBehavior: Clip.antiAlias,
                                                    child: MultiProvider(
                                                      providers: [
                                                        Provider<BangumiDetails?>.value(
                                                          value: messageList[index],
                                                        ),
                                                        Provider<BangumiListTileConfig?>.value(
                                                          value: BangumiListTileConfig(
                                                            onTap: openAction,
                                                          ),
                                                        ),
                                                      ],
                                                      child: const BangumiListTile(),
                                                    ),
                                                  );
                                                },
                                                next: BangumiDetailPage(
                                                  subjectID: messageList[index].id ?? 0,
                                                ),
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),

                                SliverOffstage(
                                  offstage: viewType != ViewType.gridView || loadCount == 0,
                                  sliver: SliverPadding(
                                    padding: EdgeInsets.fromLTRB(
                                      horizontalPadding,
                                      6,
                                      horizontalPadding,
                                      0,
                                    ),
                                    sliver: SliverAnimatedGrid(
                                      key: messageGridStreamKey,
                                      initialItemCount: messageList.length,
                                      gridDelegate:
                                        SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount:
                                            contentWidth >= 900 ?
                                            4 :
                                            (contentWidth >= 600 ? 3 : 2),
                                          mainAxisSpacing: 12,
                                          crossAxisSpacing: 12,
                                          childAspectRatio: 0.62,
                                        ),
                                      itemBuilder: (context, currentBangumiIndex, animation) {
                                        if (viewType != ViewType.gridView) {
                                          return const SizedBox.shrink();
                                        }

                                        if (currentBangumiIndex > messageList.length - 1) {
                                          debugPrint(
                                            'prevent strangeOverFlow rebuild: $currentBangumiIndex/${messageList.length}',
                                          );
                                          return const SizedBox.shrink();
                                        }

                                        final item = messageList[currentBangumiIndex];

                                        return NotificationListener<ScrollUpdateNotification>(
                                          onNotification: (_) => true,
                                          child: FadeTransition(
                                            opacity: animation,
                                            child: SortGridCard(
                                              item: item,
                                              onTap: () {
                                                if (item.name != null) {
                                                  Navigator.pushNamed(
                                                    context,
                                                    Routes.subjectDetail,
                                                    arguments: {'subjectID': item.id},
                                                  );
                                                }
                                              },
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        );
                      },
                    ),

                    SliverToBoxAdapter(
                      child: ValueListenableBuilder<int>(
                        valueListenable: loadCountNotifier,
                        builder: (_, loadCount, _) {
                          if (loadCount == 0) return const SizedBox.shrink();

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
                        },
                      ),
                    ),

                    SliverToBoxAdapter(
                      child: SizedBox(height: indexBottomSafePadding(context)),
                    ),
                  ],
                ),
              ),

              Positioned(
                right: 12,
                bottom: 16 + MediaQuery.paddingOf(context).bottom,
                child: ValueListenableBuilder<String>(
                  valueListenable: appBarTitleNotifier,
                  builder: (_, titleText, child) {
                    final bool visible = titleText.isNotEmpty;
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
                              onTap: () {
                                if (!sortScrollController.hasClients) return;
                                messageList.length > 30 ?
                                  sortScrollController.jumpTo(0) :
                                  sortScrollController.animateTo(
                                    0,
                                    duration: const Duration(milliseconds: 300),
                                    curve: Curves.easeOutCubic,
                                  );
                              },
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
              ),
            ],
          ),
        );
      },
    );
  }

  void selectSortType(SortType targetType) {
    browserSortTypeNotifier.value = targetType;
    if (currentSearchConfig.isEmpty) return;
    loadNewData(currentSearchConfig);
  }

  void loadData({
    String? keyword,
    SortType? sortType,
    int? searchOffset,
    List<String>? tagsList,
    List<String>? airDateRange,
    List<String>? rankRange,
    List<String>? ratingRange,
  }) {
    final int recordLength = messageList.length;

    sortSearchHandler(
      keyword: keyword,
      airDateRange: airDateRange,
      rankRange: rankRange,
      ratingRange: ratingRange,
      tagsList: tagsList,
      sortType: sortType?.name,
      searchOffset: searchOffset,
    ).then((searchResponse) {
      if (!mounted) return;

      if (searchResponse.data != null) {
        final List<BangumiDetails> fetched = loadSearchData(searchResponse.data);
        messageList.addAll(fetched);

        final int insertCount = messageList.length - recordLength;
        if (insertCount > 0) {
          messageListStreamKey.currentState?.insertAllItems(
            recordLength == 0 ? 0 : recordLength - 1,
            insertCount,
            duration: const Duration(milliseconds: 500),
          );

          messageGridStreamKey.currentState?.insertAllItems(
            recordLength == 0 ? 0 : recordLength - 1,
            insertCount,
            duration: const Duration(milliseconds: 500),
          );
        }

        loadCountNotifier.value += 1;

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !sortScrollController.hasClients) return;
          if (searchResponse.data.isEmpty) return;

          sortScrollController.animateTo(
            sortScrollController.position.pixels + (166 * 3),
            duration: const Duration(milliseconds: 150),
            curve: Curves.linear,
          );
        });
      }
    });
  }

  void loadNewData(Map configData) {
    loadCountNotifier.value = 0;
    messageList.clear();

    messageListStreamKey.currentState?.removeAllItems(
      (_, animation) {
        return FadeTransition(
          opacity: animation.drive(Tween<double>(begin: 1, end: 0)),
          child: const SizedBox.shrink(),
        );
      },
      duration: const Duration(milliseconds: 300),
    );

    messageGridStreamKey.currentState?.removeAllItems(
      (_, animation) {
        return FadeTransition(
          opacity: animation.drive(Tween<double>(begin: 1, end: 0)),
          child: const SizedBox.shrink(),
        );
      },
      duration: const Duration(milliseconds: 300),
    );

    currentSearchConfig.addAll({
      'tag': configData['tag'],
      'rank': configData['rank'],
      'rating': configData['rating'],
      'air_date': configData['air_date'],
    });

    loadData(
      sortType: browserSortTypeNotifier.value,
      searchOffset: loadCountNotifier.value * 10,
      airDateRange: configData['air_date'],
      rankRange: configData['rank'],
      ratingRange: configData['rating'],
      tagsList: configData['tag'],
    );
  }

  void loadMoreData(Map configData) {
    loadCountNotifier.value += 1;

    loadData(
      sortType: browserSortTypeNotifier.value,
      searchOffset: loadCountNotifier.value * 10,
      airDateRange: configData['air_date'],
      rankRange: configData['rank'],
      ratingRange: configData['rating'],
      tagsList: configData['tag'],
    );
  }

  @override
  bool get wantKeepAlive => true;
}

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
                              padding: PaddingH12V6,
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
                        padding: PaddingH12,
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

                  ValueListenableBuilder<ViewType>(
                    valueListenable: viewTypeNotifier,
                    builder: (_, viewType, _) {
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
                            SortViewModeChip(
                              icon: Icons.format_list_bulleted_rounded,
                              tooltip: '列表视图',
                              active: viewType == ViewType.listView,
                              onTap: () => viewTypeNotifier.value = ViewType.listView,
                            ),

                            SortViewModeChip(
                              icon: Icons.grid_view_rounded,
                              tooltip: '网格视图',
                              active: viewType == ViewType.gridView,
                              onTap: () => viewTypeNotifier.value = ViewType.gridView,
                            ),
                          ],
                        ),
                      );
                    },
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

/// 筛选页视图切换微按钮（列表 / 网格）。
class const SortViewModeChip({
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

/// 筛选结果网格卡片。
class const SortGridCard({
  super.key,
  required final BangumiDetails item,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final double score = (item.ratingList['score'] as num?)?.toDouble() ?? 0.0;
    final int rank = (item.ratingList['rank'] as num?)?.toInt() ?? 0;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        boxShadow: palette.cardShadow,
      ),
      child: Material(
        color: palette.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: palette.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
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
                    fontSize: AppFontSize.s13,
                    color: palette.textPrimary,
                  ),
                ),

                Row(
                  spacing: 6,
                  children: [
                    Expanded(
                      child: Text(
                        rank > 0 ? '#$rank' : '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppFontSize.s12,
                          color: palette.accent,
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
      ),
    );
  }
}
