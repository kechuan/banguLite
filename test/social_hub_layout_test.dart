@Tags(['surf'])
library;

import 'dart:typed_data';

import 'package:bangu_lite/catalogs/surf/bangumi_groups_page.dart';
import 'package:bangu_lite/catalogs/surf/bangumi_surf_timeline_page.dart';
import 'package:bangu_lite/catalogs/surf/bangumi_trend_topic.dart';
import 'package:bangu_lite/hive/hive_registrar.g.dart';
import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/bangumi_define/content_status_const.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/hive.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/models/informations/local/star_details.dart';
import 'package:bangu_lite/models/informations/subjects/comment_details.dart';
import 'package:bangu_lite/models/informations/subjects/group_details.dart';
import 'package:bangu_lite/models/informations/surf/surf_timeline_details.dart';
import 'package:bangu_lite/models/informations/surf/user_details.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/models/providers/timeline_flow_model.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/fragments/cached_image_loader.dart';
import 'package:bangu_lite/widgets/fragments/refresh_indicator.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:provider/provider.dart';

class TestIndexModel extends IndexModel {
  @override
  void initModel() {}

  @override
  void updateConfig() {
    notifyListeners();
  }
}

class TestTimelineFlowModel extends TimelineFlowModel {
  @override
  Future<bool> loadSelectedTimeLineType(
    BangumiSurfTimelineType timelineType, {
    List<Map<String, dynamic>>? queryParameters,
    Function(String message)? fallbackAction,
  }) async {
    return true;
  }

  @override
  Future<bool> loadTrendTopicTimeline({
    Map<String, dynamic>? queryParameters,
    Function(String message)? fallbackAction,
  }) async {
    return true;
  }
}

SurfTimelineDetails samplePost({
  required int id,
  required BangumiSurfTimelineType type,
  required String title,
  required String author,
  required int replies,
  String? sourceTitle,
  dynamic sourceID,
  String? comment,
  int? rate,
}) {
  return SurfTimelineDetails(detailID: id)
    ..bangumiSurfTimelineType = type
    ..title = title
    ..sourceTitle = sourceTitle
    ..sourceID = sourceID
    ..replies = replies
    ..updatedAt = DateTime.now().millisecondsSinceEpoch ~/ 1000 - id * 3600
    ..commentDetails = (CommentDetails()
      ..comment = comment
      ..rate = rate
      ..userInformation = (UserInformation()
        ..userID = id
        ..userName = 'user_$id'
        ..nickName = author));
}

TestTimelineFlowModel populatedFlowModel() {
  final model = TestTimelineFlowModel();
  model.timelinesData.addAll([
    samplePost(
      id: 1,
      type: BangumiSurfTimelineType.group,
      title: '好多熟悉又陌生的班友',
      sourceTitle: '靠谱人生茶话会',
      sourceID: 'boring',
      author: 'Yushiro Yukina',
      replies: 10,
    ),
    samplePost(
      id: 2,
      type: BangumiSurfTimelineType.timeline,
      title: '看完了 葬送的芙莉莲 第二季 Ep.09',
      author: '北原春希',
      replies: 14,
      rate: 9,
      comment: '这一集的演出和配乐太顶了，节奏舒服到让人不想结束。',
    ),
    samplePost(
      id: 3,
      type: BangumiSurfTimelineType.group,
      title: 'GTA6已经出了，现在还有必要买GTA5吗',
      sourceTitle: '靠谱人生茶话会',
      sourceID: 'boring',
      author: 'Hoozy【已封禁】',
      replies: 20,
    ),
    samplePost(
      id: 4,
      type: BangumiSurfTimelineType.subject,
      title: '关于第 12 话结尾伏笔的个人考据',
      sourceTitle: '迷宫饭',
      sourceID: 400602,
      author: 'moret',
      replies: 33,
    ),
  ]);

  model.trendTimelinesData.addAll([
    samplePost(
      id: 101,
      type: BangumiSurfTimelineType.subject,
      title: '第 12 话神回讨论！分镜和原画简直拉满',
      sourceTitle: '葬送的芙莉莲 第二季',
      sourceID: 515759,
      author: '千早爱音',
      replies: 86,
    ),
    samplePost(
      id: 102,
      type: BangumiSurfTimelineType.subject,
      title: '原作党来说说这一话删减的细节与隐藏伏笔',
      sourceTitle: '迷宫饭',
      sourceID: 400602,
      author: '北原春希',
      replies: 128,
    ),
    samplePost(
      id: 103,
      type: BangumiSurfTimelineType.subject,
      title: '葬送的芙莉莲配乐分析帖',
      sourceTitle: '葬送的芙莉莲 第二季',
      sourceID: 515759,
      author: 'moret',
      replies: 39,
    ),
    samplePost(
      id: 104,
      type: BangumiSurfTimelineType.subject,
      title: '魔法使之夜剧场版 PV 讨论',
      sourceTitle: '魔法使之夜',
      sourceID: 363718,
      author: 'user_a',
      replies: 25,
    ),
    samplePost(
      id: 105,
      type: BangumiSurfTimelineType.subject,
      title: '魔法使之夜剧场版档期预测',
      sourceTitle: '魔法使之夜',
      sourceID: 363718,
      author: 'user_b',
      replies: 18,
    ),
    samplePost(
      id: 106,
      type: BangumiSurfTimelineType.subject,
      title: '魔法使之夜游戏通关感想',
      sourceTitle: '魔法使之夜',
      sourceID: 1792,
      author: 'user_c',
      replies: 12,
    ),
    samplePost(
      id: 107,
      type: BangumiSurfTimelineType.subject,
      title: '魔法使之夜重制版语音评测',
      sourceTitle: '魔法使之夜',
      sourceID: 1792,
      author: 'user_d',
      replies: 14,
    ),
  ]);
  model.trendSubjectTypes.addAll({
    515759: SubjectType.anime,
    400602: SubjectType.anime,
    363718: SubjectType.anime,
    1792: SubjectType.game,
  });

  return model;
}

void main() {
  setUpAll(() async {
    Hive.registerAdapters();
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
  });

  tearDownAll(() async {
    await MyHive.historySurfDataBase.close();
    await MyHive.starBangumisDataBase.close();
    await MyHive.loginUserDataBase.close();
  });

  Widget wrapPage({
    required Widget child,
    required TimelineFlowModel flowModel,
    AccountModel? accountModel,
    ThemeMode themeMode = ThemeMode.light,
  }) {
    final indexModel = TestIndexModel()
      ..userConfig.isUpdateAlert = false
      ..userConfig.themeMode = themeMode;

    return MultiProvider(
      providers: [
        ChangeNotifierProvider<IndexModel>.value(value: indexModel),
        ChangeNotifierProvider<TimelineFlowModel>.value(value: flowModel),
        ChangeNotifierProvider<AccountModel>.value(
          value: accountModel ?? AccountModel(),
        ),
      ],
      child: MaterialApp(
        scaffoldMessengerKey: scaffoldMessengerKey,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: AppThemeColor.sea.color),
        ),
        darkTheme: ThemeData.dark(),
        themeMode: themeMode,
        home: child,
      ),
    );
  }

  testWidgets('Timeline Desktop 1280px renders 1-1 right expandable filter and expands sub-options cleanly', (tester) async {
    tester.view.physicalSize = const Size(1280, 880);
    tester.view.devicePixelRatio = 1.0;

    final accountModel = AccountModel()..accountLoginStatus = LoginStatus.logined;
    AccountModel.loginedUserInformations =
      getDefaultLoginedUserInformations()..accessToken = 'test_token';
    final flowModel = populatedFlowModel();

    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      AccountModel.loginedUserInformations = getDefaultLoginedUserInformations();
    });

    await tester.pumpWidget(
      wrapPage(
        flowModel: flowModel,
        accountModel: accountModel,
        child: const BangumiTimelinePage(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(tester.takeException(), isNull);
    // AppBar has NO 发帖 button; 发帖 lives in the right sidebar below 筛选
    expect(
      find.descendant(of: find.byType(SocialHubAppBar), matching: find.text('发帖')),
      findsNothing,
    );
    expect(find.text('发帖'), findsOneWidget);
    expect(find.text('动态分类与筛选'), findsOneWidget);
    expect(find.text('Hoozy【已封禁】'), findsOneWidget);
    // Initially '全部' is selected -> sub-options are collapsed
    expect(find.text('我加入的'), findsNothing);
    expect(find.text('仅好友'), findsNothing);

    // Tap '小组' in right expandable filter -> expands sub-options
    await tester.tap(find.text('小组话题流'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.text('我加入的'), findsOneWidget);
    expect(find.text('我创立的'), findsOneWidget);
    expect(find.text('我回复过'), findsOneWidget);

    // Tap '时间线' -> collapses 小组 and expands 仅好友
    await tester.tap(find.text('班友动态与吐槽'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.text('我加入的'), findsNothing);
    expect(find.text('仅好友'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Timeline Portrait 360px renders compact filter bar and cards without overflow', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;

    final accountModel = AccountModel()..accountLoginStatus = LoginStatus.logined;
    AccountModel.loginedUserInformations =
      getDefaultLoginedUserInformations()..accessToken = 'test_token';
    final flowModel = populatedFlowModel();

    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      AccountModel.loginedUserInformations = getDefaultLoginedUserInformations();
    });

    await tester.pumpWidget(
      wrapPage(
        flowModel: flowModel,
        accountModel: accountModel,
        child: const BangumiTimelinePage(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(tester.takeException(), isNull);
    expect(find.text('动态分类与筛选'), findsNothing);
    expect(find.text('Hoozy【已封禁】'), findsOneWidget);
    expect(find.text('发帖'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('Groups Desktop 1280px starts in all-groups mode and supports selected-group banner', (tester) async {
    tester.view.physicalSize = const Size(1280, 880);
    tester.view.devicePixelRatio = 1.0;

    final accountModel = AccountModel()..accountLoginStatus = LoginStatus.logined;
    AccountModel.loginedUserInformations =
      getDefaultLoginedUserInformations()..accessToken = 'test_token';
    final flowModel = populatedFlowModel();

    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      AccountModel.loginedUserInformations = getDefaultLoginedUserInformations();
    });

    // Initial state: no group selected
    await tester.pumpWidget(
      wrapPage(
        flowModel: flowModel,
        accountModel: accountModel,
        child: const BangumiGroupsPage(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(tester.takeException(), isNull);
    expect(find.text('选择小组'), findsOneWidget);
    expect(find.text('未选定小组'), findsOneWidget);
    expect(find.byIcon(Icons.home_rounded), findsNothing);
    expect(find.text('在此发帖'), findsNothing);

    // Tap group source chip inside all-groups feed -> switches in-place without Navigator.push,
    // triggers visible TextIndicator refresh, and omits avatar when groupAvatar is null
    await tester.tap(find.text('靠谱人生茶话会').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    expect(tester.takeException(), isNull);
    expect(find.byType(TextIndicator), findsAtLeastNWidgets(1));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(BangumiGroupsPage), findsOneWidget);
    expect(Navigator.of(tester.element(find.byType(BangumiGroupsPage))).canPop(), isFalse);
    expect(find.text('靠谱人生茶话会'), findsOneWidget);
    expect(find.byIcon(Icons.home_rounded), findsOneWidget);
    expect(find.text('在此发帖'), findsOneWidget);
    expect(find.byType(CachedImageLoader), findsNothing);

    // Tap Home icon -> returns cleanly to all-groups state
    await tester.tap(find.byIcon(Icons.home_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.takeException(), isNull);
    expect(find.text('未选定小组'), findsOneWidget);
    expect(find.byIcon(Icons.home_rounded), findsNothing);

    // Selected-group state via route argument without avatar also omits CachedImageLoader
    final group = GroupInfo(id: 1)
      ..groupName = 'boring'
      ..groupTitle = '靠谱人生茶话会'
      ..membersCount = 12480;

    await tester.pumpWidget(
      wrapPage(
        flowModel: flowModel,
        accountModel: accountModel,
        child: BangumiGroupsPage(selectedGroupInfo: group),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(tester.takeException(), isNull);
    expect(find.text('靠谱人生茶话会'), findsOneWidget);
    expect(find.byType(CachedImageLoader), findsNothing);
    expect(find.byIcon(Icons.home_rounded), findsOneWidget);
    expect(find.text('在此发帖'), findsOneWidget);

    // Tap Home icon in sidebar header -> returns to all-groups state
    await tester.tap(find.byIcon(Icons.home_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.takeException(), isNull);
    expect(find.text('未选定小组'), findsOneWidget);
    expect(find.byIcon(Icons.home_rounded), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Groups Portrait 360px expands group picker and displays all-groups toggle cleanly', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;

    final accountModel = AccountModel()..accountLoginStatus = LoginStatus.logined;
    AccountModel.loginedUserInformations =
      getDefaultLoginedUserInformations()..accessToken = 'test_token';
    final flowModel = populatedFlowModel();

    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      AccountModel.loginedUserInformations = getDefaultLoginedUserInformations();
    });

    await tester.pumpWidget(
      wrapPage(
        flowModel: flowModel,
        accountModel: accountModel,
        child: const BangumiGroupsPage(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(tester.takeException(), isNull);
    expect(find.text('全部小组动态'), findsOneWidget);
    expect(find.text('切换'), findsOneWidget);
    expect(find.byIcon(Icons.home_rounded), findsNothing);

    await tester.tap(find.text('切换'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.takeException(), isNull);
    expect(find.text('全部小组动态（不限小组）'), findsNothing);
    expect(find.text('热门'), findsOneWidget);
    expect(find.text('我加入的'), findsOneWidget);
    expect(find.text('我创立的'), findsOneWidget);

    // Selected group on mobile shows leading Home icon -> tap returns to all-groups
    final group = GroupInfo(id: 1)
      ..groupName = 'boring'
      ..groupTitle = '补旧番'
      ..membersCount = 16679;

    await tester.pumpWidget(
      wrapPage(
        flowModel: flowModel,
        accountModel: accountModel,
        child: BangumiGroupsPage(selectedGroupInfo: group),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(tester.takeException(), isNull);
    expect(find.text('补旧番'), findsOneWidget);
    expect(find.byIcon(Icons.home_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.home_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.takeException(), isNull);
    expect(find.text('全部小组动态'), findsOneWidget);
    expect(find.byIcon(Icons.home_rounded), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('TrendTopic Desktop 1280px Dark & Mobile 360px show ranked feed and subject-only aggregation', (tester) async {
    tester.view.physicalSize = const Size(1280, 880);
    tester.view.devicePixelRatio = 1.0;

    final flowModel = populatedFlowModel();

    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      wrapPage(
        flowModel: flowModel,
        themeMode: ThemeMode.dark,
        child: const BangumiTrendTopic(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(tester.takeException(), isNull);
    expect(find.text('热议番剧聚合'), findsOneWidget);
    // 仅保留 >= 2 帖的条目，过滤掉仅 1 帖的条目
    expect(find.text('2 帖'), findsNWidgets(3));
    expect(find.text('1 帖'), findsNothing);
    // 同名不同条目类型通过分类徽章区分（动画 vs 游戏）
    expect(find.text('动画'), findsNWidgets(2));
    expect(find.text('游戏'), findsOneWidget);

    // Switch sort mode
    await tester.tap(find.text('按回复数'));
    await tester.pump();
    expect(tester.takeException(), isNull);

    // Compact 360px check
    tester.view.physicalSize = const Size(360, 780);
    await tester.pumpWidget(
      wrapPage(
        flowModel: flowModel,
        child: const BangumiTrendTopic(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.takeException(), isNull);
    expect(find.text('热议番剧聚合'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('Logged-out state disables login-only tabs in Groups and sub-filters in Timeline', (tester) async {
    tester.view.physicalSize = const Size(1280, 880);
    tester.view.devicePixelRatio = 1.0;

    AccountModel.loginedUserInformations = getDefaultLoginedUserInformations();
    final loggedOutAccount = AccountModel();
    final flowModel = populatedFlowModel();

    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      AccountModel.loginedUserInformations = getDefaultLoginedUserInformations();
    });

    // Groups: 我加入的 / 我创立的 应为 disabled (onTap == null)
    await tester.pumpWidget(
      wrapPage(
        flowModel: flowModel,
        accountModel: loggedOutAccount,
        child: const BangumiGroupsPage(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(tester.takeException(), isNull);
    final InkWell hotTabInk = tester.widget<InkWell>(
      find.ancestor(of: find.text('热门'), matching: find.byType(InkWell)).first,
    );
    final InkWell joinedTabInk = tester.widget<InkWell>(
      find.ancestor(of: find.text('我加入的'), matching: find.byType(InkWell)).first,
    );
    final InkWell createdTabInk = tester.widget<InkWell>(
      find.ancestor(of: find.text('我创立的'), matching: find.byType(InkWell)).first,
    );
    expect(hotTabInk.onTap, isNotNull);
    expect(joinedTabInk.onTap, isNull);
    expect(createdTabInk.onTap, isNull);

    // Timeline: 展开 小组 与 时间线 时，需要登录的子范围同样应为 disabled
    await tester.pumpWidget(
      wrapPage(
        flowModel: flowModel,
        accountModel: loggedOutAccount,
        child: const BangumiTimelinePage(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.tap(find.text('小组话题流'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final InkWell timelineJoinedInk = tester.widget<InkWell>(
      find.ancestor(of: find.text('我加入的'), matching: find.byType(InkWell)).first,
    );
    expect(timelineJoinedInk.onTap, isNull);

    await tester.tap(find.text('班友动态与吐槽'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final InkWell friendsInk = tester.widget<InkWell>(
      find.ancestor(of: find.text('仅好友'), matching: find.byType(InkWell)).first,
    );
    expect(friendsInk.onTap, isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
