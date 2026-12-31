
import 'dart:async';
import 'dart:io';

import 'package:bangu_lite/internal/bus_register_method.dart';
import 'package:bangu_lite/internal/event_bus.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/dialogs/new_update_dialog.dart';
import 'package:bangu_lite/widgets/dialogs/webview_verify_dialog.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:bangu_lite/widgets/views/index_shell.dart';
import 'package:ff_annotation_route_core/ff_annotation_route_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

@FFRoute(name: '/index')

class BangumiIndexPage extends StatefulWidget{
  const BangumiIndexPage({super.key});
  @override
  State<BangumiIndexPage> createState() => _BangumiIndexPageState();
}

class _BangumiIndexPageState extends State<BangumiIndexPage>{
  static final List<_BangumiIndexPageState> activeStates = [];

  final ValueNotifier<int> selectedPageIndexNotifier = ValueNotifier<int>(0);
  StreamSubscription<AppRouteEvent>? appRouteSubscription;
  StreamSubscription<String>? loginRouteSubscription;

  bool readyQuitFlag = false;

  @override
  void initState() {
    super.initState();
    activeStates.add(this);

    // 全局账号会话在首帧构建完成后初始化，避免在 build 阶段同步触发 AccountModel.notifyListeners()
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AccountModel>().initModel(
        onNeedWebViewVerify: (tokenUrl, requestBody) async {
          if (!mounted) return null;
          return showOAuthTokenVerifyDialog(
            context,
            tokenUrl: tokenUrl,
            requestBody: requestBody,
          );
        },
        onError: (message) {
          if (!mounted) return;
          showRequestSnackBar(
            backgroundColor: getCurrentThemeColor(context),
            message: message,
            requestStatus: false,
          );
        },
      );
    });

    appRouteSubscription = bus.onAppRoute((event) {
      if (!mounted || activeStates.isEmpty || activeStates.last != this) return;
      appRouteMethodListener(context, event.link, data: event.data);
    });

    loginRouteSubscription = bus.onLoginRoute((link) {
      if (!mounted || activeStates.isEmpty || activeStates.last != this) return;
      appLoginMethodListener(context, link);
    });

    cleanInstalledPackageCache(APPInformationRepository.version);

    if (context.read<IndexModel>().userConfig.isUpdateAlert != false) {
      checkAppUpdate();
    }
  }

  Future<void> checkAppUpdate() async {
    final latestRelease = await pullLatestRelease();

    if (!mounted || latestRelease == null || latestRelease.hasErrors) return;

    if (APPInformationRepository.version == latestRelease.tagName) return;

    await Future.delayed(const Duration(seconds: 3));

    if (!mounted) return;

    showRequestSnackBar(
      message: "检测到新版本",
      trailingWidget: TextButton(
        onPressed: () {
          if (!mounted) return;
          showUpdateDialog(context, latestRelease);
        },
        child: const Text('去更新', style: TextStyle(color: Colors.black)),
      ),
      backgroundColor: getCurrentThemeColor(context),
    );
  }

  @override
  void dispose() {
    activeStates.remove(this);
    appRouteSubscription?.cancel();
    loginRouteSubscription?.cancel();
    selectedPageIndexNotifier.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (_, _) async {

        if (Platform.isIOS) return;

        if (!readyQuitFlag) {
          readyQuitFlag = true;

          Future.delayed(const Duration(seconds: 3)).then((_) => readyQuitFlag = false);

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: getCurrentThemeColor(context),
              content: const ScalableText("再返回一次以退出", style: TextStyle(color: Colors.black)),
              duration: const Duration(seconds: 3),
            )
          );

        }

        else {
          await SystemChannels.platform.invokeMethod('SystemNavigator.pop');
        }

      },
      child: IndexShell(
        selectedPageIndexNotifier: selectedPageIndexNotifier,
      ),
    );

  }

}
