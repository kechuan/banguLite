import 'package:bangu_lite/catalogs/about_page.dart';
import 'package:bangu_lite/catalogs/index/settings_page.dart';
import 'package:bangu_lite/catalogs/network_config_page.dart';
import 'package:bangu_lite/catalogs/surf/bangumi_notifications_page.dart';
import 'package:bangu_lite/hive/config_model.dart';
import 'package:bangu_lite/internal/bangumi_define/content_status_const.dart';
import 'package:bangu_lite/internal/bangumi_mirror.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/models/informations/surf/user_details.dart';
import 'package:bangu_lite/models/informations/surf/user_notification_details.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/lite_page_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class StubSettingsIndexModel extends IndexModel {
  @override
  void initModel() {}

  @override
  void updateConfig() {
    notifyListeners();
  }
}

UserNotification createSampleNotification({
  required int id,
  required NotificationType type,
  required bool unread,
  required int createdTime,
  String title = '测试话题',
  String nickname = '测试用户',
}) {
  return UserNotification(id: id)
    ..notificationType = type
    ..contentTitle = title
    ..sourceID = 100 + id
    ..relatedID = 200 + id
    ..createdTime = createdTime
    ..isUnRead = unread
    ..userInformation = (UserInformation()
      ..userID = id
      ..userName = 'user_$id'
      ..nickName = nickname);
}

void main() {
  group('Settings network status helpers', () {
    test('resolveSettingsNetworkBadges reflects direct, proxy, mirror, and dual states', tags: ['settings', 'network'], () {
      final directConfig = AppConfig()
        ..isProxyMode = false
        ..isMirrorMode = false;
      expect(resolveSettingsNetworkBadges(directConfig), [SettingsNetworkBadge.direct]);

      final proxyOnly = AppConfig()
        ..isProxyMode = true
        ..isMirrorMode = false;
      expect(resolveSettingsNetworkBadges(proxyOnly), [SettingsNetworkBadge.proxy]);

      final mirrorOnly = AppConfig()
        ..isProxyMode = false
        ..isMirrorMode = true;
      expect(resolveSettingsNetworkBadges(mirrorOnly), [SettingsNetworkBadge.mirror]);

      final bothEnabled = AppConfig()
        ..isProxyMode = true
        ..isMirrorMode = true;
      expect(
        resolveSettingsNetworkBadges(bothEnabled),
        [SettingsNetworkBadge.proxy, SettingsNetworkBadge.mirror],
      );
    });

    test('resolveProxyStatusText and resolveMirrorStatusText summarize current status cleanly', tags: ['settings', 'network'], () {
      final config = AppConfig()
        ..isProxyMode = true
        ..currentProxyAddress = '127.0.0.1:7890'
        ..isMirrorMode = true
        ..bangumiMirrorMode = 'bgm.lat';

      expect(resolveProxyStatusText(config), '127.0.0.1:7890');
      expect(resolveMirrorStatusText(config), 'bgm.lat');

      config
        ..isProxyMode = false
        ..isMirrorMode = false;

      expect(resolveProxyStatusText(config), '未开启');
      expect(resolveMirrorStatusText(config), '官方源');
    });
  });

  group('Settings, NetworkConfig, and About Lite UI', () {
    testWidgets('SettingsPage desktop switches sections in-place and shows 2-row status summary', tags: ['settings'], (tester) async {
      tester.view.physicalSize = const Size(1280, 880);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final indexModel = StubSettingsIndexModel();
      indexModel.userConfig
        ..currentThemeColor = AppThemeColor.sea
        ..isProxyMode = true
        ..currentProxyAddress = '127.0.0.1:7890'
        ..isMirrorMode = true
        ..bangumiMirrorMode = 'bgm.lat';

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
      expect(find.byType(SettingsLandscapeView), findsOneWidget);
      expect(find.text('常规设置'), findsOneWidget);
      expect(find.text('网络与镜像'), findsOneWidget);
      expect(find.text('关于 BanguLite'), findsOneWidget);
      expect(find.text('恢复默认'), findsOneWidget);

      // 主题色行不展示「海蓝」等颜色名胶囊
      expect(find.text('海蓝'), findsNothing);

      // 左侧底部状态摘要仅展示代理与镜像 2 项
      expect(find.text('代理状态'), findsOneWidget);
      expect(find.text('127.0.0.1:7890'), findsOneWidget);
      expect(find.text('镜像站状态'), findsOneWidget);
      expect(find.text('bgm.lat'), findsOneWidget);

      // 暗色模式下展示 OLED 纯黑开关
      expect(find.text('纯黑深色模式背景 (OLED 屏幕省电)'), findsOneWidget);

      // 切换到「关于 BanguLite」分栏
      await tester.tap(find.text('关于 BanguLite'));
      await tester.pumpAndSettle();

      expect(find.byType(AboutContent), findsOneWidget);
      expect(find.text(APPInformationRepository.author), findsOneWidget);
      expect(find.text('v${APPInformationRepository.version}'), findsNWidgets(2));
      expect(find.text('GitHub Issues'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SettingsPage mobile shows dual proxy/mirror badges and fits 360px single-row swatches', tags: ['settings'], (tester) async {
      tester.view.physicalSize = const Size(360, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final indexModel = StubSettingsIndexModel();
      indexModel.userConfig
        ..currentThemeColor = AppThemeColor.sea
        ..isProxyMode = true
        ..isMirrorMode = true;

      await tester.pumpWidget(
        ChangeNotifierProvider<IndexModel>.value(
          value: indexModel,
          child: MaterialApp(
            theme: ThemeData.light(),
            home: const SettingsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(SettingsPortraitView), findsOneWidget);
      expect(find.text('海蓝'), findsNothing);
      expect(find.byType(ThemeColorSwatchCircle), findsNWidgets(AppThemeColor.values.length));
      expect(find.byType(ThemeCustomColorCircle), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('关于 BanguLite'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.text('网络与关于'), findsNothing);
      expect(find.text('代理配置与连通性测试'), findsOneWidget);
      expect(find.text('关于 BanguLite'), findsOneWidget);
      expect(find.text('代理'), findsOneWidget);
      expect(find.text('镜像'), findsOneWidget);
      expect(find.text('直连'), findsNothing);

      final double networkHeight = tester.getSize(find.byType(NetworkConfigTile)).height;
      final double aboutHeight = tester.getSize(find.byType(AboutTile)).height;
      expect(networkHeight, greaterThanOrEqualTo(60));
      expect(networkHeight, greaterThan(aboutHeight));
      expect(tester.takeException(), isNull);
    });

    testWidgets('NetworkConfigPage mobile includes 发帖 Turnstile notice and AboutPage renders cleanly', tags: ['settings', 'network'], (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final indexModel = StubSettingsIndexModel();

      await tester.pumpWidget(
        ChangeNotifierProvider<IndexModel>.value(
          value: indexModel,
          child: MaterialApp(
            home: NetworkConfigPage(
              fetchMirrors: () async => const [
                BangumiMirrorOption(
                  name: 'bgm.lat',
                  baseDomain: 'bgm.lat',
                  mainHost: 'bgm.lat',
                  apiHost: 'api.bgm.lat',
                  nextHost: 'next.bgm.lat',
                  lainHost: 'lain.bgm.lat',
                  recommended: true,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.textContaining('发帖 Turnstile 验证仍走官方 next.bgm.tv'), findsOneWidget);

      await tester.pumpWidget(
        ChangeNotifierProvider<IndexModel>.value(
          value: indexModel,
          child: const MaterialApp(
            home: AboutPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('BanguLite, Lite to Surf Bangumi.'), findsOneWidget);
      expect(find.text('检查更新'), findsNWidgets(2));
    });
  });

  group('Notifications filter split and Lite UI', () {
    test('filterNotificationsByTab isolates friends from 全部 and 提及 and detects unread friend dot', tags: ['surf'], () {
      final groupReply = createSampleNotification(
        id: 1,
        type: NotificationType.groupTopicReply,
        unread: true,
        createdTime: 100,
        title: '小组贴',
      );
      final mentionNotice = createSampleNotification(
        id: 2,
        type: NotificationType.groupTopicCall,
        unread: false,
        createdTime: 200,
        title: '提及贴',
      );
      final friendReq = createSampleNotification(
        id: 3,
        type: NotificationType.requestFriend,
        unread: true,
        createdTime: 300,
        title: '',
      );
      final friendAccept = createSampleNotification(
        id: 4,
        type: NotificationType.acceptFriend,
        unread: false,
        createdTime: 150,
        title: '',
      );

      final allSource = [groupReply, mentionNotice, friendReq, friendAccept];

      expect(
        filterNotificationsByTab(allSource, NotificationFilterTab.all).map((e) => e.id),
        [2, 1],
      );
      expect(
        filterNotificationsByTab(allSource, NotificationFilterTab.mention).map((e) => e.id),
        [2],
      );
      expect(
        filterNotificationsByTab(allSource, NotificationFilterTab.friend).map((e) => e.id),
        [3, 4],
      );
      expect(hasUnreadFriendNotification(allSource), isTrue);
      expect(countUnreadNotificationsByTab(allSource), {
        NotificationFilterTab.all: 1,
        NotificationFilterTab.mention: 0,
        NotificationFilterTab.friend: 1,
      });

      friendReq.isUnRead = false;
      expect(hasUnreadFriendNotification(allSource), isFalse);
      expect(hasAnyUnreadNotification(allSource), isTrue);

      groupReply.isUnRead = false;
      expect(hasAnyUnreadNotification(allSource), isFalse);
    });

    testWidgets('BangumiNotificationsPage desktop splits messages vs friends and has clean header', tags: ['surf'], (tester) async {
      tester.view.physicalSize = const Size(1280, 880);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final indexModel = StubSettingsIndexModel();
      final accountModel = AccountModel()
        ..currentUserNotifications = {
          createSampleNotification(
            id: 10,
            type: NotificationType.groupTopicReply,
            unread: true,
            createdTime: 1700000100,
            title: '新番讨论帖',
            nickname: '小林',
          ),
          createSampleNotification(
            id: 11,
            type: NotificationType.subjectTopicCall,
            unread: false,
            createdTime: 1700000200,
            title: '番剧评分贴',
            nickname: '阿明',
          ),
          createSampleNotification(
            id: 12,
            type: NotificationType.requestFriend,
            unread: true,
            createdTime: 1700000300,
            nickname: '新朋友',
          ),
        };

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<IndexModel>.value(value: indexModel),
            ChangeNotifierProvider<AccountModel>.value(value: accountModel),
          ],
          child: MaterialApp(
            theme: ThemeData.light(),
            home: const BangumiNotificationsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(NotificationsLandscapeView), findsOneWidget);

      // 顶栏干净，不含操作按钮
      final header = tester.widget<LitePageHeaderBar>(find.byType(LitePageHeaderBar));
      expect(header.trailing, isNull);

      // 分类只有 全部 / 提及 / 好友，不含 未读
      expect(find.text('全部'), findsOneWidget);
      expect(find.text('提及'), findsOneWidget);
      expect(find.text('好友'), findsOneWidget);
      expect(find.text('未读'), findsNothing);

      // 桌面侧栏仅展示未读计数（提及只有 1 条已读消息，因此不展示数字徽章；全部仅 1 条未读，不显示总条数 2）
      final mentionRow = find.byWidgetPredicate(
        (widget) =>
          widget is NotificationsSidebarFilterRow &&
          widget.tab == NotificationFilterTab.mention,
      );
      expect(find.descendant(of: mentionRow, matching: find.text('0')), findsNothing);
      expect(find.descendant(of: mentionRow, matching: find.text('1')), findsNothing);

      final allRow = find.byWidgetPredicate(
        (widget) =>
          widget is NotificationsSidebarFilterRow &&
          widget.tab == NotificationFilterTab.all,
      );
      expect(find.descendant(of: allRow, matching: find.text('1')), findsOneWidget);
      expect(find.descendant(of: allRow, matching: find.text('2')), findsNothing);

      // 一键已读按钮不含勾选图标
      final markAllButton = find.byType(NotificationsMarkAllReadButton);
      expect(markAllButton, findsOneWidget);
      expect(find.descendant(of: markAllButton, matching: find.byType(Icon)), findsNothing);

      // 默认「全部」不展示好友请求的 同意/忽略 按钮（好友在 IndexedStack 的第 2 个 ListView 中）
      expect(find.byType(IndexedStack), findsOneWidget);
      expect(tester.widget<IndexedStack>(find.byType(IndexedStack)).index, 0);

      // 切换到「好友」后展示好友列表及 忽略/同意 按钮
      await tester.tap(find.text('好友'));
      await tester.pumpAndSettle();

      expect(tester.widget<IndexedStack>(find.byType(IndexedStack)).index, 1);
      expect(find.text('忽略'), findsOneWidget);
      expect(find.text('同意'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('BangumiNotificationsPage mobile aligns 一键已读 in filter row with tucked red dot', tags: ['surf'], (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final indexModel = StubSettingsIndexModel();
      final accountModel = AccountModel()
        ..currentUserNotifications = {
          createSampleNotification(
            id: 21,
            type: NotificationType.timelineReply,
            unread: true,
            createdTime: 1700000100,
            title: '吐槽',
            nickname: '小王',
          ),
          createSampleNotification(
            id: 22,
            type: NotificationType.requestFriend,
            unread: true,
            createdTime: 1700000200,
            nickname: '好友A',
          ),
        };

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<IndexModel>.value(value: indexModel),
            ChangeNotifierProvider<AccountModel>.value(value: accountModel),
          ],
          child: MaterialApp(
            theme: ThemeData.light(),
            home: const BangumiNotificationsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(NotificationsPortraitView), findsOneWidget);

      // 顶栏无操作按钮
      final header = tester.widget<LitePageHeaderBar>(find.byType(LitePageHeaderBar));
      expect(header.trailing, isNull);

      // 一键已读与分类胶囊处于同一水平行
      final double filterY = tester.getCenter(find.text('全部')).dy;
      final double markReadY = tester.getCenter(find.text('一键已读')).dy;
      expect((filterY - markReadY).abs(), lessThan(2.0));

      // 好友胶囊内存在红点
      final friendPill = tester.widget<NotificationsMobileFilterPill>(
        find.byWidgetPredicate(
          (widget) => widget is NotificationsMobileFilterPill && widget.label == '好友',
        ),
      );
      expect(friendPill.showRedDot, isTrue);

      // 切换到好友列表
      await tester.tap(find.text('好友'));
      await tester.pumpAndSettle();

      expect(tester.widget<IndexedStack>(find.byType(IndexedStack)).index, 1);
      expect(find.text('好友请求'), findsOneWidget);
      expect(find.text('忽略'), findsOneWidget);
      expect(find.text('同意'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
