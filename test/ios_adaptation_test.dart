import 'dart:async';

import 'package:bangu_lite/catalogs/surf/bangumi_picture_view_page.dart';
import 'package:bangu_lite/internal/event_bus.dart';
import 'package:bangu_lite/internal/platforms/ios_photos.dart';
import 'package:bangu_lite/internal/platforms/register_windows_applink.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/routes/ios_swipe_back_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('iOS deep link handling', () {
    test(
      'handles mixed-case OAuth callback scheme and emits login route',
      tags: ['core', 'auth'],
      () async {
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

    test(
      'handles case-insensitive Turnstile callback scheme and stores token',
      tags: ['core', 'auth'],
      () {
      AccountModel.loginedUserInformations.turnstileToken = null;

      final uri = Uri.parse('banguLite://Turnstile/callback?token=cf_tok_ios');
      expect(handleLink(uri), isTrue);
      expect(AccountModel.loginedUserInformations.turnstileToken, 'cf_tok_ios');

      AccountModel.loginedUserInformations.turnstileToken = null;
    });

    test(
      'ignores unrelated schemes and wrong client_id',
      tags: ['core', 'auth'],
      () {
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

    test(
      'returns saved=true and passes bytes and fileName to native channel',
      tags: ['core', 'surf'],
      () async {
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

    test(
      'surfaces permission_denied error payload from native channel',
      tags: ['core', 'surf'],
      () async {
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

    test(
      'handles MissingPluginException cleanly without throwing',
      tags: ['core', 'surf'],
      () async {
      messenger.setMockMethodCallHandler(testChannel, null);

      final result = await saveImageToIosPhotos(
        Uint8List.fromList(<int>[1, 2, 3]),
        fileName: 'test.png',
        channel: testChannel,
      );

      expect(result.saved, isFalse);
      expect(result.errorCode, 'missing_plugin');
    });

    test(
      'openIosAppSettings invokes native openAppSettings method',
      tags: ['core', 'surf'],
      () async {
      messenger.setMockMethodCallHandler(testChannel, (call) async {
        if (call.method == 'openAppSettings') return true;
        return false;
      });

      expect(await openIosAppSettings(channel: testChannel), isTrue);
    });
  });

  group('iOS image filename and release asset helpers', () {
    test(
      'sanitizeImageFileName formats custom, sanitized, and timestamped names',
      tags: ['core', 'settings'],
      () {
        expect(sanitizeImageFileName('bangumi_cover'), 'bangumi_cover.png');
        expect(sanitizeImageFileName('cover:ep/01?'), 'cover_ep_01_.png');
        expect(
          sanitizeImageFileName(null, now: DateTime(2026, 12, 30, 8, 5, 9)),
          'image-2026-12-30 08-05-09.png',
        );
      },
    );

    test(
      'AbiType.ios matches unsigned iOS ipa release asset name',
      tags: ['core', 'settings'],
      () {
      const assetName = 'banguLite-1.0.0-ios-unsigned.ipa';
      expect(assetName.contains(AbiType.ios.name), isTrue);
      expect(AbiType.ios.abiName, 'iOS');
    });
  });

  group('IosSwipeBackPageRoute on iPad & iPhone', () {
    Future<void> pumpRouteHost(
      WidgetTester tester, {
      required Size viewportSize,
      required Widget detailPage,
      bool enableFullScreenBackGesture = true,
    }) async {
      tester.view.physicalSize = viewportSize;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      IosSwipeBackPageRoute<void>(
                        enableFullScreenBackGesture: enableFullScreenBackGesture,
                        builder: (_) => detailPage,
                      ),
                    );
                  },
                  child: const Text('OpenDetail'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OpenDetail'));
      await tester.pumpAndSettle();
    }

    testWidgets(
      'resolves 6px-grid swipe-back trigger zones on iPhone and iPad',
      tags: ['core'],
      (tester) async {
        late double iphoneEdgeWidth;
        late double iphoneEndEdgeWidth;
        late double iphoneContentZoneWidth;
        late double ipadEdgeWidth;
        late double ipadEndEdgeWidth;
        late double ipadContentZoneWidth;

        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) {
                iphoneEdgeWidth = resolveIosSwipeBackEdgeWidth(context);
                iphoneEndEdgeWidth = resolveIosSwipeBackEndEdgeWidth(context);
                iphoneContentZoneWidth = resolveIosSwipeBackContentZoneWidth(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        expect(iphoneEdgeWidth, 30.0);
        expect(iphoneEndEdgeWidth, 30.0);
        expect(iphoneContentZoneWidth, closeTo(136.5, 0.01));

        tester.view.physicalSize = const Size(1024, 1366);
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) {
                ipadEdgeWidth = resolveIosSwipeBackEdgeWidth(context);
                ipadEndEdgeWidth = resolveIosSwipeBackEndEdgeWidth(context);
                ipadContentZoneWidth = resolveIosSwipeBackContentZoneWidth(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        expect(ipadEdgeWidth, 48.0);
        expect(ipadEndEdgeWidth, 48.0);
        expect(ipadContentZoneWidth, 240.0);
      },
    );

    testWidgets(
      'pops route on iPad left-zone swipe and ignores right-side drags',
      tags: ['core'],
      (tester) async {
      await pumpRouteHost(
        tester,
        viewportSize: const Size(1024, 1366),
        detailPage: const Scaffold(body: Center(child: Text('DetailScreen'))),
      );

      expect(find.text('DetailScreen'), findsOneWidget);

      // Right-side drag (> 240pt) must NOT accidentally pop
      await tester.dragFrom(const Offset(600, 600), const Offset(280, 0));
      await tester.pumpAndSettle();
      expect(find.text('DetailScreen'), findsOneWidget);

      // Left-zone drag (x=180 <= 240pt on iPad) pops smoothly without reaching physical bezel
      await tester.dragFrom(const Offset(180, 600), const Offset(280, 0));
      await tester.pumpAndSettle();

      expect(find.text('DetailScreen'), findsNothing);
      expect(find.text('OpenDetail'), findsOneWidget);
    });

    testWidgets(
      'pops route from 48pt iPad left edge even over PageView',
      tags: ['core'],
      (tester) async {
      await pumpRouteHost(
        tester,
        viewportSize: const Size(1024, 1366),
        detailPage: Scaffold(
          body: PageView(
            children: const [
              Center(child: Text('TabPage0')),
              Center(child: Text('TabPage1')),
            ],
          ),
        ),
      );

      expect(find.text('TabPage0'), findsOneWidget);

      // Start at x=40 (outside Flutter's default 20pt edge, inside our 48pt iPad edge)
      await tester.dragFrom(const Offset(40, 600), const Offset(280, 0));
      await tester.pumpAndSettle();

      expect(find.text('TabPage0'), findsNothing);
      expect(find.text('OpenDetail'), findsOneWidget);
    });

    testWidgets(
      'preserves inner horizontal scroll and rejects leftward swipe',
      tags: ['core'],
      (tester) async {
      final scrollController = ScrollController();
      addTearDown(scrollController.dispose);

      await pumpRouteHost(
        tester,
        viewportSize: const Size(1024, 1366),
        detailPage: Scaffold(
          body: ListView.builder(
            controller: scrollController,
            scrollDirection: Axis.horizontal,
            itemCount: 20,
            itemBuilder: (_, index) => SizedBox(
              width: 200,
              child: Center(child: Text('Item $index')),
            ),
          ),
        ),
      );

      // Swipe left inside horizontal list -> scrolls list, never pops
      await tester.dragFrom(const Offset(600, 600), const Offset(-260, 0));
      await tester.pumpAndSettle();

      expect(find.text('OpenDetail'), findsNothing);
      final double offsetAfterLeftSwipe = scrollController.offset;
      expect(offsetAfterLeftSwipe, greaterThan(100));

      // Swipe right inside scrolled horizontal list -> child wins and scrolls back instead of popping
      await tester.dragFrom(const Offset(600, 600), const Offset(150, 0));
      await tester.pumpAndSettle();

      expect(find.text('OpenDetail'), findsNothing);
      expect(scrollController.offset, lessThan(offsetAfterLeftSwipe));
    });

    testWidgets(
      'respects PopScope(canPop: false) and does not pop',
      tags: ['core'],
      (tester) async {
      await pumpRouteHost(
        tester,
        viewportSize: const Size(1024, 1366),
        detailPage: const PopScope(
          canPop: false,
          child: Scaffold(body: Center(child: Text('LockedDraft'))),
        ),
      );

      await tester.dragFrom(const Offset(160, 600), const Offset(300, 0));
      await tester.pumpAndSettle();

      expect(find.text('LockedDraft'), findsOneWidget);
    });

    testWidgets(
      'edge-only mode ignores content-zone swipe (PhotoView/WebView) but pops from left or right edge',
      tags: ['core'],
      (tester) async {
      await pumpRouteHost(
        tester,
        viewportSize: const Size(1024, 1366),
        enableFullScreenBackGesture: false,
        detailPage: const Scaffold(body: Center(child: Text('PhotoCanvas'))),
      );

      // Content-zone rightward drag must NOT pop (preserves image panning)
      await tester.dragFrom(const Offset(160, 600), const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(find.text('PhotoCanvas'), findsOneWidget);

      // 48pt left-edge drag DOES pop cleanly
      await tester.dragFrom(const Offset(40, 600), const Offset(280, 0));
      await tester.pumpAndSettle();
      expect(find.text('PhotoCanvas'), findsNothing);
      expect(find.text('OpenDetail'), findsOneWidget);

      // Re-open and verify 48pt right-edge leftward drag ALSO pops cleanly
      await tester.tap(find.text('OpenDetail'));
      await tester.pumpAndSettle();
      expect(find.text('PhotoCanvas'), findsOneWidget);

      await tester.dragFrom(const Offset(1000, 600), const Offset(-280, 0));
      await tester.pumpAndSettle();
      expect(find.text('PhotoCanvas'), findsNothing);
      expect(find.text('OpenDetail'), findsOneWidget);
    });

    testWidgets(
      'pops route on right-edge leftward swipe on iPhone while preserving right-edge taps and vertical scroll',
      tags: ['core'],
      (tester) async {
      int trailingTapCount = 0;
      final scrollController = ScrollController();
      addTearDown(scrollController.dispose);

      await pumpRouteHost(
        tester,
        viewportSize: const Size(390, 844),
        detailPage: Scaffold(
          appBar: AppBar(
            actions: [
              IconButton(
                key: const ValueKey('trailingAction'),
                onPressed: () => trailingTapCount += 1,
                icon: const Icon(Icons.more_vert),
              ),
            ],
          ),
          body: ListView.builder(
            controller: scrollController,
            itemCount: 40,
            itemBuilder: (_, index) => SizedBox(
              height: 60,
              child: Align(
                alignment: Alignment.centerRight,
                child: Text('Row $index'),
              ),
            ),
          ),
        ),
      );

      // Tapping a button overlapping the right edge still works normally
      await tester.tap(find.byKey(const ValueKey('trailingAction')));
      await tester.pumpAndSettle();
      expect(trailingTapCount, 1);
      expect(find.text('Row 0'), findsOneWidget);

      // Vertical scroll near the right edge scrolls the list without popping
      await tester.dragFrom(const Offset(378, 500), const Offset(0, -240));
      await tester.pumpAndSettle();
      expect(scrollController.offset, greaterThan(100));
      expect(find.text('OpenDetail'), findsNothing);

      // Right-edge leftward swipe (x=378 within 30pt of 390pt edge) pops smoothly
      await tester.dragFrom(const Offset(378, 500), const Offset(-220, 0));
      await tester.pumpAndSettle();
      expect(find.text('OpenDetail'), findsOneWidget);
    });

    testWidgets(
      'right-edge leftward swipe respects PopScope(canPop: false)',
      tags: ['core'],
      (tester) async {
      await pumpRouteHost(
        tester,
        viewportSize: const Size(390, 844),
        detailPage: const PopScope(
          canPop: false,
          child: Scaffold(body: Center(child: Text('LockedDraftRight'))),
        ),
      );

      await tester.dragFrom(const Offset(378, 500), const Offset(-220, 0));
      await tester.pumpAndSettle();

      expect(find.text('LockedDraftRight'), findsOneWidget);
    });
  });
}
