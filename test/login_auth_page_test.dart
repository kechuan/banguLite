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
}
