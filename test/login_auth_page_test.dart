@Tags(['auth', 'surf'])
library;

import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/catalogs/surf/bangumi_login_auth_page.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class TestIndexModel extends IndexModel {
  @override
  void initModel() {}
}

class StubAuthAccountModel extends AccountModel {
  int loginLaunchCount = 0;

  @override
  void loginWebAuth({
    Future<bool> Function(String url)? launchAuthUrl,
  }) {
    loginLaunchCount += 1;
    super.loginWebAuth(launchAuthUrl: (_) async => true);
  }
}

void main() {
  Widget buildTestApp(AccountModel accountModel) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<IndexModel>(create: (_) => TestIndexModel()),
        ChangeNotifierProvider<AccountModel>.value(value: accountModel),
      ],
      child: const MaterialApp(
        home: BangumiAuthPage(),
      ),
    );
  }

  testWidgets('BangumiAuthPage supports cancelling and restarting external OAuth login', (tester) async {
    final accountModel = StubAuthAccountModel();

    await tester.pumpWidget(buildTestApp(accountModel));
    expect(find.text('登入'), findsOneWidget);
    expect(find.text('取消等待'), findsNothing);

    await tester.tap(find.text('登入'));
    await tester.pump();

    expect(accountModel.accountLoginStatus, LoginStatus.logining);
    expect(accountModel.loginLaunchCount, 1);
    expect(find.text('正在等待外部浏览器验证'), findsOneWidget);
    expect(find.text('取消等待'), findsOneWidget);
    expect(find.text('重新开始'), findsOneWidget);

    await tester.tap(find.text('重新开始'));
    await tester.pump();

    expect(accountModel.accountLoginStatus, LoginStatus.logining);
    expect(accountModel.loginLaunchCount, 2);

    await tester.tap(find.text('取消等待'));
    await tester.pump();

    expect(accountModel.accountLoginStatus, LoginStatus.logout);
    expect(find.text('登入'), findsOneWidget);
    expect(find.text('取消等待'), findsNothing);
  });

  test('AccountModel.cancelLoginAuth does not clear already logged-in session', () {
    final accountModel = StubAuthAccountModel()
      ..accountLoginStatus = LoginStatus.logined;
    final int previousToken = accountModel.authSessionToken;

    accountModel.cancelLoginAuth();

    expect(accountModel.accountLoginStatus, LoginStatus.logined);
    expect(accountModel.authSessionToken, previousToken);
  });

  testWidgets('BangumiAuthPage returning to index reuses existing index route without duplicating it', (tester) async {
    final accountModel = StubAuthAccountModel()
      ..accountLoginStatus = LoginStatus.logined;
    int indexCreateCount = 0;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<IndexModel>(create: (_) => TestIndexModel()),
          ChangeNotifierProvider<AccountModel>.value(value: accountModel),
        ],
        child: MaterialApp(
          initialRoute: Routes.index,
          onGenerateInitialRoutes: (_) => [
            MaterialPageRoute<void>(
              settings: const RouteSettings(name: Routes.index),
              builder: (context) {
                indexCreateCount += 1;
                return Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pushNamed(context, Routes.loginAuth),
                      child: const Text('去登录页'),
                    ),
                  ),
                );
              },
            ),
          ],
          onGenerateRoute: (settings) {
            if (settings.name == Routes.loginAuth) {
              return MaterialPageRoute<void>(
                settings: settings,
                builder: (_) => const BangumiAuthPage(),
              );
            }
            if (settings.name == Routes.index) {
              return MaterialPageRoute<void>(
                settings: settings,
                builder: (_) {
                  indexCreateCount += 1;
                  return const Scaffold(body: Text('重复主页'));
                },
              );
            }
            return null;
          },
        ),
      ),
    );

    expect(indexCreateCount, 1);

    await tester.tap(find.text('去登录页'));
    await tester.pumpAndSettle();
    expect(find.text('返回主页'), findsOneWidget);

    await tester.ensureVisible(find.text('返回主页'));
    await tester.tap(find.text('返回主页'));
    await tester.pumpAndSettle();

    expect(find.text('去登录页'), findsOneWidget);
    expect(find.text('重复主页'), findsNothing);
    expect(indexCreateCount, 1);
  });

  testWidgets('BangumiAuthPage replaces route with index when launched as root page', (tester) async {
    final accountModel = StubAuthAccountModel()
      ..accountLoginStatus = LoginStatus.logined;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<IndexModel>(create: (_) => TestIndexModel()),
          ChangeNotifierProvider<AccountModel>.value(value: accountModel),
        ],
        child: MaterialApp(
          home: const BangumiAuthPage(),
          routes: {
            Routes.index: (_) => const Scaffold(body: Text('目标主页')),
          },
        ),
      ),
    );

    await tester.ensureVisible(find.text('返回主页'));
    await tester.tap(find.text('返回主页'));
    await tester.pumpAndSettle();

    expect(find.text('目标主页'), findsOneWidget);
  });
}
