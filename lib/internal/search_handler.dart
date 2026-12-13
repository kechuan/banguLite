import 'dart:async';

import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/template.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/models/informations/subjects/bangumi_details.dart';

//@Deprecated
Future<List<BangumiDetails>> searchHandler(String query) async {

  Response<dynamic> responseData = await HttpApiClient.client.get(    
    '${BangumiAPIUrls.search}/${Uri.encodeComponent(query)}',
    queryParameters: BangumiQuerys.searchQuery..["max_results"] = 10
  );

  List<BangumiDetails> searchResult = [];

  if(responseData.data != null){


    Map<String,dynamic> searchData = responseData.data;

    List<dynamic> bangumiList = searchData["list"];

    for(Map currentBangumi in bangumiList){
      BangumiDetails bangumiDetail = BangumiDetails();

      bangumiDetail.name = currentBangumi["name_cn"].isEmpty ? currentBangumi["name"] : currentBangumi["name_cn"];
      bangumiDetail.id = currentBangumi["id"];
      bangumiDetail.coverUrl = currentBangumi["images"]["medium"];

      searchResult.add(bangumiDetail);
    }

  }

  return searchResult;

}

Future<Response<dynamic>> sortSearchHandler({
  String? keyword,
  List<String>? airDateRange,
  List<String>? rankRange,
  List<String>? ratingRange,
  int? searchOffset,
  int? searchLimit,
  List<String>? tagsList,
  List<int>? subjectType,
  String? sortType,
  CancelToken? cancelToken,
  Duration? sendTimeout,
  Duration? receiveTimeout,
}) async {
  final Map<String, dynamic> queryParameters = Map<String, dynamic>.from(BangumiQuerys.sortQuery)
    ..['offset'] = searchOffset ?? BangumiQuerys.sortQuery["offset"]!
    ..['limit'] = searchLimit ?? BangumiQuerys.sortQuery["limit"]!;

  final Map<String, dynamic> requestBody = {
    'keyword': keyword ?? BangumiDatas.sortData["keyword"],
    'sort': sortType ?? BangumiDatas.sortData["sort"],
    'filter': {
      'type': subjectType ?? BangumiDatas.sortData["filter"]["type"],
      'tag': [...?tagsList],
      'nsfw': false,
      'rank': rankRange != null ? [rankRange.first, rankRange.last] : <String>[],
      'air_date': airDateRange != null ? [airDateRange.first, airDateRange.last] : <String>[],
      'rating': ratingRange != null ? [ratingRange.first, ratingRange.last] : <String>[],
    },
  };

  final Options? options =
    (sendTimeout != null || receiveTimeout != null) ?
    Options(sendTimeout: sendTimeout, receiveTimeout: receiveTimeout) :
    null;

  return HttpApiClient.client.post<dynamic>(
    BangumiAPIUrls.bangumiSubjectSort,
    queryParameters: queryParameters,
    data: requestBody,
    options: options,
    cancelToken: cancelToken,
  );
}

typedef SeasonPageFetcher = Future<Response<dynamic>> Function({
  required int searchLimit,
  required int searchOffset,
  required CancelToken? cancelToken,
  required Duration pageTimeout,
});

/// 按时间区间分页拉取季度番剧：
/// - 首包直接按每页 20 条请求，同时拿到总数与第 1 页内容，避免额外的 limit=1 探测请求；
/// - 后续分页使用有界并发（默认 3）复用长连接，避免 10+ 并发突刺触发镜像站限流排队超时；
/// - 每页具备独立超时与 1 次瞬断重试，支持 [CancelToken] 及时中止。
Future<List<BangumiDetails>> bangumiTimeRangeSearch({
  required List<String> airDateRange,
  int? totalBangumiLength,
  CancelToken? cancelToken,
  int pageSize = 20,
  int maxConcurrent = 3,
  Duration pageTimeout = const Duration(seconds: 15),
  SeasonPageFetcher? pageFetcher,
}) async {
  final SeasonPageFetcher fetchPage = pageFetcher ??
    ({
      required int searchLimit,
      required int searchOffset,
      required CancelToken? cancelToken,
      required Duration pageTimeout,
    }) => sortSearchHandler(
      airDateRange: airDateRange,
      searchLimit: searchLimit,
      searchOffset: searchOffset,
      cancelToken: cancelToken,
      sendTimeout: pageTimeout,
      receiveTimeout: pageTimeout,
    );

  Future<Response<dynamic>> fetchWithRetry(int offset) async {
    Object? lastError;
    StackTrace? lastStackTrace;

    for (int attempt = 0; attempt < 2; attempt++) {
      if (cancelToken?.isCancelled == true) {
        throw DioException.requestCancelled(
          requestOptions: RequestOptions(path: BangumiAPIUrls.bangumiSubjectSort),
          reason: cancelToken?.cancelError?.error ?? 'cancelled',
        );
      }

      if (attempt > 0) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }

      try {
        return await fetchPage(
          searchLimit: pageSize,
          searchOffset: offset,
          cancelToken: cancelToken,
          pageTimeout: pageTimeout,
        ).timeout(pageTimeout);
      } catch (e, stackTrace) {
        if (e is DioException && CancelToken.isCancel(e)) rethrow;
        lastError = e;
        lastStackTrace = stackTrace;
      }
    }

    Error.throwWithStackTrace(lastError!, lastStackTrace!);
  }

  // 第 1 页（offset=0）作为探测与首批数据共用请求
  final Response<dynamic> firstResponse = await fetchWithRetry(0);
  if (firstResponse.data is! Map<String, dynamic>) {
    throw FormatException(
      summarizeUnexpectedResponse(firstResponse.data),
    );
  }

  final Map<String, dynamic> firstData = firstResponse.data as Map<String, dynamic>;
  final int resolvedTotal =
    totalBangumiLength ??
    (firstData['total'] is num ? (firstData['total'] as num).toInt() : 0);

  if (resolvedTotal <= 0) return const [];

  final int totalPages = convertSegment(resolvedTotal, pageSize);
  final List<List<BangumiDetails>> pageResults = List.generate(
    totalPages,
    (_) => <BangumiDetails>[],
    growable: false,
  );
  pageResults[0] = loadSearchData(firstData, animateFilter: true);

  if (totalPages <= 1) {
    return pageResults[0];
  }

  int nextPageIndex = 1;
  final int workerCount = maxConcurrent.clamp(1, totalPages - 1);

  Future<void> runWorker() async {
    while (true) {
      if (cancelToken?.isCancelled == true) return;
      final int pageIndex = nextPageIndex++;
      if (pageIndex >= totalPages) return;

      final int offset = pageIndex * pageSize;
      try {
        final Response<dynamic> response = await fetchWithRetry(offset);
        if (response.data is Map<String, dynamic>) {
          pageResults[pageIndex] = loadSearchData(
            response.data as Map<String, dynamic>,
            animateFilter: true,
          );
        }
      } catch (e) {
        if (e is DioException && CancelToken.isCancel(e)) rethrow;
        debugPrint('[bangumiTimeRangeSearch] page offset=$offset failed: $e');
      }
    }
  }

  await Future.wait(List.generate(workerCount, (_) => runWorker()));

  return [
    for (final page in pageResults) ...page,
  ];
}

