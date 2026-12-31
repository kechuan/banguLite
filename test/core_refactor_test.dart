import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/catalogs/index/bangumi_calendar_page.dart';
import 'package:bangu_lite/catalogs/index/bangumi_index_page.dart';
import 'package:bangu_lite/catalogs/index/settings_page.dart';
import 'package:bangu_lite/catalogs/network_config_page.dart';
import 'package:bangu_lite/catalogs/subject/bangumi_general_content_page.dart';
import 'package:bangu_lite/hive/config_model.dart';
import 'package:bangu_lite/hive/hive_registrar.g.dart';
import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/bangumi_define/content_status_const.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/bangumi_mirror.dart';
import 'package:bangu_lite/internal/event_bus.dart';
import 'package:bangu_lite/internal/hive.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/request_task_information.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/internal/utils/template.dart';
import 'package:bangu_lite/models/informations/local/star_details.dart';
import 'package:bangu_lite/models/informations/subjects/bangumi_details.dart';
import 'package:bangu_lite/models/informations/subjects/blog_details.dart';
import 'package:bangu_lite/models/informations/subjects/comment_details.dart';
import 'package:bangu_lite/models/informations/subjects/group_topic_details.dart';
import 'package:bangu_lite/models/informations/subjects/topic_details.dart';
import 'package:bangu_lite/models/informations/subjects/topic_info.dart';
import 'package:bangu_lite/models/informations/surf/surf_timeline_details.dart';
import 'package:bangu_lite/models/informations/surf/user_details.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/bangumi_model.dart';
import 'package:bangu_lite/models/providers/calendar_model.dart';
import 'package:bangu_lite/models/providers/comment_model.dart';
import 'package:bangu_lite/models/providers/ep_model.dart';
import 'package:bangu_lite/models/providers/history_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/models/providers/timeline_flow_model.dart';
import 'package:bangu_lite/models/providers/topic_model.dart';
import 'package:bangu_lite/models/providers/user_model.dart';
import 'package:bangu_lite/models/state/async_state.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/bangumi_general_content_panels.dart';
import 'package:bangu_lite/widgets/components/network_config_panels.dart';
import 'package:bangu_lite/widgets/components/transition_container.dart';
import 'package:bangu_lite/widgets/dialogs/network_setup_guide_dialog.dart';
import 'package:bangu_lite/widgets/dialogs/webview_verify_dialog.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:bangu_lite/widgets/fragments/star_button.dart';
import 'package:bangu_lite/widgets/fragments/unvisible_response.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:provider/provider.dart';

bool testHiveBoxesInitialized = false;

Future<void> ensureTestHiveBoxesOpen() async {
  if (testHiveBoxesInitialized) {
    await MyHive.historySurfDataBase.clear();
    await MyHive.starBangumisDataBase.clear();
    await MyHive.loginUserDataBase.clear();
    return;
  }

  if (!Hive.isAdapterRegistered(0)) {
    Hive.registerAdapters();
  }

  MyHive.historySurfDataBase = await Hive.openBox<SurfTimelineDetails>(
    HiveBoxKey.historySurfDataBase,
    bytes: Uint8List(0),
  );
  MyHive.starBangumisDataBase = await Hive.openBox<StarBangumiDetails>(
    HiveBoxKey.starBangumisDataBase,
    bytes: Uint8List(0),
  );
  MyHive.loginUserDataBase = await Hive.openBox<LoginedUserInformations>(
    HiveBoxKey.loginUserDataBase,
    bytes: Uint8List(0),
  );
  MyHive.downloadDir = null;
  testHiveBoxesInitialized = true;
}

Future<void> closeTestHiveBoxes() async {
  if (!testHiveBoxesInitialized) return;
  await MyHive.historySurfDataBase.close();
  await MyHive.starBangumisDataBase.close();
  await MyHive.loginUserDataBase.close();
}

class TestIndexModel extends IndexModel {
  @override
  void initModel() {}

  @override
  void updateConfig() {
    notifyListeners();
  }
}

class DirectHttpOverrides extends HttpOverrides {}

class StaticHtmlResponseAdapter implements HttpClientAdapter {
  StaticHtmlResponseAdapter(this.htmlBody);

  final String htmlBody;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      htmlBody,
      200,
      headers: {
        Headers.contentTypeHeader: ['text/html; charset=utf-8'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class OAuthSequenceAdapter implements HttpClientAdapter {
  OAuthSequenceAdapter({required this.onFetch});

  final ResponseBody Function(RequestOptions options) onFetch;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return onFetch(options);
  }

  @override
  void close({bool force = false}) {}
}

class HangingCancelAdapter implements HttpClientAdapter {
  final Completer<void> requestStarted = Completer<void>();
  bool wasCancelled = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    if (!requestStarted.isCompleted) {
      requestStarted.complete();
    }

    final completer = Completer<ResponseBody>();

    cancelFuture?.whenComplete(() {
      wasCancelled = true;

      if (!completer.isCompleted) {
        completer.completeError(
          DioException.requestCancelled(requestOptions: options, reason: 'cancelled'),
        );
      }
    });

    return completer.future;
  }

  @override
  void close({bool force = false}) {}
}


void main() {
  tearDownAll(() async {
    await closeTestHiveBoxes();
  });

  group('AsyncState', () {
    test('reports flags and preserves previousData across loading and error', tags: ['core'], () {
      const AsyncState<int> idle = AsyncIdle();
      expect(idle.isIdle, isTrue);
      expect(idle.dataOrNull, isNull);

      const AsyncState<int> loading = AsyncLoading(42);
      expect(loading.isLoading, isTrue);
      expect(loading.dataOrNull, 42);

      const AsyncState<int> loaded = AsyncData(99);
      expect(loaded.hasData, isTrue);
      expect(loaded.dataOrNull, 99);

      const AsyncState<int> failed = AsyncError('timeout', 42);
      expect(failed.hasError, isTrue);
      expect(failed.errorMessage, 'timeout');
      expect(failed.dataOrNull, 42);
    });
  });

  group('EventBus', () {
    test('buffers cold-start login route until first listener subscribes', tags: ['core', 'auth'], () async {
      const link = 'bangulite://oauth/bgm_login?code=abc';
      bus.emitLoginRoute(link);

      final completer = Completer<String>();
      final sub = bus.onLoginRoute((received) {
        if (!completer.isCompleted) completer.complete(received);
      });

      expect(await completer.future, link);
      await sub.cancel();
    });

    test('dispatches typed AppRouteEvent with optional data', tags: ['core'], () async {
      final completer = Completer<AppRouteEvent>();
      final sub = bus.onAppRoute((event) {
        if (!completer.isCompleted) completer.complete(event);
      });

      bus.emitAppRoute('https://bgm.tv/subject/123', data: 123);
      final event = await completer.future;
      expect(event.link, 'https://bgm.tv/subject/123');
      expect(event.data, 123);

      await sub.cancel();
    });
  });

  group('getSeasonRange', () {
    test('maps currentTime=true correctly across all 12 months', tags: ['core', 'index'], () {
      expect(getSeasonRange(1, currentTime: true), SeasonType.winter);
      expect(getSeasonRange(3, currentTime: true), SeasonType.winter);
      expect(getSeasonRange(4, currentTime: true), SeasonType.spring);
      expect(getSeasonRange(6, currentTime: true), SeasonType.spring);
      expect(getSeasonRange(7, currentTime: true), SeasonType.summer);
      expect(getSeasonRange(9, currentTime: true), SeasonType.summer);
      expect(getSeasonRange(10, currentTime: true), SeasonType.autumn);
      expect(getSeasonRange(12, currentTime: true), SeasonType.autumn);
    });

    test('maps currentTime=false/null identically to previous behavior', tags: ['core', 'index'], () {
      expect(getSeasonRange(1), SeasonType.winter);
      expect(getSeasonRange(2), SeasonType.spring);
      expect(getSeasonRange(4), SeasonType.spring);
      expect(getSeasonRange(5), SeasonType.summer);
      expect(getSeasonRange(7), SeasonType.summer);
      expect(getSeasonRange(8), SeasonType.autumn);
      expect(getSeasonRange(10), SeasonType.autumn);
      expect(getSeasonRange(11), SeasonType.winter);
      expect(getSeasonRange(12), SeasonType.winter);
    });
  });

  group('HistoryModel pagination', () {
    test('splits small groups into pages without exceeding pageCount', tags: ['index'], () {
      final pages = buildHistoryPages([10, 15, 12, 8], pageCount: 30);
      expect(pages.length, 2);

      expect(pages[0].startGroupIndex, 0);
      expect(pages[0].endGroupIndex, 1);
      expect(pages[0].startItemIndex, 0);
      expect(pages[0].endItemIndex, 24);
      expect(pages[0].groupCount, 2);

      expect(pages[1].startGroupIndex, 2);
      expect(pages[1].endGroupIndex, 3);
      expect(pages[1].startItemIndex, 25);
      expect(pages[1].endItemIndex, 44);
      expect(pages[1].groupCount, 2);
    });

    test('isolates oversized group on its own page without skipping next group', tags: ['index'], () {
      final pages = buildHistoryPages([5, 35, 10], pageCount: 30);
      expect(pages.length, 3);

      expect(pages[0].startGroupIndex, 0);
      expect(pages[0].endGroupIndex, 0);
      expect(pages[0].startItemIndex, 0);
      expect(pages[0].endItemIndex, 4);

      expect(pages[1].startGroupIndex, 1);
      expect(pages[1].endGroupIndex, 1);
      expect(pages[1].startItemIndex, 5);
      expect(pages[1].endItemIndex, 39);

      expect(pages[2].startGroupIndex, 2);
      expect(pages[2].endGroupIndex, 2);
      expect(pages[2].startItemIndex, 40);
      expect(pages[2].endItemIndex, 49);
    });

    test('handles empty group list safely', tags: ['index'], () {
      expect(buildHistoryPages(const[]), isEmpty);
    });
  });

  group('Model equality and typed views', () {
    test('SurfTimelineDetails distinguishes same detailID across different types', tags: ['core', 'surf'], () {
      final a = SurfTimelineDetails(detailID: 100)
        ..bangumiSurfTimelineType = BangumiSurfTimelineType.subject;
      final b = SurfTimelineDetails(detailID: 100)
        ..bangumiSurfTimelineType = BangumiSurfTimelineType.group;
      final c = SurfTimelineDetails(detailID: 100)
        ..bangumiSurfTimelineType = BangumiSurfTimelineType.subject;

      expect(a == b, isFalse);
      expect(a == c, isTrue);
      expect({a, b, c}.length, 2);
    });

    test('BangumiDetails exposes strongly typed rating Map and airInfo', tags: ['core', 'subject'], () {
      final details = BangumiDetails()
        ..ratingList = {
        'total': 1234,
        'score': 8.4,
        'rank': 55,
        'count': {'1': 10, '2': 20, '10': 300},
      }
        ..informationList = {
        'air_date': '2026-04-01',
        'air_weekday': '星期三',
        'eps': 12,
        'alias': 'Original Title',
      };

      expect(details.rating.total, 1234);
      expect(details.rating.score, 8.4);
      expect(details.rating.rank, 55);
      expect(details.rating.count, {'1': 10, '2': 20, '10': 300});
      expect(details.airInfo.airDate, '2026-04-01');
      expect(details.airInfo.eps, 12);
      expect(details.airInfo.alias, 'Original Title');

      final starred = loadStarDetailsData(
        StarBangumiDetails()
          ..bangumiID = 1
          ..name = 'Test'
          ..score = 7.5
          ..rank = 100,
      );
      expect(starred.ratingList['count'], isA<Map>());
      expect(starred.rating.count, {
        for (int i = 1; i <= 10; i++) '$i': 0,
      });

      expect(convertRankList({}), isEmpty);
      expect(convertRankList({'10': 5, '1': 1}).keys.first, '1');
    });

    test('CommentDetails with null commentID are not treated as equal', tags: ['core', 'subject'], () {
      final placeholder = CommentDetails();
      final loaded = CommentDetails()
        ..type = StarType.deprecated
        ..rate = 3
        ..comment = '弃坑原因';

      expect(placeholder == loaded, isFalse);
      expect(CommentDetails(commentID: 42) == CommentDetails(commentID: 42), isTrue);
      expect(CommentDetails.empty() == CommentDetails.empty(), isTrue);
    });

    test('loadGroupTopicDetails, loadTopicDetails and loadBlogDetails parse OP reactions and firstPostID', tags: ['core', 'subject', 'surf'], () {
      final sampleUser = {
        'id': 1,
        'username': 'alice',
        'nickname': 'Alice',
        'avatar': {'large': ''},
      };

      final groupTopic = loadGroupTopicDetails({
        'id': 476537,
        'title': 'Group Topic',
        'createdAt': 1700000000,
        'updatedAt': 1700000100,
        'replyCount': 1,
        'group': {'name': 'boring', 'title': 'Boring', 'icon': {'large': ''}},
        'creator': sampleUser,
        'replies': [
          {
            'id': 4124007,
            'content': 'OP body',
            'state': 0,
            'createdAt': 1700000000,
            'creator': sampleUser,
            'reactions': [
              {
                'value': 88,
                'users': [
                  {'nickname': 'Bob'},
                ],
              },
            ],
          },
        ],
      });

      expect(groupTopic.firstPostID, 4124007);
      expect(groupTopic.contentReactions, {88: {'Bob'}});

      final subjectTopic = loadTopicDetails({
        'id': 41729,
        'title': 'Subject Topic',
        'state': 0,
        'createdAt': 1700000000,
        'creator': sampleUser,
        'replies': [
          {
            'id': 415240,
            'content': 'OP body',
            'state': 0,
            'createdAt': 1700000000,
            'creator': sampleUser,
            'reactions': [
              {
                'value': 54,
                'users': [
                  {'nickname': 'Carol'},
                ],
              },
            ],
          },
        ],
      });

      expect(subjectTopic.firstPostID, 415240);
      expect(subjectTopic.contentReactions, {54: {'Carol'}});

      final blogWithoutReactions = loadBlogDetails({
        'id': 371652,
        'title': 'Blog Title',
        'content': 'Blog body',
        'createdAt': 1700000000,
        'user': sampleUser,
      });

      expect(blogWithoutReactions.contentReactions, isEmpty);
    });
  });

  group('Network request builders', () {
    test('timelineQuery includes until when provided and serializes mode name', tags: ['network', 'surf'], () {
      final query = BangumiQuerys.timelineQuery(
        limit: 15,
        until: 999,
        mode: BangumiTimelineSortType.friends,
      );
      expect(query['limit'], 15);
      expect(query['until'], 999);
      expect(query['mode'], 'friends');

      final defaultQuery = BangumiQuerys.timelineQuery();
      expect(defaultQuery.containsKey('until'), isFalse);
      expect(defaultQuery['mode'], 'all');
    });

    test('subjectCommentData converts null comment to empty string instead of "null"', tags: ['network', 'subject'], () {
      final data = BangumiDatas.subjectCommentData(content: null);
      expect(data['comment'], '');
    });

    test('toGithubMirrorUrl prefixes GitHub release API and asset URLs with gh-proxy.org', tags: ['network', 'settings'], () {
      const apkUrl = 'https://github.com/kechuan/banguLite/releases/download/0.12.5/banguLite-0.12.5-arm64-v8a.apk';

      expect(
        APPInformationRepository.toGithubMirrorUrl(apkUrl),
        'https://gh-proxy.org/$apkUrl',
      );

      expect(
        APPInformationRepository.toGithubMirrorUrl('https://gh-proxy.org/$apkUrl'),
        'https://gh-proxy.org/$apkUrl',
      );

      expect(
        APPInformationRepository.toGithubMirrorUrl(APPInformationRepository.githubLatestReleaseApi),
        'https://gh-proxy.org/https://api.github.com/repos/kechuan/banguLite/releases/latest',
      );

      expect(APPInformationRepository.toGithubMirrorUrl('   '), '');
    });

    test('checkLatency warms up connection, skips redirects, and reuses connection pool', tags: ['network'], () async {
      await HttpOverrides.runWithHttpOverrides(() async {
        int headCount = 0;
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);

        server.listen((request) async {
          if (request.method == 'HEAD') {
            headCount += 1;
          }

          request.response.statusCode = HttpStatus.found;
          request.response.headers.set(HttpHeaders.locationHeader, 'https://example.invalid/redirect');
          await request.response.close();
        });

        try {
          final targetUrl = 'http://${server.address.address}:${server.port}/ping';

          final firstLatency = await checkLatency(targetUrl: targetUrl);
          expect(firstLatency, greaterThanOrEqualTo(0));
          expect(headCount, 2);

          final secondLatency = await checkLatency(targetUrl: targetUrl);
          expect(secondLatency, greaterThanOrEqualTo(0));
          expect(headCount, 3);

          expect(await checkLatency(targetUrl: ''), -1);
        }

        finally {
          latencyTestClient?.close(force: true);
          latencyTestClient = null;
          warmedHostTimestamps.clear();
          await server.close(force: true);
        }
      }, DirectHttpOverrides());
    });

    test('external image proxy URLs preserve query and loadByteInformation falls back to Range GET', tags: ['network'], () async {
      const sampleUrl = 'https://pbs.twimg.com/media/demo?format=jpg&name=large';

      expect(
        convertProxyImageUri(sampleUrl),
        'https://i1.wp.com/pbs.twimg.com/media/demo?format=jpg&name=large',
      );

      expect(
        convertWsrvImageUri(sampleUrl),
        'https://wsrv.nl/?url=${Uri.encodeComponent(sampleUrl)}&n=-1',
      );

      expect(contentRangeByteParse('bytes 0-0/98765'), 98765);
      expect(contentRangeByteParse('bytes 0-0/*'), isNull);
      expect(contentRangeByteParse(null), isNull);

      await HttpOverrides.runWithHttpOverrides(() async {
        int headRequests = 0;
        int rangeGetRequests = 0;

        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);

        server.listen((request) async {
          if (request.method == 'HEAD') {
            headRequests += 1;
            request.response.statusCode = HttpStatus.methodNotAllowed;
            await request.response.close();
            return;
          }

          if (request.method == 'GET' && request.headers.value(HttpHeaders.rangeHeader) == 'bytes=0-0') {
            rangeGetRequests += 1;
            request.response.statusCode = HttpStatus.partialContent;
            request.response.headers.set(HttpHeaders.contentTypeHeader, 'image/png');
            request.response.headers.set(HttpHeaders.contentRangeHeader, 'bytes 0-0/98765');
            request.response.headers.set(HttpHeaders.contentLengthHeader, '1');
            request.response.add([0x89]);
            await request.response.close();
            return;
          }

          request.response.statusCode = HttpStatus.badRequest;
          await request.response.close();
        });

        try {
          HttpApiClient.client.httpClientAdapter = HttpApiClient.configHTTPProxySetting('');

          final targetUrl = 'http://${server.address.address}:${server.port}/img';
          final result = await loadByteInformation(targetUrl);

          expect(headRequests, 1);
          expect(rangeGetRequests, 1);
          expect(result.contentLink, targetUrl);
          expect(result.contentLength, 98765);
          expect(result.contentType, 'image/png');
        }

        finally {
          await server.close(force: true);
        }
      }, DirectHttpOverrides());

      HttpApiClient.client.httpClientAdapter = HttpApiClient.configHTTPProxySetting('');
    });
  });

  group('Bangumi mirror host config', () {
    tearDown(() {
      BangumiHostConfig.applyConfig(isMirrorMode: false);
    });

    test('cleanMirrorDomain extracts clean root domain from URLs and subdomains', tags: ['network'], () {
      expect(BangumiMirrorOption.cleanMirrorDomain('https://bgm.lat/subject/1'), 'bgm.lat');
      expect(BangumiMirrorOption.cleanMirrorDomain('API.BGM.LAT'), 'bgm.lat');
      expect(BangumiMirrorOption.cleanMirrorDomain('next.example.org/p1'), 'example.org');
      expect(BangumiMirrorOption.cleanMirrorDomain('lain.mirror.test'), 'mirror.test');
      expect(BangumiMirrorOption.cleanMirrorDomain('  '), '');
    });

    test('parseWikiMirrors keeps both complete and incomplete mirrors with isApiComplete flag', tags: ['network'], () {
      final parsed = BangumiMirrorOption.parseWikiMirrors({
        'mirrors': [
          {
            'name': 'bgm.lat',
            'base': 'bgm.lat',
            'recommended': true,
            'note': 'full mirror',
            'services': [
              {'id': 'main', 'hosts': ['bgm.lat']},
              {'id': 'api', 'hosts': ['api.bgm.lat']},
              {'id': 'next', 'hosts': ['next.bgm.lat']},
              {'id': 'lain', 'hosts': ['lain.bgm.lat']},
            ],
          },
          {
            'name': 'fxbgm.tv',
            'base': 'fxbgm.tv',
            'note': '个人维护的 Bangumi 前端，不是完整镜像。',
            'services': [
              {'id': 'main', 'hosts': ['fxbgm.tv']},
            ],
          },
        ],
      });

      expect(parsed.length, 2);
      expect(parsed[0].baseDomain, 'bgm.lat');
      expect(parsed[0].apiHost, 'api.bgm.lat');
      expect(parsed[0].recommended, isTrue);
      expect(parsed[0].isApiComplete, isTrue);

      expect(parsed[1].baseDomain, 'fxbgm.tv');
      expect(parsed[1].isApiComplete, isFalse);
      expect(parsed[1].apiHost, isEmpty);

      expect(BangumiMirrorOption.parseWikiMirrors(null), isEmpty);
    });

    test('applyConfig dynamically switches BangumiAPIUrls, BangumiWebUrls, images and routes', tags: ['network', 'auth'], () {
      BangumiHostConfig.applyConfig(isMirrorMode: false);
      expect(BangumiAPIUrls.baseUrl, 'https://api.bgm.tv');
      expect(BangumiAPIUrls.newUrl, 'https://next.bgm.tv/p1');
      expect(BangumiAPIUrls.baseResourceUrl, 'https://lain.bgm.tv');
      expect(BangumiWebUrls.baseUrl, 'https://bangumi.tv');
      expect(BangumiWebUrls.relativeUrl, 'https://bgm.tv');

      BangumiHostConfig.applyConfig(isMirrorMode: true, mirrorMode: 'bgm.lat');
      expect(BangumiHostConfig.isUsingMirror, isTrue);
      expect(BangumiAPIUrls.baseUrl, 'https://api.bgm.lat');
      expect(BangumiAPIUrls.calendar, 'https://api.bgm.lat/calendar');
      expect(BangumiAPIUrls.newUrl, 'https://next.bgm.lat/p1');
      expect(BangumiAPIUrls.baseResourceUrl, 'https://lain.bgm.lat');
      expect(BangumiWebUrls.baseUrl, 'https://bgm.lat');
      expect(BangumiWebUrls.relativeUrl, 'https://bgm.lat');
      expect(BangumiWebUrls.oAuth, 'https://bgm.lat/oauth/authorize');
      expect(BangumiWebUrls.oAuthToken, 'https://bgm.lat/oauth/access_token');
      expect(
        BangumiWebUrls.turnstileAuth(),
        'https://next.bgm.tv/p1/turnstile?redirect_uri=bangulite://turnstile/callback',
      );
      expect(
        buildVerifyDialogTitle(BangumiWebUrls.oAuthToken),
        '来自镜像站 bgm.lat 的验证',
      );
      expect(
        buildVerifyDialogTitle(BangumiWebUrls.turnstileAuth()),
        '来自 next.bgm.tv 的验证',
      );
      expect(
        extractTurnstileTokenFromUrl('bangulite://turnstile/callback?token=cf_token_abc'),
        'cf_token_abc',
      );
      expect(
        extractTurnstileTokenFromUrl('bangulite://turnstile/callback'),
        isNull,
      );
      expect(
        isLikelyVerificationPage(
          url: 'https://agm.lat/.within.website/x/cmd/anubis/api/pass-challenge',
        ),
        isTrue,
      );
      expect(
        isLikelyVerificationPage(
          url: 'https://agm.lat/',
          title: '正在确认你是不是机器人！',
        ),
        isTrue,
      );
      expect(
        isLikelyVerificationPage(
          url: 'https://agm.lat/',
          title: 'Bangumi 番组计划',
        ),
        isFalse,
      );

      final tokenOutcome = classifyOAuthFetchResponse(
        status: 200,
        contentType: 'application/json',
        body: '{"access_token":"tok_123","expires_in":3600}',
      );
      expect(tokenOutcome.outcomeType, OAuthFetchOutcomeType.token);

      final challengeOutcome = classifyOAuthFetchResponse(
        status: 200,
        contentType: 'text/html',
        body: '<html><title>正在确认你是不是机器人！</title></html>',
      );
      expect(challengeOutcome.outcomeType, OAuthFetchOutcomeType.challengePage);

      final redirectOutcome = classifyOAuthFetchResponse(
        status: 200,
        contentType: 'text/html',
        body: '<html><title>Bangumi 番组计划</title></html>',
        redirected: true,
        responseUrl: 'https://agm.lat/',
      );
      expect(redirectOutcome.outcomeType, OAuthFetchOutcomeType.unexpectedResponse);
      expect(redirectOutcome.diagnosticMessage, contains('HTTP 200'));
      expect(redirectOutcome.diagnosticMessage, contains('重定向'));

      final altJsonError = classifyOAuthFetchResponse(
        status: 400,
        contentType: 'application/json',
        body: '{"title":"Bad Request","description":"Invalid authorization code"}',
      );
      expect(altJsonError.outcomeType, OAuthFetchOutcomeType.officialError);
      expect(altJsonError.payload?['error_description'], 'Invalid authorization code');
      expect(BangumiHostConfig.isBangumiApiHost('api.bgm.lat'), isTrue);
      expect(BangumiHostConfig.isBangumiApiHost('next.bgm.lat'), isTrue);
      expect(
        BangumiHostConfig.rewriteResourceUrl('https://lain.bgm.tv/pic/cover/l/demo.jpg'),
        'https://lain.bgm.lat/pic/cover/l/demo.jpg',
      );
      expect(
        BangumiHostConfig.convertToActiveWebLink('https://bangumi.tv/subject/123'),
        'https://bgm.lat/subject/123',
      );
      expect(
        convertBangumiNetworkGirlStickerPath(1),
        'https://lain.bgm.lat/img/smiles/musume/musume_01.gif',
      );

      BangumiHostConfig.applyConfig(
        isMirrorMode: true,
        mirrorMode: BangumiHostConfig.customMode,
        customDomain: 'https://api.my-bgm.example/v0',
      );
      expect(BangumiAPIUrls.baseUrl, 'https://api.my-bgm.example');
      expect(BangumiWebUrls.baseUrl, 'https://my-bgm.example');
      expect(BangumiAPIUrls.newUrl, 'https://next.my-bgm.example/p1');
      expect(BangumiAPIUrls.baseResourceUrl, 'https://lain.my-bgm.example');

      BangumiHostConfig.applyConfig(
        isMirrorMode: false,
        mirrorMode: BangumiHostConfig.customMode,
        customDomain: 'my-bgm.example',
      );
      expect(BangumiHostConfig.isUsingMirror, isFalse);
      expect(BangumiAPIUrls.baseUrl, 'https://api.bgm.tv');
      expect(
        BangumiHostConfig.convertToActiveWebLink('https://bgm.lat/subject/123'),
        'https://bangumi.tv/subject/123',
      );
      expect(
        BangumiHostConfig.rewriteResourceUrl('https://lain.bgm.lat/pic/cover/l/demo.jpg'),
        'https://lain.bgm.tv/pic/cover/l/demo.jpg',
      );
    });
  });

  group('UI regression checks', () {
    setUpAll(() async {
      await ensureTestHiveBoxesOpen();
    });

    tearDown(() async {
      await MyHive.historySurfDataBase.clear();
      await MyHive.starBangumisDataBase.clear();
      await MyHive.loginUserDataBase.clear();
    });

    testWidgets('SettingsPage renders without ListTile hidden-background error', tags: ['settings'], (tester) async {
      final indexModel = TestIndexModel();
      await tester.pumpWidget(
        ChangeNotifierProvider<IndexModel>.value(
          value: indexModel,
          child: MaterialApp(
            theme: ThemeData.light(),
            darkTheme: ThemeData.dark(),
            themeMode: ThemeMode.dark,
            home: const SettingsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('NetworkConfigPage renders without ListTile error and proxy switches react', tags: ['network', 'settings'], (tester) async {
      HttpApiClient.currentProxyAddress = '127.0.0.1:7890';
      final indexModel = TestIndexModel();
      indexModel.userConfig.isProxyMode = false;
      indexModel.userConfig.isImgTagProxy = true;

      await tester.pumpWidget(
        ChangeNotifierProvider<IndexModel>.value(
          value: indexModel,
          child: const MaterialApp(
            home: NetworkConfigPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      final proxySwitchFinder = find.byType(Switch).first;
      expect(tester.widget<Switch>(proxySwitchFinder).value, isFalse);

      await tester.tap(proxySwitchFinder);
      await tester.pumpAndSettle();

      expect(indexModel.userConfig.isProxyMode, isTrue);
      expect(tester.widget<Switch>(proxySwitchFinder).value, isTrue);

      final imgProxySwitchFinder = find.descendant(
        of: find.ancestor(
          of: find.text("使外链(img标签)图片加载也使用代理流量"),
          matching: find.byType(Row),
        ),
        matching: find.byType(Switch),
      );
      expect(tester.widget<Switch>(imgProxySwitchFinder).value, isTrue);

      await tester.tap(imgProxySwitchFinder);
      await tester.pumpAndSettle();

      expect(indexModel.userConfig.isImgTagProxy, isFalse);
      expect(tester.widget<Switch>(imgProxySwitchFinder).value, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('NetworkConfigPage preserves saved proxy address after restart in mirror mode', tags: ['network', 'settings'], (tester) async {
      final previousProxy = HttpApiClient.currentProxyAddress;
      addTearDown(() {
        HttpApiClient.currentProxyAddress = previousProxy;
        BangumiHostConfig.applyConfig(isMirrorMode: false);
      });

      // 模拟关闭代理并开启镜像站重启后的状态：运行时代理为空，但 Hive userConfig 仍保留代理地址
      HttpApiClient.currentProxyAddress = '';
      BangumiHostConfig.applyConfig(isMirrorMode: true, mirrorMode: 'bgm.lat');

      final indexModel = TestIndexModel();
      indexModel.userConfig.isMirrorMode = true;
      indexModel.userConfig.bangumiMirrorMode = 'bgm.lat';
      indexModel.userConfig.isProxyMode = false;
      indexModel.userConfig.currentProxyAddress = '127.0.0.1:7890';

      await tester.pumpWidget(
        ChangeNotifierProvider<IndexModel>.value(
          value: indexModel,
          child: const MaterialApp(
            home: NetworkConfigPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final proxyTextField = tester.widget<TextField>(find.byType(TextField).first);
      expect(proxyTextField.controller?.text, '127.0.0.1:7890');

      // 重新打开代理开关后，输入框与运行时代理地址都应恢复为已保存的地址
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();

      expect(indexModel.userConfig.isProxyMode, isTrue);
      expect(proxyTextField.controller?.text, '127.0.0.1:7890');
      expect(HttpApiClient.currentProxyAddress, '127.0.0.1:7890');
    });

    testWidgets('NetworkConfigPage supports mirror switch, custom input, and security dialog', tags: ['network', 'settings'], (tester) async {
      addTearDown(() {
        BangumiHostConfig.applyConfig(isMirrorMode: false);
      });

      BangumiHostConfig.applyConfig(isMirrorMode: false);

      final indexModel = TestIndexModel();

      await tester.pumpWidget(
        ChangeNotifierProvider<IndexModel>.value(
          value: indexModel,
          child: MaterialApp(
            home: NetworkConfigPage(
              fetchMirrors: () async => const [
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
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('镜像站设置'), findsOneWidget);
      expect(find.text('fxbgm.tv'), findsOneWidget);
      expect(find.text('api不完整'), findsOneWidget);
      expect(find.text('非完整api镜像支持'), findsOneWidget);
      expect(find.text('应用'), findsNothing);
      expect(find.byType(Checkbox), findsNWidgets(3));
      final incompleteTile = find.ancestor(
        of: find.text('fxbgm.tv'),
        matching: find.byType(MirrorOptionTile),
      );
      final incompleteCheckbox = tester.widget<Checkbox>(
        find.descendant(of: incompleteTile, matching: find.byType(Checkbox)),
      );
      expect(incompleteCheckbox.value, isFalse);
      expect(incompleteCheckbox.onChanged, isNull);
      expect(find.text('https://api.bgm.tv'), findsOneWidget);

      final mirrorSwitchFinder = find.descendant(
        of: find.ancestor(
          of: find.text('镜像站设置'),
          matching: find.byType(NetworkSectionHeader),
        ),
        matching: find.byType(Switch),
      );
      expect(tester.widget<Switch>(mirrorSwitchFinder).value, isFalse);

      await tester.ensureVisible(mirrorSwitchFinder);
      await tester.tap(mirrorSwitchFinder);
      await tester.pumpAndSettle();

      expect(indexModel.userConfig.isMirrorMode, isTrue);
      expect(indexModel.userConfig.bangumiMirrorMode, 'agm.lat');
      expect(BangumiAPIUrls.baseUrl, 'https://api.agm.lat');
      expect(find.text('https://api.agm.lat'), findsOneWidget);

      final customTextField = find.byWidgetPredicate(
        (widget) =>
          widget is TextField &&
          widget.decoration?.hintText == '输入镜像根域名，如 agm.lat',
      );

      await tester.ensureVisible(customTextField);
      await tester.pumpAndSettle();
      await tester.enterText(customTextField, 'https://custom-bgm.test/v0');
      await tester.pumpAndSettle();

      final customTileTitle = find.text('自定义镜像域名');
      await tester.ensureVisible(customTileTitle);
      await tester.pumpAndSettle();
      await tester.tap(customTileTitle);
      await tester.pumpAndSettle();

      expect(indexModel.userConfig.bangumiMirrorMode, BangumiHostConfig.customMode);
      expect(indexModel.userConfig.customMirrorDomain, 'custom-bgm.test');
      expect(BangumiAPIUrls.baseUrl, 'https://api.custom-bgm.test');
      expect(find.text('https://api.custom-bgm.test'), findsOneWidget);

      await tester.ensureVisible(mirrorSwitchFinder);
      await tester.tap(mirrorSwitchFinder);
      await tester.pumpAndSettle();

      expect(indexModel.userConfig.isMirrorMode, isFalse);
      expect(indexModel.userConfig.customMirrorDomain, 'custom-bgm.test');
      expect(BangumiAPIUrls.baseUrl, 'https://api.bgm.tv');
      expect(find.text('https://api.bgm.tv'), findsOneWidget);

      final helpIcon = find.byIcon(Icons.help_outline);
      await tester.ensureVisible(helpIcon);
      await tester.tap(helpIcon);
      await tester.pumpAndSettle();

      expect(find.text('安全提醒'), findsOneWidget);
      final dialogTitleText = tester.widget<Text>(find.text('安全提醒'));
      expect(dialogTitleText.style?.fontWeight, FontWeight.bold);
      expect(find.text('只有官方域名才算安全: bangumi.tv、bgm.tv、chii.in。'), findsOneWidget);
      expect(find.text('其他第三方镜像域名，登不登录取决于你是否信任这个站。'), findsOneWidget);
      expect(find.text('镜像站可以获得你在该站的全部信息，包括账号和密码。'), findsOneWidget);

      await tester.tap(find.text('我知道了'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('BangumiGeneralContentView renders cleanly in dark mode without select error', tags: ['subject'], (tester) async {
      final indexModel = TestIndexModel();
      indexModel.userConfig.isPureDarkMode = false;
      final accountModel = AccountModel();
      final topicModel = TopicModel(subjectID: 1);
      final topicInfo = TopicInfo(id: 1001, contentTitle: 'Test Topic');
      topicModel.contentDetailData[1001] = TopicDetails(detailID: 1001)
        ..contentTitle = 'Test Topic'
        ..content = 'Body content'
        ..contentRepliedComment = [];

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<IndexModel>.value(value: indexModel),
            ChangeNotifierProvider<AccountModel>.value(value: accountModel),
          ],
          child: MaterialApp(
            darkTheme: ThemeData.dark(),
            themeMode: ThemeMode.dark,
            home: BangumiGeneralContentView<TopicModel, TopicInfo, TopicDetails>(
              contentModel: topicModel,
              contentInfo: topicInfo,
              createEmptyDetailData: TopicDetails.empty,
              getWebUrl: (_) => 'https://bgm.tv/subject/topic/1001',
              postCommentType: PostCommentType.replyTopic,
              loadContent: (_, {bool isRefresh = false}) async {},
              themeColor: null,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      final palette = AppSurfacePalette.of(tester.element(find.byType(Scaffold)));
      expect(scaffold.backgroundColor, palette.canvas);
    });

    testWidgets('BangumiGeneralContentView resolves fallback and custom themeColor in light mode', tags: ['subject'], (tester) async {
      final indexModel = TestIndexModel();
      indexModel.userConfig.isFollowThemeColor = false;
      final accountModel = AccountModel();
      final topicModel = TopicModel(subjectID: 1);
      final topicInfo = TopicInfo(id: 1002, contentTitle: 'Light Topic');
      topicModel.contentDetailData[1002] = TopicDetails(detailID: 1002)
        ..contentTitle = 'Light Topic'
        ..content = 'Body content'
        ..contentRepliedComment = [];

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<IndexModel>.value(value: indexModel),
            ChangeNotifierProvider<AccountModel>.value(value: accountModel),
          ],
          child: MaterialApp(
            theme: ThemeData.light(),
            themeMode: ThemeMode.light,
            home: BangumiGeneralContentView<TopicModel, TopicInfo, TopicDetails>(
              contentModel: topicModel,
              contentInfo: topicInfo,
              createEmptyDetailData: TopicDetails.empty,
              getWebUrl: (_) => 'https://bgm.tv/subject/topic/1002',
              postCommentType: PostCommentType.replyTopic,
              loadContent: (_, {bool isRefresh = false}) async {},
              themeColor: Colors.teal,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      final palette = AppSurfacePalette.of(tester.element(find.byType(Scaffold)));
      expect(scaffold.backgroundColor, palette.canvas);
      final headerBar = tester.widget<GeneralContentHeaderBar>(
        find.byType(GeneralContentHeaderBar),
      );
      expect(headerBar.titleText, 'Light Topic');
      final authorCard = tester.widget<GeneralContentAuthorContentCard>(
        find.byType(GeneralContentAuthorContentCard),
      );
      expect(
        authorCard.readableThemeColor,
        convertFineTuneColor(Colors.teal, darkMode: false, readableMode: true),
      );
    });

    testWidgets('showRequestSnackBar wraps long error messages without RenderFlex overflow', tags: ['core'], (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          scaffoldMessengerKey: scaffoldMessengerKey,
          home: const Scaffold(body: SizedBox.shrink()),
        ),
      );

      showRequestSnackBar(
        requestStatus: false,
        message: 'The request connection took longer than 0:00:05.000000 and it was aborted. ' * 4,
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('StarButton reacts to CommentModel userCommentDetails and prefills StarSubjectDialog', tags: ['subject', 'index'], (tester) async {
      final indexModel = TestIndexModel();
      final accountModel = AccountModel();
      final bangumiModel = BangumiModel(subjectID: 606716);
      final epModel = EpModel(subjectID: 606716, selectedEp: 1);
      final commentModel = CommentModel(subjectID: 606716);
      final bangumiDetails = BangumiDetails()
        ..id = 606716
        ..name = 'Test Subject';

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<IndexModel>.value(value: indexModel),
            ChangeNotifierProvider<AccountModel>.value(value: accountModel),
            ChangeNotifierProvider<BangumiModel>.value(value: bangumiModel),
            ChangeNotifierProvider<EpModel>.value(value: epModel),
            ChangeNotifierProvider<CommentModel>.value(value: commentModel),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Center(
                child: StarButton(bangumiDetails: bangumiDetails),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('加入收藏'), findsOneWidget);
      expect(find.byIcon(Icons.star_outline), findsOneWidget);

      commentModel.updateUserCommentDetails(
        CommentDetails()
          ..type = StarType.deprecated
          ..rate = 3
          ..comment = '弃坑原因',
      );
      await tester.pumpAndSettle();

      expect(find.text('抛弃'), findsOneWidget);
      expect(find.byIcon(Icons.star), findsOneWidget);

      await tester.tap(find.byType(StarButton));
      await tester.pumpAndSettle();

      expect(find.text('修改该番剧的收藏状态'), findsOneWidget);
      expect(find.text('抛弃'), findsWidgets);
      expect(find.text('弃坑原因'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('BangumiIndexPage cold start with expired token logs out after first frame without build error', tags: ['index', 'auth'], (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;

      final indexModel = TestIndexModel();
      indexModel.userConfig.isUpdateAlert = false;

      final calendarModel = CalendarModel()
        ..loadingCalendarFuture = Future<void>.value();
      final timelineFlowModel = TimelineFlowModel();
      final accountModel = AccountModel();
      final userModel = UserModel();

      int notifyCount = 0;
      accountModel.addListener(() {
        notifyCount += 1;
      });

      final expiredInfo = getDefaultLoginedUserInformations()
        ..accessToken = 'expired-token'
        ..refreshToken = 'expired-refresh'
        ..expiredTime = 1000;

      await MyHive.loginUserDataBase.put('loginUserInformations', expiredInfo);

      addTearDown(() async {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        AccountModel.loginedUserInformations = getDefaultLoginedUserInformations();
        await MyHive.loginUserDataBase.clear();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<IndexModel>.value(value: indexModel),
            ChangeNotifierProvider<CalendarModel>.value(value: calendarModel),
            ChangeNotifierProvider<TimelineFlowModel>.value(value: timelineFlowModel),
            ChangeNotifierProvider<AccountModel>.value(value: accountModel),
            ChangeNotifierProvider<UserModel>.value(value: userModel),
          ],
          child: MaterialApp(
            scaffoldMessengerKey: scaffoldMessengerKey,
            home: const BangumiIndexPage(),
          ),
        ),
      );

      expect(tester.takeException(), isNull);

      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(accountModel.accountLoginStatus, LoginStatus.logout);
      expect(AccountModel.loginedUserInformations.accessToken, isNull);
      expect(notifyCount, 1);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('TransitionContainer opens UnVisibleResponse without missing Material error', tags: ['core'], (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 200,
                height: 200,
                child: TransitionContainer(
                  builder: (_, openAction) {
                    return UnVisibleResponse(
                      containedInkWell: true,
                      onTap: openAction,
                      child: const ListTile(title: Text('Open Subject')),
                    );
                  },
                  next: const Scaffold(body: Text('Subject Detail')),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Subject'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      expect(find.text('Subject Detail'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Model dispose lifecycle', () {
    test('EpModel cancels in-flight getEpsInformation request and suppresses notifyListeners after dispose', tags: ['subject'], () async {
      final previousAdapter = HttpApiClient.client.httpClientAdapter;
      final hangingAdapter = HangingCancelAdapter();
      HttpApiClient.client.httpClientAdapter = hangingAdapter;

      addTearDown(() {
        HttpApiClient.client.httpClientAdapter = previousAdapter;
      });

      final epModel = EpModel(subjectID: 40404, selectedEp: 1);
      final inFlightFuture = epModel.getEpsInformationCompleter?.future;

      expect(inFlightFuture, isNotNull);
      await hangingAdapter.requestStarted.future;
      expect(epModel.requestCancelToken.isCancelled, isFalse);

      epModel.dispose();

      await inFlightFuture;

      expect(epModel.isDisposed, isTrue);
      expect(epModel.requestCancelToken.isCancelled, isTrue);
      expect(hangingAdapter.wasCancelled, isTrue);
      expect(() => epModel.notifyListeners(), returnsNormally);
    });

    test('AccountModel.getAccessToken handles non-JSON HTML 200 challenge gracefully', tags: ['auth', 'network'], () async {
      final previousAdapter = HttpApiClient.client.httpClientAdapter;
      HttpApiClient.client.httpClientAdapter = StaticHtmlResponseAdapter(
        '<!doctype html><title>正在确认你是不是机器人！</title>',
      );

      addTearDown(() {
        HttpApiClient.client.httpClientAdapter = previousAdapter;
      });

      final accountModel = AccountModel();
      String? receivedError;

      final result = await accountModel.getAccessToken(
        'fake-code',
        fallbackAction: (message) => receivedError = message,
      );

      expect(result, isFalse);
      expect(accountModel.accountLoginStatus, LoginStatus.failed);
      expect(receivedError, contains('非有效 JSON'));
    });

    test('AccountModel.getAccessToken falls back to WebView on HTML 200 challenge and consumes official token JSON', tags: ['auth', 'network'], () async {
      final previousAdapter = HttpApiClient.client.httpClientAdapter;
      final previousUserInfo = AccountModel.loginedUserInformations;
      bool webViewTriggered = false;
      String? capturedTokenUrl;

      await ensureTestHiveBoxesOpen();

      HttpApiClient.client.httpClientAdapter = OAuthSequenceAdapter(
        onFetch: (options) {
          if (options.path.contains('/oauth/access_token')) {
            return ResponseBody.fromString(
              '<!doctype html><title>正在确认你是不是机器人！</title>',
              200,
              headers: {
                Headers.contentTypeHeader: ['text/html; charset=utf-8'],
              },
            );
          }

          if (options.path.endsWith('/me')) {
            return ResponseBody.fromString(
              '{"id": 12345, "username": "mirror_user", "nickname": "Mirror User", "avatar": {"large": "https://lain.bgm.lat/a.jpg"}}',
              200,
              headers: {
                Headers.contentTypeHeader: ['application/json; charset=utf-8'],
              },
            );
          }

          return ResponseBody.fromString(
            '{"data": []}',
            200,
            headers: {
              Headers.contentTypeHeader: ['application/json; charset=utf-8'],
            },
          );
        },
      );

      addTearDown(() async {
        HttpApiClient.client.httpClientAdapter = previousAdapter;
        AccountModel.loginedUserInformations = previousUserInfo;
        await MyHive.loginUserDataBase.clear();
      });

      final accountModel = AccountModel();

      final result = await accountModel.getAccessToken(
        'valid-code',
        onNeedWebViewVerify: (tokenUrl, requestBody) async {
          webViewTriggered = true;
          capturedTokenUrl = tokenUrl;
          expect(requestBody['code'], 'valid-code');

          return {
            'access_token': 'verified-token-123',
            'expires_in': 604800,
            'refresh_token': 'verified-refresh-456',
          };
        },
      );

      expect(webViewTriggered, isTrue);
      expect(capturedTokenUrl, endsWith('/oauth/access_token'));
      expect(result, isTrue);
      expect(accountModel.accountLoginStatus, LoginStatus.logined);
      expect(AccountModel.loginedUserInformations.accessToken, 'verified-token-123');
      expect(AccountModel.loginedUserInformations.refreshToken, 'verified-refresh-456');
    });

    test('AccountModel.getAccessToken does not open WebView for official OAuth JSON error', tags: ['auth', 'network'], () async {
      final previousAdapter = HttpApiClient.client.httpClientAdapter;
      bool webViewTriggered = false;

      HttpApiClient.client.httpClientAdapter = OAuthSequenceAdapter(
        onFetch: (options) => ResponseBody.fromString(
          '{"error":"invalid_grant","error_description":"Authorization code expired"}',
          400,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        ),
      );

      addTearDown(() {
        HttpApiClient.client.httpClientAdapter = previousAdapter;
      });

      final accountModel = AccountModel();
      String? receivedError;

      final result = await accountModel.getAccessToken(
        'expired-code',
        onNeedWebViewVerify: (_, _) async {
          webViewTriggered = true;
          return null;
        },
        fallbackAction: (message) => receivedError = message,
      );

      expect(webViewTriggered, isFalse);
      expect(result, isFalse);
      expect(accountModel.accountLoginStatus, LoginStatus.failed);
      expect(receivedError, contains('Authorization code expired'));
    });
  });

  group('Network setup guide on calendar timeout', () {
    test('shouldGuideNetworkSetup only returns true when neither proxy nor mirror is enabled', tags: ['index', 'network'], () {
      BangumiHostConfig.applyConfig(isMirrorMode: false);

      final defaultConfig = AppConfig();
      expect(shouldGuideNetworkSetup(defaultConfig), isTrue);

      final proxyWithoutAddress = AppConfig()
        ..isProxyMode = true
        ..currentProxyAddress = '   ';
      expect(shouldGuideNetworkSetup(proxyWithoutAddress), isTrue);

      final proxyEnabledConfig = AppConfig()
        ..isProxyMode = true
        ..currentProxyAddress = '127.0.0.1:7890';
      expect(shouldGuideNetworkSetup(proxyEnabledConfig), isFalse);

      final mirrorEnabledConfig = AppConfig()
        ..isMirrorMode = true
        ..bangumiMirrorMode = 'bgm.lat';
      expect(shouldGuideNetworkSetup(mirrorEnabledConfig), isFalse);
    });

    test('CalendarModel relaxes total timeout when mirror or proxy is configured', tags: ['index', 'network'], () {
      final previousProxy = HttpApiClient.currentProxyAddress;
      addTearDown(() {
        BangumiHostConfig.applyConfig(isMirrorMode: false);
        HttpApiClient.currentProxyAddress = previousProxy;
      });

      final calendarModel = CalendarModel();

      BangumiHostConfig.applyConfig(isMirrorMode: false);
      HttpApiClient.currentProxyAddress = '';
      expect(calendarModel.resolveLoadTimeout(), CalendarModel.defaultCalendarLoadTimeout);

      BangumiHostConfig.applyConfig(isMirrorMode: true, mirrorMode: 'bgm.lat');
      expect(calendarModel.resolveLoadTimeout(), CalendarModel.defaultConfiguredLoadTimeout);

      BangumiHostConfig.applyConfig(isMirrorMode: false);
      HttpApiClient.currentProxyAddress = '127.0.0.1:7890';
      expect(calendarModel.resolveLoadTimeout(), CalendarModel.defaultConfiguredLoadTimeout);

      calendarModel.calendarLoadTimeout = const Duration(seconds: 8);
      expect(calendarModel.resolveLoadTimeout(), const Duration(seconds: 8));
    });

    test('CalendarModel marks lastLoadTimedOut on timeout and resets on normal response', tags: ['index', 'network'], () async {
      final previousAdapter = HttpApiClient.client.httpClientAdapter;
      final hangingAdapter = HangingCancelAdapter();
      HttpApiClient.client.httpClientAdapter = hangingAdapter;

      addTearDown(() {
        HttpApiClient.client.httpClientAdapter = previousAdapter;
      });

      final calendarModel = CalendarModel()
        ..calendarLoadTimeout = const Duration(milliseconds: 40);

      await calendarModel.loadCalendar();
      await Future<void>.delayed(Duration.zero);
      expect(calendarModel.lastLoadTimedOut, isTrue);
      expect(hangingAdapter.wasCancelled, isTrue);

      HttpApiClient.client.httpClientAdapter = OAuthSequenceAdapter(
        onFetch: (_) => ResponseBody.fromString(
          '[]',
          200,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        ),
      );

      await calendarModel.reloadCalendar();
      expect(calendarModel.lastLoadTimedOut, isFalse);
    });

    testWidgets('BangumiCalendarPage shows guide dialog on timeout without proxy/mirror and navigates to network config', tags: ['index', 'network'], (tester) async {
      final previousAdapter = HttpApiClient.client.httpClientAdapter;
      BangumiHostConfig.applyConfig(isMirrorMode: false);

      HttpApiClient.client.httpClientAdapter = OAuthSequenceAdapter(
        onFetch: (options) {
          throw DioException.connectionTimeout(
            timeout: const Duration(seconds: 5),
            requestOptions: options,
          );
        },
      );

      addTearDown(() {
        HttpApiClient.client.httpClientAdapter = previousAdapter;
        BangumiHostConfig.applyConfig(isMirrorMode: false);
      });

      final indexModel = TestIndexModel()
        ..userConfig = AppConfig();
      final calendarModel = CalendarModel();
      String? pushedRouteName;

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<IndexModel>.value(value: indexModel),
            ChangeNotifierProvider<CalendarModel>.value(value: calendarModel),
          ],
          child: MaterialApp(
            onGenerateRoute: (settings) {
              pushedRouteName = settings.name;
              return MaterialPageRoute(
                builder: (_) => const Scaffold(body: Text('MockNetworkConfig')),
              );
            },
            home: const BangumiCalendarPage(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));

      expect(calendarModel.lastLoadTimedOut, isTrue);
      expect(calendarModel.hasShownNetworkGuideDialog, isTrue);
      expect(find.text('网络连接超时'), findsOneWidget);
      expect(find.text('前往网络设置'), findsOneWidget);

      await tester.tap(find.text('前往网络设置'));
      await tester.pumpAndSettle();

      expect(pushedRouteName, Routes.networkConfig);
      expect(find.text('MockNetworkConfig'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    testWidgets('BangumiCalendarPage does not show guide dialog when mirror mode is already enabled', tags: ['index', 'network'], (tester) async {
      final previousAdapter = HttpApiClient.client.httpClientAdapter;
      BangumiHostConfig.applyConfig(isMirrorMode: true, mirrorMode: 'bgm.lat');

      HttpApiClient.client.httpClientAdapter = OAuthSequenceAdapter(
        onFetch: (options) {
          throw DioException.connectionTimeout(
            timeout: const Duration(seconds: 5),
            requestOptions: options,
          );
        },
      );

      addTearDown(() {
        HttpApiClient.client.httpClientAdapter = previousAdapter;
        BangumiHostConfig.applyConfig(isMirrorMode: false);
      });

      final indexModel = TestIndexModel()
        ..userConfig = (AppConfig()
          ..isMirrorMode = true
          ..bangumiMirrorMode = 'bgm.lat');
      final calendarModel = CalendarModel();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<IndexModel>.value(value: indexModel),
            ChangeNotifierProvider<CalendarModel>.value(value: calendarModel),
          ],
          child: const MaterialApp(
            home: BangumiCalendarPage(),
          ),
        ),
      );

      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('网络连接超时'), findsNothing);
      expect(calendarModel.hasShownNetworkGuideDialog, isFalse);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });

  group('SnackBar Hero isolation and expandable response errors', () {
    test('buildResponseErrorInfo extracts readable HTML summary and pretty-prints JSON data', tags: ['core', 'network'], () {
      const htmlOutage = '''
      <p><b>Chobits Said</b>: Can not connect to MySQL server<br /><b>Script</b>: /router.php</p>
      <script>console.log("hidden")</script>
      ''';

      final htmlInfo = buildResponseErrorInfo(
        source: 'CalendarModel',
        requestUrl: 'https://api.bgm.lat/calendar',
        statusCode: 200,
        responseData: htmlOutage,
        error: "type 'String' is not a subtype of type 'List<dynamic>'",
      );

      expect(htmlInfo.summary, contains('CalendarModel'));
      expect(htmlInfo.summary, contains('Chobits Said'));
      expect(htmlInfo.summary, isNot(contains('console.log')));
      expect(htmlInfo.detail, contains('来源: CalendarModel'));
      expect(htmlInfo.detail, contains('状态码: 200'));
      expect(htmlInfo.detail, contains('返回类型: String'));
      expect(htmlInfo.detail, contains('/router.php'));

      final jsonInfo = buildResponseErrorInfo(
        source: 'TimelineFlowModel',
        statusCode: 200,
        responseData: {'code': 'SCHEMA_CHANGED', 'items': [1, 2]},
        error: 'unexpected map',
      );

      expect(jsonInfo.detail, contains('"code": "SCHEMA_CHANGED"'));
      expect(jsonInfo.detail, contains('"items": [\n    1,\n    2\n  ]'));
    });

    testWidgets('CalendarModel parse failure shows expandable SnackBar with full response data', tags: ['core', 'index', 'network'], (tester) async {
      final previousAdapter = HttpApiClient.client.httpClientAdapter;
      HttpApiClient.client.httpClientAdapter = StaticHtmlResponseAdapter(
        '<p><b>Chobits Said</b>: Can not connect to MySQL server</p>',
      );

      addTearDown(() {
        HttpApiClient.client.httpClientAdapter = previousAdapter;
      });

      final calendarModel = CalendarModel();

      await tester.pumpWidget(
        MaterialApp(
          scaffoldMessengerKey: scaffoldMessengerKey,
          home: const Scaffold(body: SizedBox.shrink()),
        ),
      );

      await tester.runAsync(() => calendarModel.loadCalendar());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.textContaining('CalendarModel'), findsOneWidget);
      expect(find.text('展开'), findsOneWidget);
      expect(find.text('响应数据详情'), findsNothing);

      await tester.tap(find.text('展开'));
      await tester.pumpAndSettle();

      expect(find.text('响应数据详情'), findsOneWidget);
      expect(find.text('收起'), findsOneWidget);
      expect(find.textContaining('Can not connect to MySQL server'), findsWidgets);

      // 展开后即使等待远超默认显示时长，也不应自动缩回
      await tester.pump(const Duration(seconds: 60));
      expect(find.text('响应数据详情'), findsOneWidget);

      await tester.tap(find.text('收起'));
      await tester.pumpAndSettle();

      expect(find.text('响应数据详情'), findsNothing);
      expect(find.text('展开'), findsOneWidget);

      await tester.pump(const Duration(seconds: 30));
      expect(find.text('展开'), findsOneWidget);

      await tester.tap(find.byTooltip('关闭'));
      await tester.pumpAndSettle();
      expect(find.text('展开'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    testWidgets('BangumiIndexPage landscape route push with active SnackBar has no Hero tag collision', tags: ['core', 'index'], (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;

      await ensureTestHiveBoxesOpen();

      final indexModel = TestIndexModel()
        ..userConfig = (AppConfig()..isUpdateAlert = false);
      final calendarModel = CalendarModel()
        ..loadingCalendarFuture = Future<void>.value();
      final timelineFlowModel = TimelineFlowModel();
      final accountModel = AccountModel();
      final userModel = UserModel();
      final navigatorKey = GlobalKey<NavigatorState>();
      AccountModel.loginedUserInformations = getDefaultLoginedUserInformations();

      addTearDown(() async {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        await MyHive.historySurfDataBase.clear();
        await MyHive.starBangumisDataBase.clear();
        await MyHive.loginUserDataBase.clear();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<IndexModel>.value(value: indexModel),
            ChangeNotifierProvider<CalendarModel>.value(value: calendarModel),
            ChangeNotifierProvider<TimelineFlowModel>.value(value: timelineFlowModel),
            ChangeNotifierProvider<AccountModel>.value(value: accountModel),
            ChangeNotifierProvider<UserModel>.value(value: userModel),
          ],
          child: MaterialApp(
            navigatorKey: navigatorKey,
            scaffoldMessengerKey: scaffoldMessengerKey,
            home: const BangumiIndexPage(),
          ),
        ),
      );

      await tester.pump();

      showRequestSnackBar(message: '触发测试提示', requestStatus: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      navigatorKey.currentState!.push(
        MaterialPageRoute(
          builder: (_) => const Scaffold(body: Text('NextRoute')),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(tester.takeException(), isNull);
      expect(find.text('NextRoute'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 6));
    });
  });
}
