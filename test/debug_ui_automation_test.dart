@Tags(['debug_ui'])
library;

import 'package:bangu_lite/internal/debug_ui_automation.dart';
import 'package:bangu_lite/internal/platforms/debug_window_resizer.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class const MockUserAvatarTile({
  super.key,
  required final VoidCallback onTap,
}) extends StatelessWidget {

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: const SizedBox(
        width: 42,
        height: 42,
        child: ColoredBox(color: Colors.amber),
      ),
    );
  }
}

void main() {
  setUp(() => DebugUiAutomation.routeTracker.reset());

  testWidgets('DebugUiAutomation finds exact RichText span and Tooltip targets and dispatches taps', (tester) async {
    int linkTapCount = 0;
    int iconTapCount = 0;

    final linkRecognizer = TapGestureRecognizer()..onTap = () => linkTapCount += 1;
    addTearDown(linkRecognizer.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppBar(
            leading: Tooltip(
              message: '返回',
              child: IconButton(
                onPressed: () => iconTapCount += 1,
                icon: const Icon(Icons.arrow_back),
              ),
            ),
            title: const Text('测试页'),
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Offstage(
                offstage: true,
                child: Text('时间线吐槽'),
              ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: RichText(
                  text: TextSpan(
                    style: const TextStyle(fontSize: 16, color: Colors.black),
                    children: [
                      const TextSpan(text: '前置文案 '),
                      TextSpan(
                        text: '时间线吐槽',
                        style: const TextStyle(color: Colors.blue),
                        recognizer: linkRecognizer,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final linkTargets = DebugUiAutomation.findVisibleTargets(query: '时间线吐槽');
    expect(linkTargets.length, 1);

    await DebugUiAutomation.dispatchTap(
      Offset(linkTargets.first.centerX, linkTargets.first.centerY),
      holdDuration: Duration.zero,
    );
    await tester.pump();
    expect(linkTapCount, 1);

    final backTargets = DebugUiAutomation.findVisibleTargets(query: '返回');
    expect(backTargets, isNotEmpty);

    await DebugUiAutomation.dispatchTap(
      Offset(backTargets.first.centerX, backTargets.first.centerY),
      holdDuration: Duration.zero,
    );
    await tester.pump();
    expect(iconTapCount, 1);
  });

  testWidgets('DebugUiAutomation discovers toggles, inputs, non-text interactive widgets and enters text', (tester) async {
    bool switchValue = false;
    int avatarTapCount = 0;
    String submittedValue = '';
    final controller = TextEditingController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [DebugUiAutomation.routeTracker],
        home: StatefulBuilder(
          builder: (_, setState) => Scaffold(
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Switch(
                  value: switchValue,
                  onChanged: (next) => setState(() => switchValue = next),
                ),
                MockUserAvatarTile(onTap: () => avatarTapCount += 1),
                TextField(
                  controller: controller,
                  decoration: const InputDecoration(hintText: '搜索番剧'),
                  onSubmitted: (value) => submittedValue = value,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(DebugUiAutomation.routeTracker.snapshot().length, 1);

    final toggleTargets = DebugUiAutomation.findVisibleTargets(query: 'Switch');
    expect(toggleTargets.length, 1);
    expect(toggleTargets.first.kind, 'toggle');
    expect(toggleTargets.first.meta?['value'], isFalse);

    await DebugUiAutomation.dispatchTap(
      Offset(toggleTargets.first.centerX, toggleTargets.first.centerY),
      holdDuration: Duration.zero,
    );
    await tester.pumpAndSettle();
    expect(switchValue, isTrue);

    final avatarTargets = DebugUiAutomation.findVisibleTargets(query: 'MockUserAvatarTile');
    expect(avatarTargets.length, 1);
    expect(avatarTargets.first.kind, 'interactive');

    await DebugUiAutomation.dispatchTap(
      Offset(avatarTargets.first.centerX, avatarTargets.first.centerY),
      holdDuration: Duration.zero,
    );
    await tester.pump();
    expect(avatarTapCount, 1);

    final inputTargets = DebugUiAutomation.findVisibleTargets(query: '搜索番剧');
    expect(inputTargets.any((target) => target.kind == 'input'), isTrue);

    final inputTarget = inputTargets.firstWhere((target) => target.kind == 'input');
    await DebugUiAutomation.dispatchTap(
      Offset(inputTarget.centerX, inputTarget.centerY),
      holdDuration: Duration.zero,
    );
    await tester.pump();

    expect(DebugUiAutomation.enterText('葬送的芙莉莲', submit: true), isTrue);
    await tester.pump();

    expect(controller.text, '葬送的芙莉莲');
    expect(submittedValue, '葬送的芙莉莲');
  });

  testWidgets('DebugUiAutomation filters out occluded background targets behind a dialog', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [DebugUiAutomation.routeTracker],
        home: Scaffold(
          body: Center(
            child: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  showDialog<void>(
                    context: context,
                    builder: (_) => const AlertDialog(
                      content: Text('弹窗前景目标'),
                    ),
                  );
                },
                child: const Text('底层按钮'),
              ),
            ),
          ),
        ),
      ),
    );

    expect(DebugUiAutomation.findVisibleTargets(query: '底层按钮'), isNotEmpty);
    expect(DebugUiAutomation.routeTracker.snapshot().length, 1);

    await tester.tap(find.text('底层按钮'));
    await tester.pumpAndSettle();

    expect(DebugUiAutomation.routeTracker.snapshot().length, 2);
    expect(DebugUiAutomation.findVisibleTargets(query: '底层按钮'), isEmpty);
    expect(DebugUiAutomation.findVisibleTargets(query: '弹窗前景目标').length, 1);
  });

  testWidgets('DebugUiAutomation dispatches drag gestures to scroll a list', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView.builder(
            controller: controller,
            itemCount: 40,
            itemBuilder: (_, index) => SizedBox(
              height: 60,
              child: Text('Item $index'),
            ),
          ),
        ),
      ),
    );

    expect(controller.offset, 0);

    await DebugUiAutomation.dispatchDrag(
      from: const Offset(200, 400),
      to: const Offset(200, 100),
      steps: 6,
      duration: Duration.zero,
    );
    await tester.pump();

    expect(controller.offset, greaterThan(150));
  });

  test('DebugUiAutomation.parseViewportRequest resolves portrait, landscape, and custom sizes', () {
    final portrait = DebugUiAutomation.parseViewportRequest({'preset': 'portrait'});
    expect(portrait, isNotNull);
    expect(portrait!.isReset, isFalse);
    expect(portrait.mode, 'portrait');
    expect(portrait.width, kDebugPortraitViewportSize.width);
    expect(portrait.height, kDebugPortraitViewportSize.height);

    final landscape = DebugUiAutomation.parseViewportRequest({'preset': 'landscape'});
    expect(landscape, isNotNull);
    expect(landscape!.isReset, isTrue);
    expect(landscape.mode, 'landscape');
    expect(landscape.width, isNull);
    expect(landscape.height, isNull);

    final reset = DebugUiAutomation.parseViewportRequest({'preset': 'reset'});
    expect(reset?.isReset, isTrue);

    final custom = DebugUiAutomation.parseViewportRequest({'width': '360', 'height': '800'});
    expect(custom, isNotNull);
    expect(custom!.isReset, isFalse);
    expect(custom.mode, 'custom');
    expect(custom.width, 360.0);
    expect(custom.height, 800.0);

    expect(DebugUiAutomation.parseViewportRequest({}), isNull);
    expect(DebugUiAutomation.parseViewportRequest({'preset': 'invalid'}), isNull);
  });
}
