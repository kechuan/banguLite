import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:bangu_lite/internal/bangumi_mirror.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/models/providers/webview_model.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:provider/provider.dart';

enum WebViewVerifyMode {
  oauthToken,
  turnstile,
}

/// 根据目标验证 URL 与当前镜像状态生成弹窗标题：
/// - 命中镜像站域名时展示「来自镜像站 $currentMirrorSite 的验证」
/// - 命中官方域名时展示「来自 $host 的验证」
String buildVerifyDialogTitle(
  String targetUrl, {
  bool? isUsingMirror,
  String? activeMirrorSite,
}) {
  final String host = Uri.tryParse(targetUrl)?.host.toLowerCase() ?? '';
  final bool mirrorEnabled = isUsingMirror ?? BangumiHostConfig.isUsingMirror;
  final String mirrorSite = (
    activeMirrorSite ??
    BangumiHostConfig.activeMirror?.name ??
    BangumiHostConfig.activeMirror?.mainHost ??
    ''
  ).trim();

  final bool isOfficialHost =
    host == 'bgm.tv' ||
    host == 'bangumi.tv' ||
    host == 'chii.in' ||
    host == 'api.bgm.tv' ||
    host == 'next.bgm.tv' ||
    host == 'lain.bgm.tv';

  if (mirrorEnabled && !isOfficialHost) {
    final String displayMirror = mirrorSite.isNotEmpty ? mirrorSite : host;
    return '来自镜像站 $displayMirror 的验证';
  }

  final String displayHost = host.isNotEmpty ? host : '官方站点';
  return '来自 $displayHost 的验证';
}

/// 从 Turnstile 回调链接中提取 token 参数
String? extractTurnstileTokenFromUrl(String? rawUrl) {
  if (rawUrl == null || rawUrl.isEmpty) return null;

  final String? token = Uri.tryParse(rawUrl)?.queryParameters['token']?.trim();
  if (token == null || token.isEmpty) return null;

  return token;
}

/// 弹出小窗口 WebView 完成站点 OAuth 验证，拿到官方 JSON 后自动关闭并返回数据
Future<Map<String, dynamic>?> showOAuthTokenVerifyDialog(
  BuildContext context, {
  required String tokenUrl,
  required Map<String, dynamic> requestBody,
}) {
  return showDialog<Map<String, dynamic>>(
    context: context,
    barrierDismissible: true,
    builder: (_) => WebViewVerifyDialog(
      mode: WebViewVerifyMode.oauthToken,
      targetUrl: tokenUrl,
      requestBody: requestBody,
    ),
  );
}

/// 弹出小窗口 WebView 完成发帖/回帖 Turnstile 验证，拿到 token 后自动关闭并返回
Future<String?> showTurnstileVerifyDialog(
  BuildContext context, {
  String? verifyUrl,
}) {
  return showDialog<String>(
    context: context,
    barrierDismissible: true,
    builder: (_) => WebViewVerifyDialog(
      mode: WebViewVerifyMode.turnstile,
      targetUrl: verifyUrl ?? BangumiWebUrls.turnstileAuth(),
    ),
  );
}

class const WebViewVerifyDialog({
  super.key,
  required final WebViewVerifyMode mode,
  required final String targetUrl,
  final Map<String, dynamic>? requestBody,
  final String? entryUrl,
}) extends StatefulWidget {
  @override
  State<WebViewVerifyDialog> createState() => _WebViewVerifyDialogState();
}

class _WebViewVerifyDialogState extends State<WebViewVerifyDialog> {
  static const String fetchTokenScript = '''
const response = await fetch(tokenUrl, {
  method: 'POST',
  credentials: 'include',
  headers: {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  },
  body: bodyJson,
});
const contentType = response.headers.get('content-type') || '';
const bodyText = await response.text();
return {
  status: response.status,
  contentType: contentType,
  body: bodyText,
};
''';

  static const String readTurnstileDomScript = '''
(function() {
  var inputElement = document.getElementsByName('cf-turnstile-response')[0];
  if (inputElement && inputElement.value) {
    return inputElement.value;
  }
  return null;
})();
''';

  final ValueNotifier<double> progressNotifier = ValueNotifier(0.0);
  final ValueNotifier<bool> isFetchingNotifier = ValueNotifier(false);
  late final ValueNotifier<String> statusMessageNotifier;

  InAppWebViewController? pageController;
  bool hasCompleted = false;

  late final Uri targetUri;
  late final String initialLoadUrl;
  late final String dialogTitle;

  @override
  void initState() {
    super.initState();

    targetUri = Uri.parse(widget.targetUrl);
    dialogTitle = buildVerifyDialogTitle(widget.targetUrl);

    if (widget.mode == WebViewVerifyMode.oauthToken) {
      initialLoadUrl = widget.entryUrl ??
        targetUri.replace(path: '/', query: null, fragment: null).toString();
      statusMessageNotifier = ValueNotifier(
        '请完成下方站点验证，通过后将自动关闭并返回登录令牌',
      );
    }

    else {
      initialLoadUrl = widget.entryUrl ?? widget.targetUrl;
      statusMessageNotifier = ValueNotifier(
        '请完成下方发帖验证，通过后将自动关闭',
      );
    }
  }

  @override
  void dispose() {
    progressNotifier.dispose();
    statusMessageNotifier.dispose();
    isFetchingNotifier.dispose();
    super.dispose();
  }

  void completeVerification(dynamic result) {
    if (hasCompleted || !mounted) return;

    hasCompleted = true;
    Navigator.of(context).pop(result);
  }

  Future<void> tryReadTurnstileFromDom(InAppWebViewController controller) async {
    if (hasCompleted || !mounted) return;

    try {
      final dynamic rawToken = await controller.evaluateJavascript(
        source: readTurnstileDomScript,
      );

      if (rawToken is String && rawToken.trim().isNotEmpty && rawToken != 'null') {
        completeVerification(rawToken.trim());
      }
    }

    catch (e) {
      debugPrint('[WebViewVerifyDialog] readTurnstileDom error: $e');
    }
  }

  Future<void> tryFetchOAuthToken({bool isManualTrigger = false}) async {
    final controller = pageController;
    final requestBody = widget.requestBody;

    if (
      controller == null ||
      requestBody == null ||
      hasCompleted ||
      isFetchingNotifier.value ||
      !mounted
    ) {
      return;
    }

    isFetchingNotifier.value = true;

    if (isManualTrigger) {
      statusMessageNotifier.value = '正在获取官方 OAuth 令牌数据...';
    }

    try {
      final result = await controller.callAsyncJavaScript(
        functionBody: fetchTokenScript,
        arguments: {
          'tokenUrl': widget.targetUrl,
          'bodyJson': jsonEncode(requestBody),
        },
      );

      if (!mounted || hasCompleted) return;

      if (result == null || result.error != null) {
        debugPrint('[WebViewVerifyDialog] js fetch error: ${result?.error}');
        if (isManualTrigger) {
          statusMessageNotifier.value = '尚未获取到官方数据，请确认下方验证已完成再试';
        }
        return;
      }

      final resultValue = result.value;
      if (resultValue is! Map) return;

      final String responseBody = resultValue['body']?.toString() ?? '';
      final Map<String, dynamic>? parsedJson = AccountModel.parseOAuthJsonMap(responseBody);

      if (AccountModel.isValidOAuthTokenMap(parsedJson)) {
        statusMessageNotifier.value = '验证完成，正在返回应用...';
        completeVerification(parsedJson);
        return;
      }

      if (AccountModel.isOfficialOAuthErrorMap(parsedJson)) {
        completeVerification(parsedJson);
        return;
      }

      statusMessageNotifier.value = isManualTrigger
        ? '站点仍返回验证页，请先完成下方验证后再点重试'
        : '请完成下方站点验证，通过后将自动关闭并返回登录令牌';
    }

    catch (e) {
      debugPrint('[WebViewVerifyDialog] tryFetchOAuthToken error: $e');
      if (mounted && isManualTrigger) {
        statusMessageNotifier.value = '请求异常，请等待页面加载完成后重试';
      }
    }

    finally {
      if (mounted) {
        isFetchingNotifier.value = false;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final webviewModel = context.read<WebViewModel>();
    final themeColor = getCurrentThemeColor(context);
    final screenSize = MediaQuery.sizeOf(context);
    final bool isTurnstileMode = widget.mode == WebViewVerifyMode.turnstile;

    final double dialogWidth = min(
      screenSize.width - 32,
      isTurnstileMode ? 400.0 : 440.0,
    );

    final double dialogHeight = min(
      screenSize.height - 80,
      isTurnstileMode ? 280.0 : 520.0,
    );

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: SizedBox(
        width: dialogWidth,
        height: dialogHeight,
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.only(left: 12, right: 4, top: 6, bottom: 6),
              color: themeColor.withValues(alpha: 0.16),
              child: Row(
                spacing: 6,
                children: [
                  const Icon(Icons.verified_user_outlined, size: 18),

                  Expanded(
                    child: ScalableText(
                      dialogTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppFontSize.s14,
                        
                      ),
                    ),
                  ),

                  IconButton(
                    tooltip: '刷新验证',
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      progressNotifier.value = 0;
                      pageController?.reload();
                    },
                    icon: const Icon(Icons.refresh, size: 18),
                  ),

                  IconButton(
                    tooltip: '关闭',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, size: 18),
                  ),
                ],
              ),
            ),

            ValueListenableBuilder<double>(
              valueListenable: progressNotifier,
              builder: (_, progress, _) {
                if (progress >= 1.0) return const SizedBox(height: 2);

                return LinearProgressIndicator(
                  minHeight: 2,
                  value: progress > 0 ? progress : null,
                );
              },
            ),

            Padding(
              padding: PaddingH12V6,
              child: Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: ValueListenableBuilder<String>(
                      valueListenable: statusMessageNotifier,
                      builder: (_, message, _) => ScalableText(
                        message,
                        style: TextStyle(
                          fontSize: AppFontSize.s12,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                  ),

                  if (!isTurnstileMode)
                    ValueListenableBuilder<bool>(
                      valueListenable: isFetchingNotifier,
                      builder: (_, isFetching, _) {
                        if (isFetching) {
                          return const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          );
                        }

                        return TextButton(
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: () => tryFetchOAuthToken(isManualTrigger: true),
                          child: const ScalableText('重试获取'),
                        );
                      },
                    ),
                ],
              ),
            ),

            const Divider(height: 1),

            Expanded(
              child: InAppWebView(
                webViewEnvironment: webviewModel.webViewEnvironment,
                initialUrlRequest: URLRequest(url: WebUri(initialLoadUrl)),
                initialSettings: InAppWebViewSettings(
                  isInspectable: kDebugMode,
                  javaScriptEnabled: true,
                  userAgent: isTurnstileMode ? null : HttpApiClient.browserHeader['User-Agent'],
                  loadWithOverviewMode: !isTurnstileMode,
                  useWideViewPort: isTurnstileMode ? !(Platform.isAndroid || Platform.isIOS) : true,
                  displayZoomControls: false,
                  allowsInlineMediaPlayback: true,
                  sharedCookiesEnabled: true,
                ),
                onWebViewCreated: (controller) {
                  pageController = controller;
                },
                onProgressChanged: (_, progress) {
                  progressNotifier.value = progress / 100;
                },
                shouldOverrideUrlLoading: isTurnstileMode
                  ? (controller, navigationAction) async {
                      final String? urlText = navigationAction.request.url?.toString();
                      final String? token = extractTurnstileTokenFromUrl(urlText);

                      if (token != null) {
                        completeVerification(token);
                        return NavigationActionPolicy.CANCEL;
                      }

                      if (
                        urlText != null &&
                        urlText.toLowerCase().startsWith(
                          APPInformationRepository.bangumiTurnstileCallbackUri.toString().toLowerCase(),
                        )
                      ) {
                        return NavigationActionPolicy.CANCEL;
                      }

                      return NavigationActionPolicy.ALLOW;
                    }
                  : null,
                onLoadStart: isTurnstileMode
                  ? (controller, url) {
                      final String? token = extractTurnstileTokenFromUrl(url?.toString());
                      if (token != null) {
                        completeVerification(token);
                      }
                    }
                  : null,
                onLoadStop: (controller, url) async {
                  pageController = controller;

                  if (isTurnstileMode) {
                    final String? token = extractTurnstileTokenFromUrl(url?.toString());

                    if (token != null) {
                      completeVerification(token);
                      return;
                    }

                    if (Platform.isIOS) {
                      await controller.evaluateJavascript(
                        source: '''
                          (function() {
                            var meta = document.querySelector('meta[name="viewport"]');
                            if (!meta) {
                              meta = document.createElement('meta');
                              meta.name = 'viewport';
                              document.head.appendChild(meta);
                            }
                            meta.content = 'width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no';
                          })();
                        ''',
                      );
                    }

                    if (Platform.isAndroid || Platform.isIOS) {
                      await controller.injectCSSCode(
                        source: '''
                          html, body {
                            margin: 0 !important;
                            padding: 12px !important;
                            overflow: hidden !important;
                          }
                        ''',
                      );
                    }
                  }

                  else if (url?.host.toLowerCase() == targetUri.host.toLowerCase()) {
                    tryFetchOAuthToken();
                  }
                },
                onUpdateVisitedHistory: (controller, url, _) {
                  pageController = controller;

                  if (isTurnstileMode) {
                    final String? token = extractTurnstileTokenFromUrl(url?.toString());
                    if (token != null) {
                      completeVerification(token);
                    }
                  }

                  else if (url?.host.toLowerCase() == targetUri.host.toLowerCase()) {
                    tryFetchOAuthToken();
                  }
                },
                onReceivedError: isTurnstileMode
                  ? (controller, request, error) {
                      final String reqUrl = request.url.toString();

                      if (
                        reqUrl.toLowerCase().contains(
                          APPInformationRepository.bangumiTurnstileCallbackUri.toString().toLowerCase(),
                        )
                      ) {
                        final String? directToken = extractTurnstileTokenFromUrl(reqUrl);

                        if (directToken != null) {
                          completeVerification(directToken);
                        }

                        else {
                          tryReadTurnstileFromDom(controller);
                        }
                      }
                    }
                  : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
