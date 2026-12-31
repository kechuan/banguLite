@Tags(['index'])
library;

import 'dart:typed_data';

import 'package:bangu_lite/catalogs/index/bangumi_calendar_page.dart';
import 'package:bangu_lite/catalogs/index/bangumi_index_page.dart';
import 'package:bangu_lite/catalogs/index/bangumi_sort_page.dart';
import 'package:bangu_lite/catalogs/index/bangumi_star_page.dart';
import 'package:bangu_lite/hive/hive_registrar.g.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/hive.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/models/informations/local/star_details.dart';
import 'package:bangu_lite/models/informations/subjects/bangumi_details.dart';
import 'package:bangu_lite/models/informations/surf/surf_timeline_details.dart';
import 'package:bangu_lite/models/informations/surf/user_details.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/calendar_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/models/providers/timeline_flow_model.dart';
import 'package:bangu_lite/models/providers/user_model.dart';
import 'package:bangu_lite/widgets/components/index_navigation.dart';
import 'package:bangu_lite/widgets/components/search_filter.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:provider/provider.dart';

class _TestIndexModel extends IndexModel {
  @override
  void initModel() {}

  @override
  void updateConfig() {
    notifyListeners();
  }
}

BangumiDetails _sampleAnime(int id, String name, double score, int rank) {
  return BangumiDetails()
    ..id = id
    ..name = name
    ..informationList = {
      'air_date': '2026-10-05',
      'air_weekday': '星期一',
      'eps': 12,
      'alias': 'Original $name',
    }
    ..ratingList = {
      'total': 1200,
      'score': score,
      'rank': rank,
      'count': <String, int>{},
    }
    ..tagsList = {'奇幻': 100, '治愈': 80};
}

CalendarModel _populatedCalendarModel() {
  final model = CalendarModel()..loadingCalendarFuture = Future<void>.value();
  final samples = [
    _sampleAnime(1, '葬送的芙莉莲 第二季', 8.9, 14),
    _sampleAnime(2, '孤独摇滚！剧场版', 8.6, 28),
    _sampleAnime(3, '地。—关于地球的运动—', 8.5, 35),
    _sampleAnime(4, '药屋少女的呢喃 续篇', 8.4, 42),
  ];
  model.calendarBangumis['最热门'] = samples;
  for (final day in WeekDay.values) {
    model.calendarBangumis['星期${day.dayText}'] = samples;
  }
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

  Widget wrapWithProviders({
    required Widget child,
    required IndexModel indexModel,
    required CalendarModel calendarModel,
    AccountModel? accountModel,
    ThemeMode themeMode = ThemeMode.light,
  }) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<IndexModel>.value(value: indexModel),
        ChangeNotifierProvider<CalendarModel>.value(value: calendarModel),
        ChangeNotifierProvider<TimelineFlowModel>(create: (_) => TimelineFlowModel()),
        ChangeNotifierProvider<AccountModel>.value(
          value: accountModel ?? AccountModel(),
        ),
        ChangeNotifierProvider<UserModel>(create: (_) => UserModel()),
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

  testWidgets('Portrait 360px BangumiIndexPage uses icon-only search and switches all 3 tabs cleanly', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;

    final indexModel = _TestIndexModel()..userConfig.isUpdateAlert = false;
    final calendarModel = _populatedCalendarModel();
    final accountModel = AccountModel();
    AccountModel.loginedUserInformations = getDefaultLoginedUserInformations();
    await MyHive.starBangumisDataBase.put(
      1,
      StarBangumiDetails()
        ..bangumiID = 1
        ..name = '葬送的芙莉莲 第二季'
        ..airDate = '2026-10-05'
        ..joinDate = '2026-10-06'
        ..score = 8.9
        ..rank = 14
        ..eps = 12,
    );

    addTearDown(() async {
      await MyHive.starBangumisDataBase.clear();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      wrapWithProviders(
        indexModel: indexModel,
        calendarModel: calendarModel,
        accountModel: accountModel,
        child: const BangumiIndexPage(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(tester.takeException(), isNull);
    // Mobile top bar must NOT have a TextField
    expect(
      find.descendant(of: find.byType(IndexAppBar), matching: find.byType(TextField)),
      findsNothing,
    );
    expect(find.text('当前放送季度'), findsOneWidget);
    expect(find.text('Bangumi 广场'), findsOneWidget);
    expect(find.text('本季热番'), findsOneWidget);
    expect(find.text('每日放送'), findsOneWidget);
    expect(find.text('1200 votes'), findsWidgets);

    // 验证 Bangumi 广场入口顺序：时间线排第一位，其次为小组、热点话题
    final timelinePillRect = tester.getRect(find.text('时间线'));
    final groupPillRect = tester.getRect(find.text('小组'));
    final trendPillRect = tester.getRect(find.text('热点话题'));
    expect(timelinePillRect.left, lessThan(groupPillRect.left));
    expect(groupPillRect.left, lessThan(trendPillRect.left));

    // Expand weekday selector (located inside 每日放送 header)
    final weekdayBtn = find.byIcon(Icons.keyboard_arrow_down_rounded).first;
    await tester.tap(weekdayBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);

    // Switch to Sort tab via Floating Pill Dock
    await tester.tap(
      find.descendant(
        of: find.byType(IndexFloatingDock),
        matching: find.bySemanticsLabel('筛选'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(BangumiSortPage), findsOneWidget);
    expect(find.text('筛选条件'), findsOneWidget);
    expect(find.text('排名'), findsOneWidget);

    // Open sort PopupMenuButton on 360px narrow screen
    await tester.tap(find.text('排名'));
    await tester.pumpAndSettle();
    expect(find.text('收藏'), findsWidgets);
    expect(find.text('分数'), findsOneWidget);
    await tester.tap(find.text('分数'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Expand Searchfilter on 360px narrow screen — must fit with zero overflow
    await tester.tap(find.text('筛选条件'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(Searchfilter), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Switch to Star tab via Floating Pill Dock
    await tester.tap(
      find.descendant(
        of: find.byType(IndexFloatingDock),
        matching: find.bySemanticsLabel('收藏'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(BangumiStarPage), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('Landscape 1280px dark mode shows inline search, avatar menu, and wide layout cleanly', (tester) async {
    tester.view.physicalSize = const Size(1280, 820);
    tester.view.devicePixelRatio = 1.0;

    final indexModel = _TestIndexModel()
      ..userConfig.isUpdateAlert = false
      ..userConfig.themeMode = ThemeMode.dark;
    final calendarModel = _populatedCalendarModel();
    final accountModel = AccountModel()
      ..accountLoginStatus = LoginStatus.logined
      ..unreadNotifications = 2;
    AccountModel.loginedUserInformations = getDefaultLoginedUserInformations()
      ..userInformation = (UserInformation()
        ..nickName = 'kechuan'
        ..userID = 1001);

    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      AccountModel.loginedUserInformations = getDefaultLoginedUserInformations();
    });

    await tester.pumpWidget(
      wrapWithProviders(
        indexModel: indexModel,
        calendarModel: calendarModel,
        accountModel: accountModel,
        themeMode: ThemeMode.dark,
        child: const BangumiIndexPage(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(tester.takeException(), isNull);
    // Wide top bar has inline TextField search pill
    expect(
      find.descendant(of: find.byType(IndexAppBar), matching: find.byType(TextField)),
      findsOneWidget,
    );

    // Tap Avatar -> PopupMenu with 个人动态 / 消息通知 (badge 2) / 登出
    await tester.tap(find.bySemanticsLabel(RegExp('账户菜单')));
    await tester.pumpAndSettle();
    expect(find.text('个人动态'), findsOneWidget);
    expect(find.text('消息通知'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('登出'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Dismiss popup menu
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();

    // Check CalendarPage present
    expect(find.byType(BangumiCalendarPage), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  test('SortFilterQuery formats API filter and summary pills without corrupting January dates', () {
    const defaultQuery = SortFilterQuery(
      startYear: 2026,
      startMonth: 1,
      endYear: 2026,
      endMonth: 12,
    );
    expect(defaultQuery.airDateRange, ['>=2026-01-01', '<=2026-12-01']);
    expect(defaultQuery.rankRange, ['>=2', '<99999']);
    expect(defaultQuery.ratingRange, ['>=0.0', '<10.0']);
    expect(defaultQuery.summaryPills, ['2026-01 ~ 2026-12']);

    const customQuery = SortFilterQuery(
      startYear: 2024,
      startMonth: 1,
      endYear: 2025,
      endMonth: 1,
      minRank: 1,
      maxRank: 200,
      minScore: 7.5,
      maxScore: 9.5,
      tags: ['原创', '奇幻'],
    );
    expect(customQuery.toApiFilter(), {
      'rank': ['>=1', '<200'],
      'rating': ['>=7.5', '<9.5'],
      'air_date': ['>=2024-01-01', '<=2025-01-01'],
      'tag': ['原创', '奇幻'],
    });
    expect(customQuery.summaryPills, [
      '2024-01 ~ 2025-01',
      '排名 #1~200',
      '评分 7.5~9.5',
      '#原创',
      '#奇幻',
    ]);
  });

  testWidgets('Searchfilter falls back to current year when year field is cleared on submit', (tester) async {
    SortFilterQuery? submitted;
    final indexModel = _TestIndexModel();
    final calendarModel = _populatedCalendarModel();
    await tester.pumpWidget(
      wrapWithProviders(
        indexModel: indexModel,
        calendarModel: calendarModel,
        child: Scaffold(
          body: Searchfilter(
            onSubmit: (query) => submitted = query,
          ),
        ),
      ),
    );
    await tester.pump();

    final firstYearField = find.byType(TextField).first;
    await tester.enterText(firstYearField, '');
    await tester.tap(find.text('开始筛选'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));

    expect(submitted, isNotNull);
    expect(submitted!.startYear, DateTime.now().year);
    expect(submitted!.airDateRange.first, startsWith('>=${DateTime.now().year}-'));
  });

  testWidgets('BangumiCalendarPage hides current week dates when viewing a non-current season', (tester) async {
    tester.view.physicalSize = const Size(1280, 820);
    tester.view.devicePixelRatio = 1.0;

    final indexModel = _TestIndexModel()..userConfig.isUpdateAlert = false;
    final calendarModel = _populatedCalendarModel()
      ..selectedWeekDay = 3;

    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      wrapWithProviders(
        indexModel: indexModel,
        calendarModel: calendarModel,
        child: const BangumiCalendarPage(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final now = DateTime.now();
    final wednesdayDate = now.add(Duration(days: 3 - now.weekday));
    final expectedDateText = '${wednesdayDate.month}/${wednesdayDate.day}';

    // 当前季度：胶囊展示「星期三 · M/D」，展开选择器展示本周日期
    expect(find.text('星期三 · $expectedDateText'), findsOneWidget);
    await tester.tap(find.text('星期三 · $expectedDateText'));
    await tester.pumpAndSettle();
    expect(find.text(expectedDateText), findsOneWidget);

    // 切换到历史季度：胶囊仅展示「星期三」，展开选择器隐藏日期
    calendarModel.updateSeason(now.year - 1, SeasonType.summer);
    await tester.pumpAndSettle();

    expect(find.text('星期三'), findsOneWidget);
    expect(find.text('星期三 · $expectedDateText'), findsNothing);
    expect(find.text(expectedDateText), findsNothing);
    expect(find.text('三'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
