import 'dart:io';

import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/bangumi_define/content_status_const.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/models/informations/subjects/group_details.dart';
import 'package:bangu_lite/models/informations/surf/surf_timeline_details.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

class TimelineFlowModel extends ChangeNotifier {
  TimelineFlowModel();

  final Set<SurfTimelineDetails> timelinesData = {};
  final Set<SurfTimelineDetails> trendTimelinesData = {};
  final Map<int, SubjectType> trendSubjectTypes = {};
  final Map<String, GroupInfo> groupInfoCache = {};

  Future<bool>? requestTimelineFuture;
  Future<bool>? requestTrendTopicTimelineFuture;

  ///相当于监视器 用于替代 Completer锁(防止忘记需要手动置null 才能刷新)
  Future<bool> requestSelectedTimeLineType(
    BangumiSurfTimelineType timelineType, {
      List<Map<String, dynamic>>? queryParameters,
      Function(String message)? fallbackAction,
    }) {
    if (requestTimelineFuture != null) return requestTimelineFuture!;

    late final Future<bool> requestFuture;

    requestFuture = loadSelectedTimeLineType(
      timelineType,
      queryParameters: queryParameters,
      fallbackAction: fallbackAction,
    ).whenComplete(() {
        if (identical(requestTimelineFuture, requestFuture)) {
          requestTimelineFuture = null;
        }
      });

    requestTimelineFuture = requestFuture;
    return requestFuture;
  }

  Future<bool> loadSelectedTimeLineType(
    BangumiSurfTimelineType timelineType, {
      List<Map<String, dynamic>>? queryParameters,
      Function(String message)? fallbackAction,
    }) async {
    if (queryParameters == null) {
      if (timelineType == BangumiSurfTimelineType.all) {
        timelinesData.clear();
      } else {
        timelinesData.removeWhere(
          (currentTimeline) =>
          currentTimeline.bangumiSurfTimelineType == timelineType,
        );
      }
    }

    late Future<List<Response<dynamic>>> Function() timelineFuture;

    switch (timelineType) {
      case BangumiSurfTimelineType.all:
        timelineFuture = () => Future.wait([
          HttpApiClient.client.get(
            BangumiAPIUrls.latestSubjectTopics(),
            queryParameters:
            queryParameters?.elementAtOrNull(0) ?? BangumiQuerys.topicsQuery,
          ),
          HttpApiClient.client.get(
            BangumiAPIUrls.latestGroupTopics(),
            options: BangumiAPIUrls.bangumiAccessOption(),
            queryParameters:
            queryParameters?.elementAtOrNull(1) ?? BangumiQuerys.groupsTopicsQuery(),
          ),
          HttpApiClient.client.get(
            BangumiAPIUrls.timeline(),
            options: BangumiAPIUrls.bangumiAccessOption(),
            queryParameters:
            queryParameters?.elementAtOrNull(2) ?? BangumiQuerys.timelineQuery(),
          ),
        ]);

      case BangumiSurfTimelineType.subject:
        timelineFuture = () async {
          final response = await HttpApiClient.client.get(
            BangumiAPIUrls.latestSubjectTopics(),
            queryParameters:
            queryParameters?.elementAtOrNull(0) ?? BangumiQuerys.topicsQuery,
          );
          return [response];
        };

      case BangumiSurfTimelineType.group:
        timelineFuture = () async {
          final response = await HttpApiClient.client.get(
            BangumiAPIUrls.latestGroupTopics(),
            queryParameters:
            queryParameters?.elementAtOrNull(0) ?? BangumiQuerys.groupsTopicsQuery(),
            options: BangumiAPIUrls.bangumiAccessOption(),
          );
          return [response];
        };

      case BangumiSurfTimelineType.timeline:
        timelineFuture = () async {
          final response = await HttpApiClient.client.get(
            BangumiAPIUrls.timeline(),
            options: BangumiAPIUrls.bangumiAccessOption(),
            queryParameters:
            queryParameters?.elementAtOrNull(0) ?? BangumiQuerys.timelineQuery(),
          );
          return [response];
        };
    }

    Response<dynamic>? currentResponse;

    try {
      final responseList = await timelineFuture();
      bool hasEmptyResponse = false;

      for (int responseIndex = 0; responseIndex < responseList.length; responseIndex++) {
        final response = responseList[responseIndex];
        currentResponse = response;

        if (response.statusCode != HttpStatus.ok) {
          return false;
        }

        if (response.data == null || (response.data is Iterable && response.data.isEmpty) || (response.data is Map && response.data.isEmpty)) {
          fallbackAction?.call(
            'request ${response.requestOptions.path} failed '
            '${response.statusCode} ${extractResponseMessage(response.data)}',
          );
          hasEmptyResponse = true;
          continue;
        }

        final extractResponseData =
          response.requestOptions.path.contains(BangumiAPIUrls.timeline())
            ? response.data
            : response.data['data'];

        final BangumiSurfTimelineType resolvedType = timelineType == BangumiSurfTimelineType.all
          ? BangumiSurfTimelineType.values[responseIndex + 1]
          : timelineType;

        if (resolvedType == BangumiSurfTimelineType.group && extractResponseData is List) {
          cacheGroupInfosFromTopicList(extractResponseData);
        }

        timelinesData.addAll(
          loadSurfTimelineDetails(
            extractResponseData,
            bangumiSurfTimelineType: resolvedType,
          ),
        );
      }

      if (hasEmptyResponse) {
        return false;
      }

      notifyListeners();
      return true;
    } 

    on DioException catch (e) {
      fallbackAction?.call(
        'request timeline content failed ${e.type}',
      );
      return false;
    }

    catch (e) {
      debugPrint('[TimelineFlowModel] unexpected error: $e');
      showResponseErrorSnackBar(
        source: 'TimelineFlowModel',
        requestUrl: currentResponse?.requestOptions.path,
        statusCode: currentResponse?.statusCode,
        responseData: currentResponse?.data,
        error: e,
      );
      return false;
    }

  }

  Future<bool> requestTrendTopicTimeline({
    Map<String, dynamic>? queryParameters,
    Function(String message)? fallbackAction,
  }) {
    if (requestTrendTopicTimelineFuture != null) {
      return requestTrendTopicTimelineFuture!;
    }

    late final Future<bool> requestFuture;

    requestFuture = loadTrendTopicTimeline(
      queryParameters: queryParameters,
      fallbackAction: fallbackAction,
    ).whenComplete(() {
        if (identical(requestTrendTopicTimelineFuture, requestFuture)) {
          requestTrendTopicTimelineFuture = null;
        }
      });

    requestTrendTopicTimelineFuture = requestFuture;
    return requestFuture;
  }

  Future<bool> loadTrendTopicTimeline({
    Map<String, dynamic>? queryParameters,
    Function(String message)? fallbackAction,
  }) async {
    Response<dynamic>? response;

    try {
      response = await HttpApiClient.client.get(
        BangumiAPIUrls.trendTopics(),
        queryParameters: queryParameters ?? BangumiQuerys.trendTopicQuery,
      );

      if (response.statusCode != HttpStatus.ok) {
        return false;
      }

      if (queryParameters == null) {
        trendTimelinesData.clear();
        trendSubjectTypes.clear();
      }

      final dynamic rawList = response.data['data'];
      if (rawList is List) {
        for (final rawItem in rawList) {
          if (rawItem is! Map) continue;
          final dynamic subject = rawItem['subject'];
          if (subject is! Map) continue;
          final dynamic rawId = subject['id'] ?? rawItem['parentID'];
          final dynamic rawType = subject['type'];
          final int? subjectId = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
          final int? typeCode = rawType is int ? rawType : int.tryParse(rawType?.toString() ?? '');
          if (subjectId == null || typeCode == null) continue;
          for (final type in SubjectType.values) {
            if (type.subjectType == typeCode) {
              trendSubjectTypes[subjectId] = type;
              break;
            }
          }
        }
      }

      trendTimelinesData.addAll(
        loadSurfTimelineDetails(
          rawList,
          bangumiSurfTimelineType: BangumiSurfTimelineType.subject,
        ),
      );

      return true;
    }

    on DioException catch (e) {
      debugPrint(
        '[TrendTopics] ${e.response?.statusCode} '
        'error:${extractResponseMessage(e.response?.data)}',
      );
      fallbackAction?.call(
        '${e.type} ${extractResponseMessage(e.response?.data)}',
      );
      return false;
    }

    catch (e) {
      debugPrint('[TrendTopics] unexpected error: $e');
      showResponseErrorSnackBar(
        source: 'TrendTopics',
        requestUrl: BangumiAPIUrls.trendTopics(),
        statusCode: response?.statusCode,
        responseData: response?.data,
        error: e,
      );
      return false;
    }
  }

  void cacheGroupInfosFromTopicList(List<dynamic> rawTopicList) {
    for (final rawItem in rawTopicList) {
      if (rawItem is! Map) continue;
      final dynamic rawGroup = rawItem['group'];
      if (rawGroup is! Map) continue;

      final String? groupName = rawGroup['name']?.toString();
      if (groupName == null || groupName.isEmpty) continue;

      final dynamic rawIcon = rawGroup['icon'];
      final String? avatarUrl = rawIcon is Map
        ? (rawIcon['large'] ?? rawIcon['medium'] ?? rawIcon['small'])?.toString()
        : null;

      final dynamic rawId = rawGroup['id'];
      final int? groupId = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
      final dynamic rawMembers = rawGroup['members'];
      final int? members = rawMembers is int ? rawMembers : int.tryParse(rawMembers?.toString() ?? '');

      groupInfoCache[groupName] = GroupInfo(id: groupId)
        ..groupName = groupName
        ..groupTitle = rawGroup['title']?.toString()
        ..groupAvatar = (avatarUrl != null && avatarUrl.trim().isNotEmpty) ? avatarUrl : null
        ..membersCount = members
        ..accessible = rawGroup['accessible'] is bool ? rawGroup['accessible'] as bool : null;
    }
  }

  String extractResponseMessage(dynamic data) {
    if (data is Map && data['message'] != null) {
      return data['message'].toString();
    }
    return data?.toString() ?? '';
  }
}
