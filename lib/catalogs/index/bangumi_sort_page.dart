import 'dart:math';

import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/internal/bangumi_define/content_status_const.dart';
import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/search_handler.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/internal/utils/template.dart';
import 'package:bangu_lite/models/informations/subjects/bangumi_details.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/search_filter.dart';
import 'package:bangu_lite/widgets/components/sort_index_panels.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_index_cards.dart';
import 'package:bangu_lite/widgets/fragments/refresh_indicator.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:dio/dio.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:sliver_tools/sliver_tools.dart';

export 'package:bangu_lite/widgets/components/sort_index_panels.dart';

class const BangumiSortPage({
  super.key,
  final Future<Response<dynamic>> Function({
    required SortFilterQuery query,
    required SortType sortType,
    required int searchOffset,
    CancelToken? cancelToken,
  })? searchFetcher,
}) extends StatefulWidget {
  @override
  State<BangumiSortPage> createState() => BangumiSortPageState();
}

class BangumiSortPageState extends State<BangumiSortPage>
  with AutomaticKeepAliveClientMixin {

  final ScrollController sortScrollController = ScrollController();

  final ValueNotifier<ViewType> viewTypeNotifier =
    ValueNotifier<ViewType>(ViewType.listView);
  final ValueNotifier<SortType> browserSortTypeNotifier =
    ValueNotifier<SortType>(SortType.rank);

  final ValueNotifier<bool> showBackToTopNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<bool> filterShowNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<int> resultsRevisionNotifier = ValueNotifier<int>(0);

  final List<BangumiDetails> messageList = [];
  SortFilterQuery? currentFilterQuery;
  bool hasSearched = false;
  bool isLoading = false;
  int nextSearchOffset = 0;
  int activeRequestEpoch = 0;
  CancelToken? activeCancelToken;

  @override
  void initState() {
    super.initState();
    sortScrollController.addListener(handleSortScroll);
  }

  void handleSortScroll() {
    if (!sortScrollController.hasClients) return;
    final bool shouldShow = sortScrollController.offset >= 95;
    if (showBackToTopNotifier.value != shouldShow) {
      showBackToTopNotifier.value = shouldShow;
    }
  }

  @override
  void dispose() {
    activeCancelToken?.cancel('BangumiSortPage disposed');
    sortScrollController.removeListener(handleSortScroll);
    sortScrollController.dispose();
    viewTypeNotifier.dispose();
    browserSortTypeNotifier.dispose();
    showBackToTopNotifier.dispose();
    filterShowNotifier.dispose();
    resultsRevisionNotifier.dispose();

    super.dispose();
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
      onLoad: () async {
        final SortFilterQuery? query = currentFilterQuery;
        if (messageList.isEmpty || query == null) return;
        await loadMoreData(query);
      },
      childBuilder: (_, physic) {
        return Scaffold(
          backgroundColor: palette.canvas,
          body: Stack(
            children: [
              CustomScrollView(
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

                          SortSummaryPillsBar(
                            filterShowNotifier: filterShowNotifier,
                            resultsRevisionNotifier: resultsRevisionNotifier,
                            getCurrentFilterQuery: () => currentFilterQuery,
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
                      child: SearchFilter(
                        onSubmit: (query) {
                          filterShowNotifier.value = false;
                          fadeToaster(
                            color: getCurrentThemeColor(context),
                            context: context,
                            message: '开始搜索',
                          );
                          loadNewData(query);
                        },
                      ),
                    ),
                  ),

                  ValueListenableBuilder<ViewType>(
                    valueListenable: viewTypeNotifier,
                    builder: (_, viewType, _) {
                      return ValueListenableBuilder<int>(
                        valueListenable: resultsRevisionNotifier,
                        builder: (_, _, _) {
                          if (!hasSearched) {
                            return SliverPadding(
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
                            );
                          }

                          if (messageList.isEmpty && !isLoading) {
                            return SliverPadding(
                              padding: EdgeInsets.fromLTRB(
                                horizontalPadding,
                                6,
                                horizontalPadding,
                                0,
                              ),
                              sliver: SliverToBoxAdapter(
                                child: Padding(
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
                                ),
                              ),
                            );
                          }

                          if (viewType == ViewType.listView) {
                            return SliverPadding(
                              padding: EdgeInsets.fromLTRB(
                                horizontalPadding,
                                6,
                                horizontalPadding,
                                0,
                              ),
                              sliver: SliverList.separated(
                                itemCount: messageList.length,
                                separatorBuilder: (_, _) => const SizedBox(height: 12),
                                itemBuilder: (_, index) {
                                  return BangumiSubjectListCard(
                                    item: messageList[index],
                                    useTransitionContainer: true,
                                  );
                                },
                              ),
                            );
                          }

                          return SliverPadding(
                            padding: EdgeInsets.fromLTRB(
                              horizontalPadding,
                              6,
                              horizontalPadding,
                              0,
                            ),
                            sliver: SliverGrid.builder(
                              itemCount: messageList.length,
                              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount:
                                  contentWidth >= 900 ?
                                  4 :
                                  (contentWidth >= 600 ? 3 : 2),
                                mainAxisSpacing: 12,
                                crossAxisSpacing: 12,
                                childAspectRatio: 0.62,
                              ),
                              itemBuilder: (context, index) {
                                final BangumiDetails item = messageList[index];
                                return BangumiSubjectGridCard(
                                  item: item,
                                  showAirDateFallback: false,
                                  onTap: () {
                                    if (item.name != null) {
                                      Navigator.pushNamed(
                                        context,
                                        Routes.subjectDetail,
                                        arguments: {'subjectID': item.id},
                                      );
                                    }
                                  },
                                );
                              },
                            ),
                          );
                        },
                      );
                    },
                  ),

                  SliverToBoxAdapter(
                    child: ValueListenableBuilder<int>(
                      valueListenable: resultsRevisionNotifier,
                      builder: (_, _, _) {
                        if (!hasSearched || messageList.isEmpty) {
                          return const SizedBox.shrink();
                        }
                        return const SortWaveFooter();
                      },
                    ),
                  ),

                  SliverToBoxAdapter(
                    child: SizedBox(height: indexBottomSafePadding(context)),
                  ),
                ],
              ),

              SortBackToTopButton(
                showBackToTopNotifier: showBackToTopNotifier,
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
              ),
            ],
          ),
        );
      },
    );
  }

  void selectSortType(SortType targetType) {
    browserSortTypeNotifier.value = targetType;
    final SortFilterQuery? query = currentFilterQuery;
    if (query == null) return;
    loadNewData(query);
  }

  Future<Response<dynamic>> performSearchRequest({
    required SortFilterQuery query,
    required SortType sortType,
    required int searchOffset,
    required CancelToken cancelToken,
  }) {
    if (widget.searchFetcher != null) {
      return widget.searchFetcher!(
        query: query,
        sortType: sortType,
        searchOffset: searchOffset,
        cancelToken: cancelToken,
      );
    }

    return sortSearchHandler(
      airDateRange: query.airDateRange,
      rankRange: query.rankRange,
      ratingRange: query.ratingRange,
      tagsList: query.tags,
      sortType: sortType.name,
      searchOffset: searchOffset,
      cancelToken: cancelToken,
    );
  }

  Future<void> loadData({
    required SortFilterQuery query,
    required SortType sortType,
    required int searchOffset,
    required bool isLoadMore,
  }) async {
    final int requestEpoch = ++activeRequestEpoch;
    activeCancelToken?.cancel('superseded by newer sort request');
    final CancelToken cancelToken = CancelToken();
    activeCancelToken = cancelToken;
    isLoading = true;

    try {
      final Response<dynamic> searchResponse = await performSearchRequest(
        query: query,
        sortType: sortType,
        searchOffset: searchOffset,
        cancelToken: cancelToken,
      );

      if (!mounted || requestEpoch != activeRequestEpoch) return;

      if (searchResponse.data is! Map<String, dynamic>) {
        final errorInfo = buildResponseErrorInfo(
          source: '筛选',
          requestUrl: searchResponse.requestOptions.uri.toString(),
          statusCode: searchResponse.statusCode,
          responseData: searchResponse.data,
        );
        showRequestSnackBar(
          requestStatus: false,
          message: errorInfo.summary,
          detailText: errorInfo.detail,
        );
        return;
      }

      final List<BangumiDetails> fetched = loadSearchData(
        searchResponse.data as Map<String, dynamic>,
      );

      hasSearched = true;
      if (fetched.isNotEmpty) {
        messageList.addAll(fetched);
        nextSearchOffset = searchOffset + fetched.length;
      }

      if (isLoadMore && fetched.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !sortScrollController.hasClients) return;
          sortScrollController.animateTo(
            sortScrollController.position.pixels + (166 * 3),
            duration: const Duration(milliseconds: 150),
            curve: Curves.linear,
          );
        });
      }
    } on DioException catch (e) {
      if (CancelToken.isCancel(e) || !mounted || requestEpoch != activeRequestEpoch) return;
      showRequestSnackBar(
        requestStatus: false,
        message: '筛选请求失败: ${extractDioException(e)}',
      );
    } catch (e) {
      if (!mounted || requestEpoch != activeRequestEpoch) return;
      debugPrint('[BangumiSortPage] loadData error: $e');
      showRequestSnackBar(
        requestStatus: false,
        message: '筛选数据解析异常',
      );
    } finally {
      if (mounted && requestEpoch == activeRequestEpoch) {
        isLoading = false;
        resultsRevisionNotifier.value += 1;
      }
    }
  }

  Future<void> loadNewData(SortFilterQuery query) {
    currentFilterQuery = query;
    hasSearched = true;
    nextSearchOffset = 0;
    messageList.clear();
    resultsRevisionNotifier.value += 1;

    return loadData(
      query: query,
      sortType: browserSortTypeNotifier.value,
      searchOffset: 0,
      isLoadMore: false,
    );
  }

  Future<void> loadMoreData(SortFilterQuery query) {
    if (isLoading) return Future<void>.value();

    return loadData(
      query: query,
      sortType: browserSortTypeNotifier.value,
      searchOffset: nextSearchOffset,
      isLoadMore: true,
    );
  }

  @override
  bool get wantKeepAlive => true;
}
