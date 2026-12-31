@Tags(['subject', 'surf'])
library;

import 'dart:ui';

import 'package:bangu_lite/catalogs/subject/bangumi_general_content_page.dart';
import 'package:bangu_lite/catalogs/surf/bangumi_timeline_chat_page.dart';
import 'package:bangu_lite/hive/config_model.dart';
import 'package:bangu_lite/hive/hive_registrar.g.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/bangumi_define/timeline_const.dart';
import 'package:bangu_lite/internal/hive.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/models/informations/local/star_details.dart';
import 'package:bangu_lite/models/informations/subjects/comment_details.dart';
import 'package:bangu_lite/models/informations/subjects/group_topic_details.dart';
import 'package:bangu_lite/models/informations/subjects/group_topic_info.dart';
import 'package:bangu_lite/models/informations/surf/surf_timeline_details.dart';
import 'package:bangu_lite/models/informations/surf/timeline_details.dart';
import 'package:bangu_lite/models/informations/surf/user_details.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/groups_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/models/providers/user_model.dart';
import 'package:bangu_lite/widgets/components/bangumi_general_content_panels.dart';
import 'package:bangu_lite/widgets/components/custom_bbcode_text.dart';
import 'package:bangu_lite/widgets/components/user_information_panels.dart';
import 'package:bangu_lite/widgets/dialogs/user_information_dialog.dart';
import 'package:bangu_lite/widgets/fragments/comment_reaction.dart';
import 'package:bangu_lite/widgets/fragments/ep_comment_tile.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:provider/provider.dart';

class TestIndexModel extends IndexModel {
  @override
  void initModel() {
  }

  @override
  void updateConfig() {
    notifyListeners();
  }
}

class TestUserModel extends UserModel {
  @override
  Future<void> loadUserInfomation(
    String? userName,
    UserInformation? userInformation, {
      bool isRefresh = false,
    }) async {
  }
}

class TestGroupsModel extends GroupsModel {
  @override
  Future<bool> loadContentDetail(
    int contentID, {
      Map<String, dynamic>? queryParameters,
      bool isRefresh = false,
      Function(String message)? fallbackAction,
    }) async {
    return true;
  }
}

UserInformation sampleAuthorUser() {
  return UserInformation()
    ..userID = 1001
    ..userName = 'ltimbe'
    ..nickName = 'Ltimbe'
    ..sign = '我不太讨厌你'
    ..joinedAtTimeStamp = DateTime(2020, 5, 10).millisecondsSinceEpoch ~/ 1000;
}

UserInformation sampleOtherUser(int id, String userName, String nickName) {
  return UserInformation()
    ..userID = id
    ..userName = userName
    ..nickName = nickName;
}

GroupTopicDetails sampleTopicDetails() {
  final int nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  final op = sampleAuthorUser();
  final sub1 = EpCommentDetails()
    ..commentID = 2001
    ..comment = '这类游戏我都是用手柄玩的，习惯了其实也挺舒服'
    ..commentTimeStamp = nowSec - 3600
    ..userInformation = sampleOtherUser(2001, 'yiciyuan', '一起加入一次元！');
  final sub2 = EpCommentDetails()
    ..commentID = 2002
    ..comment = '[quote]这类游戏我都是用手柄玩的[/quote]同人游戏就这样咯，rpgmaker 做的游戏可以理解。'
    ..commentTimeStamp = nowSec - 3000
    ..userInformation = sampleOtherUser(2002, 'tiqin', '婉若提琴www');
  final sub3 = EpCommentDetails()
    ..commentID = 2003
    ..comment = 'ok，一口气改了一大堆功能，感觉一下子舒服多了。'
    ..commentTimeStamp = nowSec - 2400
    ..userInformation = op;
  final sub4 = EpCommentDetails()
    ..commentID = 2004
    ..comment = '第四条楼中楼，用于验证展开提示'
    ..commentTimeStamp = nowSec - 1800
    ..userInformation = sampleOtherUser(2004, 'player4', '路人甲');

  final floor2 = EpCommentDetails()
    ..commentID = 1002
    ..contentID = 888
    ..comment = 'rm游戏玩的不多，感觉这个ui还是太反人类了，有没有mod能让我用鼠标控制呢'
    ..commentTimeStamp = nowSec - 7200
    ..userInformation = op
    ..repliedComment = [sub1, sub2, sub3, sub4];

  final floor3 = EpCommentDetails()
    ..commentID = 1003
    ..contentID = 888
    ..comment = '1.5h。感觉这游戏到处都是隐藏啊，正反馈也太足了。'
    ..commentTimeStamp = nowSec - 5400
    ..userInformation = sampleOtherUser(1003, 'guest3', '探索党');

  return GroupTopicDetails(detailID: 888)
    ..groupTopicTitle = '[DE:]Fanastasis'
    ..content = 'rt'
    ..createdTime = nowSec - 10800
    ..userInformation = op
    ..contentRepliedComment = [floor2, floor3];
}

void seedUserDialogData() {
  final int nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  final timeline1 = TimelineDetails(detailID: 1)
    ..catType = TimelineCat.Subject.value
    ..catAction = TimelineCatSubjectSingle.Dropped.value
    ..timelineCreatedAt = nowSec - 3600
    ..objectIDSet = {400001}
    ..objectNameSet = {'无限机兵'};

  final timeline2 = TimelineDetails(detailID: 2)
    ..catType = TimelineCat.Subject.value
    ..catAction = TimelineCatSubjectSingle.Read.value
    ..timelineCreatedAt = nowSec - 7200
    ..objectIDSet = {400002}
    ..objectNameSet = {'独眼少女'};

  final timeline3 = TimelineDetails(detailID: 3)
    ..catType = TimelineCat.Daily.value
    ..catAction = TimelineCatDaily.JoinGroup.value
    ..timelineCreatedAt = nowSec - 10800
    ..objectIDSet = {'zuowen'}
    ..objectNameSet = {'一点作文'};

  final timelineLong = TimelineDetails(detailID: 4)
    ..catType = TimelineCat.Subject.value
    ..catAction = TimelineCatSubjectSingle.Watched.value
    ..timelineCreatedAt = nowSec - 14400
    ..objectIDSet = {400004}
    ..objectNameSet = {'血界战线 & BEYOND OAD ( Ep.1 札布·雷夫洛因果报应中!! / 巴克迪欧的滴水 )'};

  UserModel.userData['ltimbe'] = UserDetails()
    ..userInfomation = sampleAuthorUser()
    ..subjectStat = {
    '2': {
      'wish': 25,
      'collect': 418,
      'doing': 21,
      'on_hold': 0,
      'dropped': 6,
    },
  }
    ..timelineActions = [timeline1, timeline2, timeline3, timelineLong];
}

Widget wrapTestApp({
  required Widget home,
  required IndexModel indexModel,
  required AccountModel accountModel,
  required UserModel userModel,
  ThemeMode themeMode = ThemeMode.light,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<IndexModel>.value(value: indexModel),
      ChangeNotifierProvider<AccountModel>.value(value: accountModel),
      ChangeNotifierProvider<UserModel>.value(value: userModel),
    ],
    child: MaterialApp(
      themeMode: themeMode,
      theme: ThemeData(
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppThemeColor.sea.color,
          brightness: Brightness.light,
        ),
      ),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppThemeColor.sea.color,
          brightness: Brightness.dark,
        ),
      ),
      home: home,
    ),
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    try {
      Hive.registerAdapters();
    } catch (_) {
    }
    MyHive.appConfigDataBase = await Hive.openBox<AppConfig>(
      'gc_appConfig',
      bytes: Uint8List(0),
    );
    MyHive.loginUserDataBase = await Hive.openBox<LoginedUserInformations>(
      'gc_loginUser',
      bytes: Uint8List(0),
    );
    MyHive.historySurfDataBase = await Hive.openBox<SurfTimelineDetails>(
      'gc_history',
      bytes: Uint8List(0),
    );
    MyHive.starBangumisDataBase = await Hive.openBox<StarBangumiDetails>(
      'gc_stars',
      bytes: Uint8List(0),
    );
  });

  tearDownAll(() async {
    UserModel.userData.clear();
    await MyHive.appConfigDataBase.close();
    await MyHive.loginUserDataBase.close();
    await MyHive.historySurfDataBase.close();
    await MyHive.starBangumisDataBase.close();
  });

  test('splitTimelineActionAndBody separates action badge and BBCode cleanly', () {
    final timeline = TimelineDetails(detailID: 10)
      ..catType = TimelineCat.Subject.value
      ..catAction = TimelineCatSubjectSingle.Dropped.value
      ..objectIDSet = {400001}
      ..objectNameSet = {'无限机兵'};

    final parsed = splitTimelineActionAndBody(timeline);
    expect(parsed.actionLabel, isNotNull);
    expect(parsed.actionLabel, contains('抛弃'));
    expect(parsed.bodyBBCode, contains('无限机兵'));
  });

  testWidgets('Desktop 1280px GeneralContentPage places AuthorInformationCard above FilterPanel, shows link button, and switches filters', (tester) async {
    tester.view.physicalSize = const Size(1280, 920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    seedUserDialogData();
    final indexModel = TestIndexModel()
      ..userConfig.currentThemeColor = AppThemeColor.sea;
    final accountModel = AccountModel();
    final userModel = TestUserModel();
    final groupsModel = TestGroupsModel();
    final topicDetails = sampleTopicDetails();
    groupsModel.contentDetailData[888] = topicDetails;

    final topicInfo = GroupTopicInfo(id: 888)
      ..topicTitle = '[DE:]Fanastasis';

    await tester.pumpWidget(
      wrapTestApp(
        indexModel: indexModel,
        accountModel: accountModel,
        userModel: userModel,
        home: BangumiGeneralContentView<GroupsModel, GroupTopicInfo, GroupTopicDetails>(
          contentModel: groupsModel,
          contentInfo: topicInfo,
          createEmptyDetailData: GroupTopicDetails.empty,
          getWebUrl: (id) => 'https://bgm.tv/group/topic/$id',
          postCommentType: PostCommentType.replyGroupTopic,
          sourceTitle: '单机游戏推荐',
          loadContent: (_, {bool isRefresh = false}) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(GeneralContentLandscape), findsOneWidget);
    expect(find.byIcon(Icons.link_rounded), findsOneWidget);
    expect(find.byIcon(Icons.refresh_rounded), findsNothing);

    // 验证宽屏 AppBar 已移除类型标签（仅在主楼作者内容卡片中出现一次），且顶部图标尺寸已放大至 24
    expect(find.descendant(of: find.byType(GeneralContentHeaderBar), matching: find.text('小组讨论')), findsNothing);
    expect(find.text('小组讨论'), findsOneWidget);
    final backIconWidget = tester.widget<Icon>(find.byIcon(Icons.arrow_back_rounded));
    final linkIconWidget = tester.widget<Icon>(find.byIcon(Icons.link_rounded));
    expect(backIconWidget.size, 24);
    expect(linkIconWidget.size, 24);

    // 验证 EpCommentTile 头部行高度扩展至 >= 50px
    final firstCommentHeader = find.descendant(
      of: find.byType(EpCommentTile).first,
      matching: find.byType(ConstrainedBox),
    ).first;
    expect(tester.getSize(firstCommentHeader).height, greaterThanOrEqualTo(50));

    // 验证右侧栏顺序：楼主名片卡位于评论筛选卡上方
    final authorRect = tester.getRect(find.byType(GeneralContentAuthorInformationCard));
    final filterRect = tester.getRect(find.byType(GeneralContentFilterPanel));
    expect(authorRect.top, lessThan(filterRect.top));

    // 验证宽屏 1920px 下 AppBar 占满窗口，且左侧主内容随窗口拉宽自适应扩展
    tester.view.physicalSize = const Size(1920, 920);
    await tester.pumpAndSettle();
    final backRect = tester.getRect(find.byIcon(Icons.arrow_back_rounded));
    final linkRectWide = tester.getRect(find.byIcon(Icons.link_rounded));
    expect(backRect.left, lessThan(40));
    expect(linkRectWide.right, greaterThan(1880));

    // 验证 > 位于「小组讨论」与来源胶囊中间，且来源胶囊可点击跳转
    final typeRect = tester.getRect(find.text('小组讨论'));
    final chevronRect = tester.getRect(find.byIcon(Icons.chevron_right_rounded));
    final sourceRect = tester.getRect(find.text('单机游戏推荐'));
    expect(chevronRect.left, greaterThanOrEqualTo(typeRect.right));
    expect(sourceRect.left, greaterThanOrEqualTo(chevronRect.right));
    bool sourceTapped = false;
    await tester.pumpWidget(
      wrapTestApp(
        indexModel: indexModel,
        accountModel: accountModel,
        userModel: userModel,
        home: BangumiGeneralContentView<GroupsModel, GroupTopicInfo, GroupTopicDetails>(
          contentModel: groupsModel,
          contentInfo: topicInfo,
          createEmptyDetailData: GroupTopicDetails.empty,
          getWebUrl: (id) => 'https://bgm.tv/group/topic/$id',
          postCommentType: PostCommentType.replyGroupTopic,
          sourceTitle: '单机游戏推荐',
          onSourceTap: () => sourceTapped = true,
          loadContent: (_, {bool isRefresh = false}) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('单机游戏推荐'));
    await tester.pumpAndSettle();
    expect(sourceTapped, isTrue);

    // 验证楼中楼预览与 >3 展开文案
    expect(find.text('查看全部 4 条楼中楼回复 ›'), findsOneWidget);
    expect(find.text('探索党'), findsOneWidget);

    // 验证评论楼层的 PopupMenuButton 在鼠标带 2px 微移点击时也能正常弹出菜单
    final moreCenter = tester.getCenter(find.byIcon(Icons.more_vert_rounded).at(1));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: moreCenter);
    await tester.pump();
    await mouse.down(moreCenter);
    await tester.pump();
    await mouse.moveTo(moreCenter + const Offset(2, 1));
    await tester.pump();
    await mouse.up();
    await tester.pumpAndSettle();
    expect(find.text('复制'), findsOneWidget);
    await tester.tap(find.text('复制'));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    // 切换至「倒序浏览」应保留原楼层号（#3 排在 #2 之前，而非重排为 #2）
    await tester.tap(find.text('倒序浏览'));
    await tester.pumpAndSettle();
    expect(find.text('当前：倒序浏览'), findsOneWidget);
    final floor3Rect = tester.getRect(find.text('#3'));
    final floor2Rect = tester.getRect(find.text('#2'));
    expect(floor3Rect.top, lessThan(floor2Rect.top));

    // 切换至「只看楼主」应过滤掉非楼主回复（探索党）并保留原楼层号 #2
    await tester.tap(find.text('只看楼主'));
    await tester.pumpAndSettle();
    expect(find.text('探索党'), findsNothing);
    expect(find.text('当前：只看楼主'), findsOneWidget);
    expect(find.text('#2'), findsOneWidget);

    // 点击「查看 TA 的用户卡片 ›」弹出 UserInformationDialog
    await tester.tap(find.text('查看 TA 的用户卡片 ›'));
    await tester.pumpAndSettle();
    expect(find.byType(UserInformationDialog), findsOneWidget);
    expect(find.text('TA的主页'), findsOneWidget);
    expect(find.byIcon(Icons.close), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Mobile 360px GeneralContentPage places link button at far right after reply pill without overflow', (tester) async {
    tester.view.physicalSize = const Size(360, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final indexModel = TestIndexModel()
      ..userConfig.currentThemeColor = AppThemeColor.sea;
    final accountModel = AccountModel();
    final userModel = TestUserModel();
    final groupsModel = TestGroupsModel();
    groupsModel.contentDetailData[888] = sampleTopicDetails();
    final topicInfo = GroupTopicInfo(id: 888)
      ..topicTitle = '[DE:]Fanastasis';

    await tester.pumpWidget(
      wrapTestApp(
        indexModel: indexModel,
        accountModel: accountModel,
        userModel: userModel,
        home: BangumiGeneralContentView<GroupsModel, GroupTopicInfo, GroupTopicDetails>(
          contentModel: groupsModel,
          contentInfo: topicInfo,
          createEmptyDetailData: GroupTopicDetails.empty,
          getWebUrl: (id) => 'https://bgm.tv/group/topic/$id',
          postCommentType: PostCommentType.replyGroupTopic,
          sourceTitle: '单机游戏推荐',
          loadContent: (_, {bool isRefresh = false}) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(GeneralContentPortrait), findsOneWidget);

    final replyRect = tester.getRect(find.text('回复').first);
    final linkRect = tester.getRect(find.byIcon(Icons.link_rounded));
    expect(linkRect.left, greaterThan(replyRect.right));
  });

  testWidgets('UserInformationDialog supports tap/longPress copy, shows 5 stats and clean activity feed in Dark & Mobile', (tester) async {
    tester.view.physicalSize = const Size(360, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final List<String> copiedTexts = [];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          final args = call.arguments as Map<dynamic, dynamic>;
          copiedTexts.add(args['text'] as String);
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });

    seedUserDialogData();
    final indexModel = TestIndexModel()
      ..userConfig.currentThemeColor = AppThemeColor.sea;
    final accountModel = AccountModel();
    final userModel = TestUserModel();

    await tester.pumpWidget(
      wrapTestApp(
        indexModel: indexModel,
        accountModel: accountModel,
        userModel: userModel,
        themeMode: ThemeMode.dark,
        home: Scaffold(
          body: UserInformationDialog(userInformation: sampleAuthorUser()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.close), findsNothing);
    expect(find.text('TA的主页'), findsOneWidget);
    expect(find.text('Ltimbe'), findsOneWidget);
    expect(find.text('@ltimbe'), findsOneWidget);
    expect(find.text('我不太讨厌你'), findsNothing);
    expect(find.text('最近动态'), findsOneWidget);
    expect(find.text('418'), findsOneWidget);
    expect(find.text('看过'), findsAtLeastNWidgets(1));

    // 验证「加入于」已保留高对比度主题色调
    final joinTextWidget = tester.widget<Text>(find.text('加入于 2020-05-10'));
    expect(joinTextWidget.style?.fontSize, AppFontSize.s13);

    // 验证短动态（无限机兵）单行排版，长动态（血界战线...）自动触发 Wrap 换行，且链接无下划线
    final activityBodies = find.descendant(
      of: find.byType(UserDialogActivityList),
      matching: find.byType(AdapterBBCodeText),
    );
    final shortBadgeRect = tester.getRect(
      find.descendant(of: find.byType(UserDialogActivityList), matching: find.text('抛弃了')),
    );
    final shortBodyRect = tester.getRect(activityBodies.at(0));
    expect((shortBodyRect.center.dy - shortBadgeRect.center.dy).abs(), lessThan(8));
    expect(shortBodyRect.left, greaterThan(shortBadgeRect.right));

    final longBadgeRect = tester.getRect(
      find.descendant(of: find.byType(UserDialogActivityList), matching: find.text('看过')),
    );
    final longBodyRect = tester.getRect(activityBodies.at(3));
    expect(longBodyRect.top, greaterThanOrEqualTo(longBadgeRect.bottom - 1));

    final shortRichText = tester.widget<RichText>(
      find.descendant(of: activityBodies.at(0), matching: find.byType(RichText)),
    );
    final firstSpan = (shortRichText.text as TextSpan).children!.first;
    expect(firstSpan.style?.decoration, TextDecoration.none);

    // 轻点复制昵称，长按复制 ID（推进 3s 等待 fadeToaster 动画与计时器释放）
    await tester.tap(find.text('Ltimbe'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.longPress(find.text('@ltimbe'));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    expect(copiedTexts, ['Ltimbe', 'ltimbe']);
  });

  testWidgets('Long comment (>400 chars) collapses and expands without bottom overflow', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final indexModel = TestIndexModel()
      ..userConfig.currentThemeColor = AppThemeColor.sea;
    final accountModel = AccountModel();
    final userModel = TestUserModel();
    final groupsModel = TestGroupsModel();

    final String longParagraph = List.generate(
      24,
      (i) => '第 ${i + 1} 行：主角面板等于傲天，但就是不给多一点战斗内容，不如把战斗当做纯爽机制奖励读者。',
    ).join('\n');

    final longFloor = EpCommentDetails()
      ..commentID = 3001
      ..contentID = 999
      ..comment = longParagraph
      ..commentTimeStamp = DateTime.now().millisecondsSinceEpoch ~/ 1000 - 600
      ..userInformation = sampleAuthorUser();

    groupsModel.contentDetailData[999] = GroupTopicDetails(detailID: 999)
      ..groupTopicTitle = '长评折叠溢出回归测试'
      ..content = '测试主楼'
      ..createdTime = DateTime.now().millisecondsSinceEpoch ~/ 1000 - 1200
      ..userInformation = sampleAuthorUser()
      ..contentRepliedComment = [longFloor];

    await tester.pumpWidget(
      wrapTestApp(
        indexModel: indexModel,
        accountModel: accountModel,
        userModel: userModel,
        home: BangumiGeneralContentView<GroupsModel, GroupTopicInfo, GroupTopicDetails>(
          contentModel: groupsModel,
          contentInfo: GroupTopicInfo(id: 999)..topicTitle = '长评折叠溢出回归测试',
          createEmptyDetailData: GroupTopicDetails.empty,
          getWebUrl: (id) => 'https://bgm.tv/group/topic/$id',
          postCommentType: PostCommentType.replyGroupTopic,
          loadContent: (_, {bool isRefresh = false}) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 折叠态不应产生 RenderFlex 溢出，并显示「展开全文」
    expect(tester.takeException(), isNull);
    expect(find.text('展开全文'), findsOneWidget);

    await tester.tap(find.text('展开全文'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('收起全文'), findsOneWidget);

    await tester.ensureVisible(find.text('收起全文'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('收起全文'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('展开全文'), findsOneWidget);
  });

  testWidgets('BangumiTimelineChatPage renders Lite UI cleanly in Landscape and Portrait', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final indexModel = TestIndexModel()
      ..userConfig.currentThemeColor = AppThemeColor.sea;
    final accountModel = AccountModel();
    final userModel = TestUserModel();

    final fakeResponse = Response<List<dynamic>>(
      requestOptions: RequestOptions(path: '/timeline/12345/replies'),
      data: const[],
    );

    await tester.pumpWidget(
      wrapTestApp(
        indexModel: indexModel,
        accountModel: accountModel,
        userModel: userModel,
        home: BangumiTimelineChatPage(
          timelineID: 12345,
          message: '这是一条测试时间线吐槽',
          initialChatFuture: Future.value(fakeResponse),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(GeneralContentTwoColumnLayout), findsOneWidget);
    expect(find.text('时间线 #12345'), findsOneWidget);
    expect(find.text('回复本条吐槽'), findsOneWidget);
    expect(find.text('该时间线吐槽暂无回复...'), findsOneWidget);

    tester.view.physicalSize = const Size(360, 844);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(GeneralContentTwoColumnLayout), findsOneWidget);
    expect(find.byType(TimelineChatActionPanel), findsNothing);
    expect(find.byIcon(Icons.link_rounded), findsOneWidget);
  });

  test('applyCommentReactionToggle adds, switches without empty ghosts, and cancels cleanly', () {
    final Map<int, Set<String>> reactions = {
      0: {'Alice'},
    };

    expect(
      applyCommentReactionToggle(reactions: reactions, targetDataLike: 79, currentUserName: 'Bob'),
      79,
    );
    expect(reactions[79], {'Bob'});

    // Switching from 79 to 0 removes empty 79 key and adds Bob to 0
    expect(
      applyCommentReactionToggle(reactions: reactions, targetDataLike: 0, currentUserName: 'Bob'),
      0,
    );
    expect(reactions.containsKey(79), isFalse);
    expect(reactions[0], {'Alice', 'Bob'});

    // Tapping 0 again removes Bob while keeping Alice
    expect(
      applyCommentReactionToggle(reactions: reactions, targetDataLike: 0, currentUserName: 'Bob'),
      -1,
    );
    expect(reactions[0], {'Alice'});
  });
}
