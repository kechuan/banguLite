import 'dart:async';
import 'dart:typed_data';

import 'package:bangu_lite/hive/hive_registrar.g.dart';
import 'package:bangu_lite/internal/custom_bbcode_tag.dart';
import 'package:bangu_lite/internal/hive.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/models/informations/surf/user_details.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/custom_bbcode_text.dart';
import 'package:dio/dio.dart';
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
    test('SizeTag ignores invalid sizes and clamps out-of-range values', () {
      final tag = SizeTag();
      const baseStyle = TextStyle(fontSize: 16);

      expect(tag.transformStyle(baseStyle, {'12px': ''}).fontSize, 16);
      expect(tag.transformStyle(baseStyle, {'large': ''}).fontSize, 16);
      expect(tag.transformStyle(baseStyle, {'-5': ''}).fontSize, 16);
      expect(tag.transformStyle(baseStyle, {'2': ''}).fontSize, SizeTag.minFontSize);
      expect(tag.transformStyle(baseStyle, {'200': ''}).fontSize, SizeTag.maxFontSize);
      expect(tag.transformStyle(baseStyle, {'24': ''}).fontSize, 24);
    });

    test('HexColor.toHex stays within 8 hex digits for opaque white', () {
      expect(Colors.white.toHex(), '#ffffffff');
      expect(const Color(0xFF000000).toHex(), '#ff000000');
    });

    testWidgets('BBCode safely renders empty [user], invalid [size], and [mask] wrapping WidgetSpan', (tester) async {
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

    test('getNotifications(unread: true) does not double count unreadNotifications and clearNotifications syncs isUnRead', () async {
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

    test('getNotifications returns false cleanly on HTTP 200 HTML response', () async {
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

    test('updateAccessToken preserves existing refreshToken and aborts if user logged out mid-flight', () async {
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
}
