import 'dart:io';

import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/internal/bangumi_mirror.dart';
import 'package:bangu_lite/internal/debug_ui_automation.dart';
import 'package:bangu_lite/internal/hive.dart';
import 'package:bangu_lite/internal/lifecycle.dart';
import 'package:bangu_lite/internal/platforms/register_windows_applink.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/calendar_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/models/providers/timeline_flow_model.dart';
import 'package:bangu_lite/models/providers/user_model.dart';
import 'package:bangu_lite/models/providers/webview_model.dart';
import 'package:bangu_lite/routes/bangu_lite_route.dart';
import 'package:bangu_lite/routes/ios_swipe_back_route.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:ff_annotation_route_library/ff_annotation_route_library.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';


void main() async {

  if (kReleaseMode) {
    debugPrint = (String? message, {int? wrapWidth})  {};
  }

  // path_provider 初始化需要
  WidgetsFlutterBinding.ensureInitialized();

  if (kDebugMode) {
    DebugUiAutomation.registerExtensions();
  }

  await listenAPPLink();

  await MyHive.init();

  final savedAppConfig = MyHive.appConfigDataBase.get('currentTheme');

  BangumiHostConfig.applyConfig(
    isMirrorMode: savedAppConfig?.isMirrorMode,
    mirrorMode: savedAppConfig?.bangumiMirrorMode,
    customDomain: savedAppConfig?.customMirrorDomain,
  );

  //兼容性调整 只要不明确为false 即可采用 即使是空的也是默认DIRECT
  HttpApiClient.init(
    storageProxyAddress:
    savedAppConfig?.isProxyMode != false
      ? savedAppConfig?.currentProxyAddress ?? ''
      : ''
  );

  if (Platform.isAndroid) {
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.edgeToEdge,  // 使用 edgeToEdge 模式
    );

    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
      ),
    );
  }

  runApp(const MainApp());

}

class MainApp extends StatelessWidget {
  const MainApp({
    super.key
  });

  @override
  Widget build(BuildContext context) {

    return MultiProvider(
      providers: [
        ChangeNotifierProvider<IndexModel>(create: (_) => IndexModel()),
        ChangeNotifierProvider<CalendarModel>(create: (_) => CalendarModel()),
        ChangeNotifierProvider<TimelineFlowModel>(create: (_) => TimelineFlowModel()),
        ChangeNotifierProvider<AccountModel>(create: (_) => AccountModel()),
        ChangeNotifierProvider<UserModel>(create: (_) => UserModel()),
        ChangeNotifierProvider<WebViewModel>(create: (_) => WebViewModel()),
      ],

      child: Selector<IndexModel, (Color, ThemeMode?, bool?)>(
        selector: (_, indexModel) {
          final color = 
            (
            indexModel.userConfig.isSelectedCustomColor == true &&
              indexModel.userConfig.customColor != null
            ) ? 
            indexModel.userConfig.customColor! : 
            (indexModel.userConfig.currentThemeColor ?? AppThemeColor.ruby).color;

          return (
            color,
            indexModel.userConfig.themeMode,
            indexModel.userConfig.isPureDarkMode,
          );
        },

        builder: (_, currentRecord, child) {
          return MaterialApp(

            scaffoldMessengerKey: scaffoldMessengerKey,

            // 规避 Flutter 3.47 Windows 端 AccessibilityBridge (flutter/flutter#193715/#195144)
            // 在后台 UIA 轮询与高频动画/路由切换并发时触发 flutter_windows.dll 0xc0000005 闪退
            builder: 
            Platform.isWindows ? 
            (_, child) => ExcludeSemantics(child: child ?? const SizedBox.shrink()) : 
            null
            ,

            //debugShowCheckedModeBanner: false,
            theme: ThemeData(
              colorScheme: ColorScheme.fromSeed(seedColor: currentRecord.$1),
              fontFamilyFallback: convertSystemFontFamily(),
            ),
            darkTheme: ThemeData(
              brightness: Brightness.dark,
              fontFamilyFallback: convertSystemFontFamily(),
              //colorScheme: ColorScheme.fromSeed(seedColor: currentRecord.$1),

              /// 比用 dividerColor: Colors.grey 好
              expansionTileTheme: const ExpansionTileThemeData(
                shape: Border.symmetric(
                  horizontal: BorderSide(color: Colors.grey),
                ),
              ),

              scaffoldBackgroundColor: getDarkSurfaceColorByMode(currentRecord.$3),

              colorScheme: ColorScheme.dark(
                primary: currentRecord.$1,
                onPrimary: Colors.white, //unSelected颜色
                secondary: currentRecord.$1.withValues(alpha: 0.8), // Selected 底色颜色(Button 一类)
                onSecondary: currentRecord.$1, //onSelected 的内部颜色(内部Widget/Text 一类)

                outline: Colors.white,

                //主要目的给 dividerColor 使用 
                outlineVariant: Colors.grey
              )
            ),
            themeMode: currentRecord.$2,

            initialRoute: Routes.index,
            onGenerateInitialRoutes: (String initialRouteName) {
              final String resolvedInitialRoute =
                (
                  initialRouteName.isEmpty ||
                  initialRouteName == Navigator.defaultRouteName ||
                  initialRouteName.contains('bgm_login') ||
                  initialRouteName.contains('turnstile')
                ) ?
                Routes.index :
                initialRouteName;

              return [
                buildPlatformAppRoute(RouteSettings(name: resolvedInitialRoute)),
              ];
            },
            navigatorObservers: [
              Lifecycle.lifecycleRouteObserver,
              if (kDebugMode) DebugUiAutomation.routeTracker,
            ],
            onGenerateRoute: (RouteSettings settings) {

              // 深链接auth访问时 跳过默认路由匹配，直接跳转到目标页面
              if (
              settings.name?.contains("bgm_login") == true ||
                settings.name?.contains("turnstile") == true
              ) {
                return null;
              }

              return buildPlatformAppRoute(settings);
            }

          );
        }

      ),
    );
  }
}

Route<dynamic> buildPlatformAppRoute(RouteSettings settings) {
  if (Platform.isIOS) {
    final FFRouteSettings routeSettings = getRouteSettings(
      name: settings.name ?? Routes.index,
      arguments:
        settings.arguments is Map<String, dynamic> ?
        settings.arguments as Map<String, dynamic> :
        null,
    );

    final bool enableFullScreenBack = routeSettings.name != Routes.photoView;

    return IosSwipeBackPageRoute<dynamic>(
      settings: routeSettings,
      enableFullScreenBackGesture: enableFullScreenBack,
      builder: (_) => routeSettings.builder(),
    );
  }

  return onGenerateRoute(
    settings: settings,
    getRouteSettings: getRouteSettings,
  );
}
