import 'dart:async';

import 'package:bangu_lite/catalogs/surf/bangumi_picture_view_page.dart';
import 'package:bangu_lite/internal/event_bus.dart';
import 'package:bangu_lite/internal/platforms/ios_photos.dart';
import 'package:bangu_lite/internal/platforms/register_windows_applink.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('iOS deep link handling', () {
    test('handles mixed-case OAuth callback scheme and emits login route', () async {
      final completer = Completer<String>();
      final sub = bus.onLoginRoute((link) {
        if (!completer.isCompleted) completer.complete(link);
      });

      final uri = Uri.parse(
        'banguLite://oauth/bgm_login?client_id=${APPInformationRepository.bangumiAPPID}&code=ios_code_123',
      );

      expect(handleLink(uri), isTrue);
      expect(await completer.future, uri.toString());

      await sub.cancel();
    });

    test('handles case-insensitive Turnstile callback scheme and stores token', () {
      AccountModel.loginedUserInformations.turnstileToken = null;

      final uri = Uri.parse('banguLite://Turnstile/callback?token=cf_tok_ios');
      expect(handleLink(uri), isTrue);
      expect(AccountModel.loginedUserInformations.turnstileToken, 'cf_tok_ios');

      AccountModel.loginedUserInformations.turnstileToken = null;
    });

    test('ignores unrelated schemes and wrong client_id', () {
      final wrongClient = Uri.parse(
        'bangulite://oauth/bgm_login?client_id=wrong_id&code=abc',
      );
      expect(handleLink(wrongClient), isFalse);

      final otherScheme = Uri.parse('https://bgm.tv/subject/1');
      expect(handleLink(otherScheme), isFalse);
    });
  });

  group('iOS Photos MethodChannel bridge', () {
    const testChannel = MethodChannel('io.flutter.banguLite/ios_photos_test');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() {
      messenger.setMockMethodCallHandler(testChannel, null);
    });

    test('returns saved=true and passes bytes and fileName to native channel', () async {
      MethodCall? capturedCall;
      messenger.setMockMethodCallHandler(testChannel, (call) async {
        capturedCall = call;
        return <String, dynamic>{'saved': true};
      });

      final sampleBytes = Uint8List.fromList(<int>[137, 80, 78, 71]);
      final result = await saveImageToIosPhotos(
        sampleBytes,
        fileName: 'cover.png',
        channel: testChannel,
      );

      expect(result.saved, isTrue);
      expect(capturedCall?.method, 'saveImageToPhotos');
      final args = capturedCall?.arguments as Map<Object?, Object?>;
      expect(args['name'], 'cover.png');
      expect(args['bytes'], sampleBytes);
    });

    test('surfaces permission_denied error payload from native channel', () async {
      messenger.setMockMethodCallHandler(testChannel, (call) async {
        return <String, dynamic>{
          'saved': false,
          'errorCode': 'permission_denied',
          'message': '未授予相册写入权限，请在系统设置中开启',
        };
      });

      final result = await saveImageToIosPhotos(
        Uint8List.fromList(<int>[1, 2, 3]),
        fileName: 'test.png',
        channel: testChannel,
      );

      expect(result.saved, isFalse);
      expect(result.errorCode, 'permission_denied');
      expect(result.message, contains('相册写入权限'));
    });

    test('handles MissingPluginException cleanly without throwing', () async {
      messenger.setMockMethodCallHandler(testChannel, null);

      final result = await saveImageToIosPhotos(
        Uint8List.fromList(<int>[1, 2, 3]),
        fileName: 'test.png',
        channel: testChannel,
      );

      expect(result.saved, isFalse);
      expect(result.errorCode, 'missing_plugin');
    });

    test('openIosAppSettings invokes native openAppSettings method', () async {
      messenger.setMockMethodCallHandler(testChannel, (call) async {
        if (call.method == 'openAppSettings') return true;
        return false;
      });

      expect(await openIosAppSettings(channel: testChannel), isTrue);
    });
  });

  group('iOS image filename and release asset helpers', () {
    test('buildSavedImageFileName formats custom and timestamped names', () {
      expect(buildSavedImageFileName('bangumi_cover'), 'bangumi_cover.png');
      expect(
        buildSavedImageFileName(null, now: DateTime(2026, 12, 30, 8, 5, 9)),
        'image-2026-12-30 08-05-09.png',
      );
    });

    test('AbiType.ios matches unsigned iOS ipa release asset name', () {
      const assetName = 'banguLite-1.0.0-ios-unsigned.ipa';
      expect(assetName.contains(AbiType.ios.name), isTrue);
      expect(AbiType.ios.abiName, 'iOS');
    });
  });
}
