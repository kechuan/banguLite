import 'dart:async';
import 'dart:typed_data';

import 'package:bangu_lite/catalogs/index/bangumi_sort_page.dart';
import 'package:bangu_lite/catalogs/index/bangumi_star_page.dart';
import 'package:bangu_lite/catalogs/surf/bangumi_notifications_page.dart';
import 'package:bangu_lite/delegates/star_sort_strategy.dart';
import 'package:bangu_lite/hive/hive_registrar.g.dart';
import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/bangumi_define/content_status_const.dart';
import 'package:bangu_lite/internal/custom_bbcode_tag.dart';
import 'package:bangu_lite/internal/hive.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/services/image_storage_service.dart';
import 'package:bangu_lite/models/informations/local/sort_filter_query.dart';
import 'package:bangu_lite/models/informations/local/star_details.dart';
import 'package:bangu_lite/models/informations/subjects/comment_details.dart';
import 'package:bangu_lite/models/informations/surf/surf_timeline_details.dart';
import 'package:bangu_lite/models/informations/surf/user_details.dart';
import 'package:bangu_lite/models/informations/surf/user_notification_details.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/custom_bbcode_text.dart';
import 'package:bangu_lite/widgets/components/history_page_panels.dart';
import 'package:bangu_lite/widgets/fragments/comment_filter.dart';
import 'package:bangu_lite/widgets/fragments/refresh_indicator.dart';
import 'package:dio/dio.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:provider/provider.dart';

class _StubIndexModel extends IndexModel {
  @override
  void initModel() {}
}

class _CallbackHttpAdapter implements HttpClientAdapter {
  _CallbackHttpAdapter(this.onFetch);

  final FutureOr<ResponseBody> Function(RequestOptions options) onFetch;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return await onFetch(options);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('BBCode tags and displays hardening', () {
    test('SizeTag ignores invalid sizes and clamps out-of-range values', tags: ['core', 'subject'], () {
      final tag = SizeTag();
      const baseStyle = TextStyle(fontSize: 16);

      expect(tag.transformStyle(baseStyle, {'12px': ''}).fontSize, 16);
      expect(tag.transformStyle(baseStyle, {'large': ''}).fontSize, 16);
      expect(tag.transformStyle(baseStyle, {'-5': ''}).fontSize, 16);
      expect(tag.transformStyle(baseStyle, {'2': ''}).fontSize, SizeTag.minFontSize);
      expect(tag.transformStyle(baseStyle, {'200': ''}).fontSize, SizeTag.maxFontSize);
      expect(tag.transformStyle(baseStyle, {'24': ''}).fontSize, 24);
    });

    test('HexColor.toHex stays within 8 hex digits for opaque white', tags: ['core'], () {
      expect(Colors.white.toHex(), '#ffffffff');
      expect(const Color(0xFF000000).toHex(), '#ff000000');
    });

    testWidgets('BBCode safely renders empty [user], invalid [size], and [mask] wrapping WidgetSpan', tags: ['core', 'subject'], (tester) async {
      final indexModel = _StubIndexModel();

      await tester.pumpWidget(
        ChangeNotifierProvider<IndexModel>.value(
          value: indexModel,
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => AdapterBBCodeText(
                  data: '[user][/user][user]alice[/user] [size=bad]ok[/size] [mask][i]hidden[/i][/mask]',
                  stylesheet: appDefaultBBStyleSheet(context),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('@alice'), findsOneWidget);
      expect(find.byType(MaskDisplay), findsOneWidget);
    });
  });

  group('AccountModel notifications and refresh hardening', () {
    bool hiveInitialized = false;

    setUpAll(() async {
      if (!Hive.isAdapterRegistered(0)) {
        Hive.registerAdapters();
      }
      MyHive.loginUserDataBase = await Hive.openBox<LoginedUserInformations>(
        HiveBoxKey.loginUserDataBase,
        bytes: Uint8List(0),
      );
      hiveInitialized = true;
    });

    tearDownAll(() async {
      if (hiveInitialized) {
        await MyHive.loginUserDataBase.close();
      }
    });

    test('getNotifications(unread: true) does not double count unreadNotifications and clearNotifications syncs isUnRead', tags: ['auth', 'surf'], () async {
      final previousAdapter = HttpApiClient.client.httpClientAdapter;
      final previousUser = AccountModel.loginedUserInformations;

      addTearDown(() {
        HttpApiClient.client.httpClientAdapter = previousAdapter;
        AccountModel.loginedUserInformations = previousUser;
      });

      AccountModel.loginedUserInformations = getDefaultLoginedUserInformations()
        ..accessToken = 'valid-token';

      HttpApiClient.client.httpClientAdapter = _CallbackHttpAdapter((options) {
        if (options.path.endsWith('/notify')) {
          return ResponseBody.fromString(
            '{"data":[{"id":1,"type":1,"title":"T1","mainID":10,"relatedID":2,"createdAt":1000,"unread":true,"sender":{"id":9,"username":"u1","nickname":"U1","avatar":{"large":"https://lain.bgm.tv/a.jpg"}}}]}',
            200,
            headers: {
              Headers.contentTypeHeader: ['application/json; charset=utf-8'],
            },
          );
        }

        if (options.path.endsWith('/clear-notify')) {
          return ResponseBody.fromString(
            '{}',
            200,
            headers: {
              Headers.contentTypeHeader: ['application/json; charset=utf-8'],
            },
          );
        }

        return ResponseBody.fromString('{}', 200);
      });

      final accountModel = AccountModel();

      expect(await accountModel.getNotifications(unread: true), isTrue);
      expect(accountModel.unreadNotifications, 1);

      // Pulling unread notifications again should not double-count existing notification id=1
      expect(await accountModel.getNotifications(unread: true), isTrue);
      expect(accountModel.unreadNotifications, 1);

      expect(await accountModel.clearNotifications(), isTrue);
      expect(accountModel.unreadNotifications, 0);
      expect(accountModel.currentUserNotifications.first.isUnRead, isFalse);
    });

    test('getNotifications returns false cleanly on HTTP 200 HTML response', tags: ['auth', 'surf', 'network'], () async {
      final previousAdapter = HttpApiClient.client.httpClientAdapter;
      final previousUser = AccountModel.loginedUserInformations;

      addTearDown(() {
        HttpApiClient.client.httpClientAdapter = previousAdapter;
        AccountModel.loginedUserInformations = previousUser;
      });

      AccountModel.loginedUserInformations = getDefaultLoginedUserInformations()
        ..accessToken = 'valid-token';

      HttpApiClient.client.httpClientAdapter = _CallbackHttpAdapter((_) {
        return ResponseBody.fromString(
          '<!doctype html><title>Bot check</title>',
          200,
          headers: {
            Headers.contentTypeHeader: ['text/html; charset=utf-8'],
          },
        );
      });

      String? capturedError;
      final accountModel = AccountModel();

      final bool ok = await accountModel.getNotifications(
        fallbackAction: (msg) => capturedError = msg,
      );

      expect(ok, isFalse);
      expect(capturedError, isNotNull);
    });

    test('updateAccessToken preserves existing refreshToken and aborts if user logged out mid-flight', tags: ['auth'], () async {
      final previousAdapter = HttpApiClient.client.httpClientAdapter;
      final previousUser = AccountModel.loginedUserInformations;

      addTearDown(() {
        HttpApiClient.client.httpClientAdapter = previousAdapter;
        AccountModel.loginedUserInformations = previousUser;
      });

      final accountModel = AccountModel();
      AccountModel.loginedUserInformations = getDefaultLoginedUserInformations()
        ..accessToken = 'old-access'
        ..refreshToken = 'keep-refresh-token';

      // Case 1: server omits refresh_token -> preserve existing refresh token
      HttpApiClient.client.httpClientAdapter = _CallbackHttpAdapter((_) {
        return ResponseBody.fromString(
          '{"access_token":"new-access","expires_in":3600}',
          200,
          headers: {
            Headers.contentTypeHeader: ['application/json; charset=utf-8'],
          },
        );
      });

      expect(await accountModel.updateAccessToken('keep-refresh-token'), isTrue);
      expect(AccountModel.loginedUserInformations.accessToken, 'new-access');
      expect(AccountModel.loginedUserInformations.refreshToken, 'keep-refresh-token');

      // Case 2: user logs out while refresh request is in-flight -> do not resurrect session
      final responseGate = Completer<void>();
      HttpApiClient.client.httpClientAdapter = _CallbackHttpAdapter((_) async {
        await responseGate.future;
        return ResponseBody.fromString(
          '{"access_token":"stale-access","expires_in":3600}',
          200,
          headers: {
            Headers.contentTypeHeader: ['application/json; charset=utf-8'],
          },
        );
      });

      final pendingRefresh = accountModel.updateAccessToken('keep-refresh-token');
      accountModel.logout();
      responseGate.complete();

      expect(await pendingRefresh, isFalse);
      expect(AccountModel.loginedUserInformations.accessToken, isNull);
    });
  });

  group('Sort and Star maintainability hardening', () {
    testWidgets('BangumiSortPage paginates sequentially without skipping offsets and renders empty state', tags: ['index'], (tester) async {
      final List<int> requestedOffsets = [];
      final indexModel = _StubIndexModel();
      final sortKey = GlobalKey<BangumiSortPageState>();

      await tester.pumpWidget(
        ChangeNotifierProvider<IndexModel>.value(
          value: indexModel,
          child: MaterialApp(
            home: BangumiSortPage(
              key: sortKey,
              searchFetcher: ({
                required query,
                required sortType,
                required searchOffset,
                cancelToken,
              }) async {
                requestedOffsets.add(searchOffset);
                final List<Map<String, dynamic>> items =
                  searchOffset >= 20 ?
                  const [] :
                  List.generate(
                    10,
                    (idx) => {
                      'id': searchOffset + idx + 1,
                      'name': 'Anime ${searchOffset + idx + 1}',
                      'name_cn': '番剧 ${searchOffset + idx + 1}',
                      'date': '2026-04-01',
                      'eps': 12,
                      'rating': {'total': 100, 'score': 8.0, 'rank': searchOffset + idx + 1, 'count': {}},
                    },
                  );

                return Response<dynamic>(
                  requestOptions: RequestOptions(path: '/v0/search/subjects'),
                  statusCode: 200,
                  data: {'data': items, 'total': 20},
                );
              },
            ),
          ),
        ),
      );

      const query = SortFilterQuery(
        startYear: 2026,
        startMonth: 1,
        endYear: 2026,
        endMonth: 12,
      );

      await sortKey.currentState!.loadNewData(query);
      await tester.pump();
      expect(requestedOffsets, [0]);
      expect(sortKey.currentState!.messageList.length, 10);

      await sortKey.currentState!.loadMoreData(query);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(requestedOffsets, [0, 10]);
      expect(sortKey.currentState!.messageList.length, 20);
    });

    test('buildStarSections does not mutate original Hive items and formats rank/score diff safely', tags: ['index'], () {
      final original = StarBangumiDetails()
        ..bangumiID = 101
        ..name = 'Original'
        ..airDate = '2026-04-01'
        ..joinDate = '2026-04-02'
        ..rank = 120
        ..score = 7.5;

      final sections = buildStarSections(
        rawItems: [original],
        starsUpdateRating: {
          101: {'rank': 88, 'score': 8.2},
        },
        sortStrategy: const RankSortStrategy(),
        isReversed: false,
      );

      expect(original.rank, 120);
      expect(original.score, 7.5);
      expect(sections.length, 1);

      final entry = sections.first.items.first;
      expect(entry.display.rank, 88);
      expect(
        formatStarUpdateText(
          original: entry.original,
          display: entry.display,
          sortType: SortType.rank,
        ),
        '收藏时: 120\n现在时: 88',
      );
      expect(
        formatStarUpdateText(
          original: entry.original,
          display: entry.display,
          sortType: SortType.score,
        ),
        '收藏时: 7.5\n现在时: 8.2',
      );
    });
  });

  group('Surf auxiliary utilities hardening', () {
    test('resolveNotificationTarget appends & instead of second ? for timeline replies', tags: ['surf'], () {
      final notification = UserNotification(id: 7)
        ..notificationType = NotificationType.timelineReply
        ..contentTitle = '吐槽'
        ..sourceID = 12345
        ..relatedID = 999;

      final target = resolveNotificationTarget(notification);
      final parsedUri = Uri.parse(target.link);

      expect(parsedUri.queryParameters['timelineID'], '12345');
      expect(parsedUri.queryParameters['sourceTitle'], isNotEmpty);
      expect(parsedUri.fragment, 'post_999');
      expect('?'.allMatches(target.link).length, 1);
    });

    test('sanitizeImageFileName strips illegal filename characters and falls back cleanly', tags: ['core'], () {
      final fixedTime = DateTime(2026, 12, 20, 8, 5, 9);

      expect(
        sanitizeImageFileName('Re:Zero / Season 3?*', now: fixedTime),
        'Re_Zero _ Season 3_.png',
      );
      expect(
        sanitizeImageFileName('   ...  ', now: fixedTime),
        'image-2026-12-20 08-05-09.png',
      );
      expect(
        sanitizeImageFileName('cover.png', now: fixedTime),
        'cover.png',
      );
    });

    test('computeHistoryShowTimeFlags marks 15-minute buckets deterministically', tags: ['index'], () {
      final baseMs = DateTime(2026, 12, 20, 12, 0).millisecondsSinceEpoch;
      final items = [
        SurfTimelineDetails(detailID: 1)..updatedAt = baseMs,
        SurfTimelineDetails(detailID: 2)..updatedAt = baseMs - 5 * 60 * 1000,
        SurfTimelineDetails(detailID: 3)..updatedAt = baseMs - 20 * 60 * 1000,
      ];

      expect(computeHistoryShowTimeFlags(items), [true, false, true]);
    });

    test('assignOriginalCommentFloors preserves floor and sub-reply numbers across reverse and author filters', tags: ['subject'], () {
      final subA = EpCommentDetails()..commentID = 101;
      final subB = EpCommentDetails()..commentID = 102;
      final c1 = EpCommentDetails()
        ..commentID = 1
        ..userInformation = (UserInformation()..userID = 10);
      final c2 = EpCommentDetails()
        ..commentID = 2
        ..userInformation = (UserInformation()..userID = 20)
        ..repliedComment = [subA, subB];
      final c3 = EpCommentDetails()
        ..commentID = 3
        ..userInformation = (UserInformation()..userID = 10);

      final List<EpCommentDetails> source = [c1, c2, c3];
      assignOriginalCommentFloors(source, startFloor: 2);

      final reversed = filterCommentList(BangumiCommentRelatedType.reversed, source);
      expect(reversed.map((e) => e.epCommentIndex).toList(), ['4', '3', '2']);
      expect(c2.repliedComment!.map((e) => e.epCommentIndex).toList(), ['3-1', '3-2']);

      final authorOnly = filterCommentList(
        BangumiCommentRelatedType.author,
        source,
        referID: 10,
      );
      expect(authorOnly.map((e) => e.epCommentIndex).toList(), ['2', '4']);
    });

    testWidgets('TextFooter in compact 220px viewport with bottom SafeArea triggers onLoad within short drag', tags: ['surf', 'index'], (tester) async {
      expect(refreshIndicatorFrictionFactor(0.95), greaterThanOrEqualTo(0.42));

      int loadCount = 0;
      final EasyRefreshController refreshController = EasyRefreshController();
      final ScrollController scrollController = ScrollController();
      addTearDown(() {
        refreshController.dispose();
        scrollController.dispose();
      });

      await tester.pumpWidget(
        ChangeNotifierProvider<IndexModel>.value(
          value: _StubIndexModel(),
          child: MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 780),
                padding: EdgeInsets.only(top: 32, bottom: 48),
              ),
              child: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 320,
                    height: 220,
                    child: EasyRefresh(
                      controller: refreshController,
                      scrollController: scrollController,
                      footer: const TextFooter(),
                      onLoad: () async {
                        loadCount += 1;
                      },
                      child: ListView.builder(
                        controller: scrollController,
                        padding: EdgeInsets.zero,
                        itemCount: 3,
                        itemBuilder: (_, index) => SizedBox(
                          height: 48,
                          child: Text('Item $index'),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.timedDrag(
        find.byType(ListView),
        const Offset(0, -140),
        const Duration(milliseconds: 300),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(refreshController.footerState?.safeOffset, 0.0);
      expect(refreshController.footerState?.actualTriggerOffset, kRefreshIndicatorTriggerOffset);
      expect(loadCount, 1);
    });

    testWidgets('callRefresh(duration: null) still fires onRefresh while AnimatedSize resizes viewport', tags: ['surf'], (tester) async {
      int refreshCount = 0;
      bool expanded = true;
      late StateSetter setOuterState;
      final EasyRefreshController refreshController = EasyRefreshController();
      final ScrollController scrollController = ScrollController();
      addTearDown(() {
        refreshController.dispose();
        scrollController.dispose();
      });

      await tester.pumpWidget(
        ChangeNotifierProvider<IndexModel>.value(
          value: _StubIndexModel(),
          child: MaterialApp(
            home: StatefulBuilder(
              builder: (_, setState) {
                setOuterState = setState;
                return Scaffold(
                  body: Column(
                    children: [
                      AnimatedSize(
                        duration: const Duration(milliseconds: 240),
                        child: expanded ? const SizedBox(height: 260) : const SizedBox.shrink(),
                      ),
                      Expanded(
                        child: EasyRefresh(
                          controller: refreshController,
                          scrollController: scrollController,
                          header: const TextHeader(),
                          onRefresh: () async {
                            refreshCount += 1;
                          },
                          child: ListView(
                            controller: scrollController,
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [SizedBox(height: 120)],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      setOuterState(() => expanded = false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        refreshController.callRefresh(
          scrollController: scrollController,
          duration: null,
          overOffset: 6,
        );
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(refreshCount, 1);
    });
  });
}
