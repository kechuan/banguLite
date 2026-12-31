import 'dart:async';

import 'package:bangu_lite/catalogs/network_config_page.dart';
import 'package:bangu_lite/internal/bangumi_mirror.dart';
import 'package:bangu_lite/internal/search_handler.dart';
import 'package:bangu_lite/internal/utils/template.dart';
import 'package:bangu_lite/models/informations/subjects/bangumi_details.dart';
import 'package:bangu_lite/models/providers/bangumi_model.dart';
import 'package:bangu_lite/models/providers/calendar_model.dart';
import 'package:bangu_lite/models/providers/ep_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/bangumi_detail_eps.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_rank_box.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class TestIndexModel extends IndexModel {
  @override
  void initModel() {}

  @override
  void updateConfig() {
    notifyListeners();
  }
}

Map<String, dynamic> buildSearchSubjectJson(int id, {String date = '2026-07-05'}) => {
  'id': id,
  'type': 2,
  'name': 'Anime $id',
  'name_cn': '番剧 $id',
  'image': 'https://lain.bgm.tv/pic/cover/m/$id.jpg',
  'images': {'large': 'https://lain.bgm.tv/pic/cover/l/$id.jpg'},
  'meta_tags': ['TV'],
  'date': date,
  'eps': 12,
  'total_episodes': 12,
  'infobox': [
    {'key': '放送星期', 'value': '星期日'},
  ],
  'rating': {
    'total': 1000,
    'score': 8.2,
    'rank': id,
    'count': {
      '1': 10, '2': 10, '3': 20, '4': 30, '5': 50,
      '6': 80, '7': 150, '8': 300, '9': 250, '10': 100,
    },
  },
  'tags': List.generate(6, (i) => {'name': 'tag$i', 'count': 10}),
};

Response<dynamic> buildPageResponse(int offset, int total, int count) {
  return Response<dynamic>(
    requestOptions: RequestOptions(path: '/v0/search/subjects'),
    statusCode: 200,
    data: {
      'total': total,
      'limit': 20,
      'offset': offset,
      'data': List.generate(
        count,
        (i) => buildSearchSubjectJson(offset + i + 1),
      ),
    },
  );
}

void main() {
  group('bangumiTimeRangeSearch', () {
    test('reuses page 0 without redundant probe and bounds concurrency', tags: ['index', 'network'], () async {
      final List<int> requestedOffsets = [];
      int inFlight = 0;
      int maxInFlight = 0;

      final results = await bangumiTimeRangeSearch(
        airDateRange: const ['>=2026-07-01', '<2026-10-01'],
        pageSize: 20,
        maxConcurrent: 3,
        pageFetcher: ({
          required searchLimit,
          required searchOffset,
          required cancelToken,
          required pageTimeout,
        }) async {
          requestedOffsets.add(searchOffset);
          inFlight += 1;
          if (inFlight > maxInFlight) maxInFlight = inFlight;
          await Future<void>.delayed(const Duration(milliseconds: 20));
          inFlight -= 1;

          const total = 95;
          final remaining = (total - searchOffset).clamp(0, searchLimit);
          return buildPageResponse(searchOffset, total, remaining);
        },
      );

      expect(requestedOffsets.first, 0);
      expect(requestedOffsets.toSet(), {0, 20, 40, 60, 80});
      expect(requestedOffsets.length, 5);
      expect(maxInFlight, lessThanOrEqualTo(3));
      expect(results.length, 95);
      expect(results.first.id, 1);
      expect(results.last.id, 95);
    });

    test('returns empty list immediately when total is 0 instead of hanging', tags: ['index', 'network'], () async {
      final results = await bangumiTimeRangeSearch(
        airDateRange: const ['>=2099-07-01', '<2099-10-01'],
        pageFetcher: ({
          required searchLimit,
          required searchOffset,
          required cancelToken,
          required pageTimeout,
        }) async => buildPageResponse(0, 0, 0),
      ).timeout(const Duration(seconds: 1));

      expect(results, isEmpty);
    });

    test('retries transient page error once and keeps successful pages', tags: ['index', 'network'], () async {
      final Map<int, int> attemptCounts = {};

      final results = await bangumiTimeRangeSearch(
        airDateRange: const ['>=2026-07-01', '<2026-10-01'],
        pageSize: 20,
        maxConcurrent: 2,
        pageFetcher: ({
          required searchLimit,
          required searchOffset,
          required cancelToken,
          required pageTimeout,
        }) async {
          final count = (attemptCounts[searchOffset] ?? 0) + 1;
          attemptCounts[searchOffset] = count;

          if (searchOffset == 20 && count == 1) {
            throw DioException(
              requestOptions: RequestOptions(path: '/v0/search/subjects'),
              type: DioExceptionType.receiveTimeout,
            );
          }

          const total = 45;
          final remaining = (total - searchOffset).clamp(0, searchLimit);
          return buildPageResponse(searchOffset, total, remaining);
        },
      );

      expect(attemptCounts[20], 2);
      expect(results.length, 45);
    });

    test('CalendarModel uses multi-page timeout and passes cancelToken to switchCalendar', tags: ['index', 'network'], () async {
      final calendarModel = CalendarModel();
      expect(
        calendarModel.resolveLoadTimeout(isSeasonSwitch: true),
        CalendarModel.defaultSeasonSwitchTimeout,
      );

      CancelToken? firstToken;
      final firstCompleter = Completer<void>();

      final firstFuture = calendarModel.reloadCalendar(
        switchCalendar: (cancelToken) async {
          firstToken = cancelToken;
          await firstCompleter.future;
          return const [];
        },
      );

      final secondFuture = calendarModel.reloadCalendar(
        switchCalendar: (cancelToken) async => [
          ...loadSearchData(buildPageResponse(0, 1, 1).data as Map<String, dynamic>, animateFilter: true),
        ],
      );

      expect(firstToken?.isCancelled, isTrue);
      firstCompleter.complete();
      await Future.wait([firstFuture, secondFuture]);

      expect(calendarModel.hotBangumis.length, 1);
      expect(calendarModel.hotBangumis.first.id, 1);
      calendarModel.dispose();
    });
  });

  group('Anti-bot API HTML detection', () {
    test('detects Anubis challenge HTML and produces actionable summary', tags: ['network', 'auth'], () {
      const anubisHtml =
        '<!doctype html><html lang="en"><head><title>Making sure you&#39;re not a bot!</title>'
        '<link rel="stylesheet" href="/.within.website/x/xess/xess.min.css"></head></html>';

      expect(isAntiBotChallengeHtml(anubisHtml), isTrue);
      expect(isAntiBotChallengeHtml({'id': 1}), isFalse);

      final info = buildResponseErrorInfo(
        source: 'API',
        requestUrl: 'https://next.chii.sarl/p1/me',
        statusCode: 200,
        responseData: anubisHtml,
        error: 'type String is not a subtype of Map',
      );
      expect(info.summary, contains('人机验证页'));
      expect(info.summary, contains('切换其他可用镜像'));
      expect(info.detail, contains('https://next.chii.sarl/p1/me'));
    });
  });

  group('Dynamic mirror list without hardcoded defaults', () {
    tearDown(() {
      BangumiHostConfig.applyConfig(isMirrorMode: false);
    });

    test('parseWikiMirrors and applyConfig do not fall back to hardcoded bgm.lat', tags: ['network'], () {
      expect(BangumiMirrorOption.parseWikiMirrors(null), isEmpty);
      expect(BangumiMirrorOption.parseWikiMirrors({'mirrors': []}), isEmpty);

      BangumiHostConfig.applyConfig(isMirrorMode: true, mirrorMode: '');
      expect(BangumiHostConfig.isUsingMirror, isFalse);
      expect(BangumiHostConfig.apiBaseUrl, BangumiHostConfig.officialApiBaseUrl);
    });

    testWidgets('NetworkConfigPage starts with empty mirror list until Future completes', tags: ['network', 'settings'], (tester) async {
      final completer = Completer<List<BangumiMirrorOption>>();
      final indexModel = TestIndexModel();

      await tester.pumpWidget(
        ChangeNotifierProvider<IndexModel>.value(
          value: indexModel,
          child: MaterialApp(
            home: NetworkConfigPage(
              fetchMirrors: () => completer.future,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('bgm.lat'), findsNothing);
      expect(find.text('fxbgm.tv'), findsNothing);
      expect(find.text('正在获取 bangumi.wiki 可用镜像列表...'), findsOneWidget);

      completer.complete(const [
        BangumiMirrorOption(
          name: 'agm.lat 镜像',
          baseDomain: 'agm.lat',
          mainHost: 'agm.lat',
          apiHost: 'api.agm.lat',
          nextHost: 'next.agm.lat',
          lainHost: 'lain.agm.lat',
          recommended: true,
        ),
        BangumiMirrorOption(
          name: 'fxbgm.tv',
          baseDomain: 'fxbgm.tv',
          mainHost: 'fxbgm.tv',
          apiHost: '',
          nextHost: '',
          lainHost: '',
          isApiComplete: false,
        ),
      ]);
      await tester.pumpAndSettle();

      expect(find.text('正在获取 bangumi.wiki 可用镜像列表...'), findsNothing);
      expect(find.text('agm.lat 镜像'), findsOneWidget);
      expect(find.text('fxbgm.tv'), findsOneWidget);
      expect(find.text('bgm.lat'), findsNothing);
    });
  });

  group('loadSearchData detail pre-injection compatibility', () {
    test('loadSearchData preserves rating.count, type, alias, and air_weekday while keeping summary null', tags: ['index', 'subject'], () {
      final list = loadSearchData(
        {
          'data': [buildSearchSubjectJson(42, date: '2026-07-06')],
        },
        animateFilter: true,
      );

      expect(list.length, 1);
      final details = list.first;
      expect(details.id, 42);
      expect(details.type, 2);
      expect(details.summary, isNull);
      expect(details.informationList['air_date'], '2026-07-06');
      expect(details.informationList['eps'], 12);
      expect(details.informationList['alias'], 'Anime 42');
      expect(details.informationList['air_weekday'], '星期日');
      expect(details.ratingList['total'], 1000);
      expect((details.ratingList['count'] as Map)['8'], 300);
    });

    testWidgets('BangumiRankBox and BuildEps handle partial BangumiDetails without throwing', tags: ['subject'], (tester) async {
      final partial = BangumiDetails()
        ..id = 99
        ..name = '测试番剧'
        ..type = 2
        ..informationList = {'air_date': '2026-07-06', 'eps': 12}
        ..ratingList = {'total': 5, 'score': 6.0, 'rank': 0, 'count': <String, int>{}};

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<BangumiModel>(
              create: (_) => BangumiModel(subjectID: 99, bangumiDetails: partial),
            ),
            ChangeNotifierProvider<EpModel>(
              create: (_) => EpModel(subjectID: 99, selectedEp: 1),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  SizedBox(
                    width: 360,
                    child: LayoutBuilder(
                      builder: (_, constraints) => BangumiRankBox(
                        bangumiDetails: partial,
                        constraint: constraints,
                      ),
                    ),
                  ),
                  BuildEps(
                    subjectID: 99,
                    subjectName: partial.name,
                    informationList: partial.informationList,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(tester.takeException(), isNull);
      expect(find.text('5 vote(s)'), findsOneWidget);
    });
  });
}
