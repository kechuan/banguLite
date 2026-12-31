import 'dart:async';

import 'package:bangu_lite/internal/hive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

class WebViewModel extends ChangeNotifier {
  WebViewModel() {
    initFuture = initModel();
  }

  WebViewEnvironment? webViewEnvironment;
  Future<WebViewEnvironment?>? initFuture;

  /// 确保 Windows 端共享的 `WebViewEnvironment` 初始化完成后再挂载 `InAppWebView`，
  /// 避免首次弹出验证框时因异步初始化未就绪而退回临时 profile 导致 Cookie 不持久。
  Future<WebViewEnvironment?> ensureEnvironmentReady() {
    return initFuture ??= initModel();
  }

  Future<WebViewEnvironment?> initModel() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
      final availableVersion = await WebViewEnvironment.getAvailableVersion();
      assert(
        availableVersion != null,
        'Failed to find an installed WebView2 Runtime or non-stable Microsoft Edge installation.',
      );

      webViewEnvironment ??= await WebViewEnvironment.create(
        settings: WebViewEnvironmentSettings(userDataFolder: MyHive.filesDir.path),
      );
      notifyListeners();
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      await InAppWebViewController.setWebContentsDebuggingEnabled(kDebugMode);
    }

    return webViewEnvironment;
  }
}
