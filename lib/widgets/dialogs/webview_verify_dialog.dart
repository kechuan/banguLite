import 'dart:async';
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

enum OAuthFetchOutcomeType {
  token,
  officialError,
  challengePage,
  unexpectedResponse,
}

class const OAuthFetchClassification({
  required final OAuthFetchOutcomeType outcomeType,
  final Map<String, dynamic>? payload,
  final String? diagnosticMessage,
}) {}

/// 判断当前 WebView 页面是否仍处于常见站点验证/挑战页（避免在验证页尚未跳转完成时提前发 OAuth POST）。
bool isLikelyVerificationPage({
  String? url,
  String? title,
}) {
  final String normalizedUrl = (url ?? '').trim().toLowerCase();
  if (
    normalizedUrl.contains('/.within.website/') ||
    normalizedUrl.contains('/anubis/') ||
    normalizedUrl.contains('/cdn-cgi/challenge-platform')
  ) {
    return true;
  }

  final String normalizedTitle = (title ?? '').trim().toLowerCase();
  if (normalizedTitle.isEmpty) return false;

  return
    normalizedTitle.contains('正在确认你是不是机器人') ||
    normalizedTitle.contains('making sure you\'re not a bot') ||
    normalizedTitle.contains('making sure you&#39;re not a bot') ||
    normalizedTitle.contains('just a moment') ||
    normalizedTitle.contains('attention required');
}

/// 区分 OAuth 令牌请求返回的是有效令牌、官方 OAuth 错误、仍在验证页，还是站点异常响应（如 5xx / 重定向 / 空响应）。
OAuthFetchClassification classifyOAuthFetchResponse({
  required int status,
  required String contentType,
  required String body,
  bool redirected = false,
  String responseUrl = '',
}) {
  final Map<String, dynamic>? parsedJson = AccountModel.parseOAuthJsonMap(body);

  if (AccountModel.isValidOAuthTokenMap(parsedJson)) {
    return OAuthFetchClassification(
      outcomeType: OAuthFetchOutcomeType.token,
      payload: parsedJson,
    );
  }

  if (AccountModel.isOfficialOAuthErrorMap(parsedJson)) {
    return OAuthFetchClassification(
      outcomeType: OAuthFetchOutcomeType.officialError,
      payload: parsedJson,
    );
  }

  if (parsedJson != null) {
    final String? altMessage = (
      parsedJson['description'] ??
      parsedJson['message'] ??
      parsedJson['title']
    )?.toString().trim();
    if (altMessage != null && altMessage.isNotEmpty) {
      return OAuthFetchClassification(
        outcomeType: OAuthFetchOutcomeType.officialError,
        payload: {'error': 'oauth_error', 'error_description': altMessage},
      );
    }
  }

  final String lowerBody = body.toLowerCase();
  final bool looksLikeChallenge =
    lowerBody.contains('.within.website') ||
    lowerBody.contains('anubis') ||
    lowerBody.contains('正在确认你是不是机器人') ||
    lowerBody.contains('making sure you\'re not a bot') ||
    lowerBody.contains('making sure you&#39;re not a bot') ||
    lowerBody.contains('cf-turnstile') ||
    lowerBody.contains('just a moment');

  if (looksLikeChallenge) {
    return const OAuthFetchClassification(
      outcomeType: OAuthFetchOutcomeType.challengePage,
      diagnosticMessage: '站点仍返回验证页，请先完成下方验证后再点重试',
    );
  }

  final String statusHint = status > 0 ? 'HTTP $status' : '未知状态';
  final String detailHint =
    redirected ?
    '被重定向至 ${Uri.tryParse(responseUrl)?.path ?? responseUrl}' :
    (body.trim().isEmpty ? '响应为空' : '非 JSON 响应');

  return OAuthFetchClassification(
    outcomeType: OAuthFetchOutcomeType.unexpectedResponse,
    diagnosticMessage: '获取令牌失败 ($statusHint，$detailHint)，可点击「刷新验证」或「重试获取」',
  );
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
  State<WebViewVerifyDialog> createState() => WebViewVerifyDialogState();
}

class WebViewVerifyDialogState extends State<WebViewVerifyDialog> {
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
  redirected: response.redirected === true,
  url: response.url || '',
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
  Future<WebViewEnvironment?>? environmentReadyFuture;
  bool hasCompleted = false;
  int fetchEpoch = 0;
  String currentPageUrl = '';
  String currentPageTitle = '';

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
    } else {
      initialLoadUrl = widget.entryUrl ?? widget.targetUrl;
      statusMessageNotifier = ValueNotifier(
        '请完成下方发帖验证，通过后将自动关闭',
      );
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
      environmentReadyFuture = context.read<WebViewModel>().ensureEnvironmentReady();
    }
  }

  @override
  void dispose() {
    fetchEpoch += 1;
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

  void invalidatePendingFetchOnNavigation() {
    fetchEpoch += 1;
    if (isFetchingNotifier.value) {
      isFetchingNotifier.value = false;
    }
  }

  bool isOnTargetHost(String? rawUrl) {
    if (rawUrl == null || rawUrl.isEmpty) return false;
    final String host = Uri.tryParse(rawUrl)?.host.toLowerCase() ?? '';
    return host.isNotEmpty && host == targetUri.host.toLowerCase();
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
    } catch (e) {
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
      !mounted
    ) {
      return;
    }

    if (!isManualTrigger) {
      if (isFetchingNotifier.value) return;
      if (
        isLikelyVerificationPage(
          url: currentPageUrl,
          title: currentPageTitle,
        )
      ) {
        return;
      }
    } else if (isFetchingNotifier.value) {
      return;
    }

    final int currentEpoch = ++fetchEpoch;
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
      ).timeout(const Duration(seconds: 12));

      if (!mounted || hasCompleted || fetchEpoch != currentEpoch) return;

      if (result == null || result.error != null) {
        debugPrint('[WebViewVerifyDialog] js fetch error: ${result?.error}');
        if (isManualTrigger) {
          statusMessageNotifier.value = '尚未获取到官方数据，请确认下方验证已完成再试';
        }
        return;
      }

      final resultValue = result.value;
      if (resultValue is! Map) {
        debugPrint(
          '[WebViewVerifyDialog] unexpected js fetch result type: ${resultValue.runtimeType}',
        );
        if (isManualTrigger) {
          statusMessageNotifier.value = '返回结果格式异常，请点击刷新验证或重试获取';
        }
        return;
      }

      final int status =
        resultValue['status'] is int ?
        resultValue['status'] as int :
        int.tryParse('${resultValue['status']}') ?? 0;
      final String contentType = resultValue['contentType']?.toString() ?? '';
      final bool redirected = resultValue['redirected'] == true;
      final String responseUrl = resultValue['url']?.toString() ?? '';
      final String responseBody = resultValue['body']?.toString() ?? '';

      final classification = classifyOAuthFetchResponse(
        status: status,
        contentType: contentType,
        body: responseBody,
        redirected: redirected,
        responseUrl: responseUrl,
      );

      switch (classification.outcomeType) {
        case OAuthFetchOutcomeType.token:
          statusMessageNotifier.value = '验证完成，正在返回应用...';
          completeVerification(classification.payload);
          return;

        case OAuthFetchOutcomeType.officialError:
          completeVerification(classification.payload);
          return;

        case OAuthFetchOutcomeType.challengePage:
        case OAuthFetchOutcomeType.unexpectedResponse:
          final String preview = responseBody
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
          final String clippedPreview =
            preview.length > 160 ? '${preview.substring(0, 160)}...' : preview;
          debugPrint(
            '[WebViewVerifyDialog] non-token OAuth response: '
            'status=$status contentType=$contentType redirected=$redirected '
            'url=$responseUrl outcome=${classification.outcomeType.name} '
            'body="$clippedPreview"',
          );

          statusMessageNotifier.value =
            isManualTrigger ?
            (classification.diagnosticMessage ?? '站点仍返回验证页，请先完成下方验证后再点重试') :
            '请完成下方站点验证，通过后将自动关闭并返回登录令牌';
      }
    } on TimeoutException {
      debugPrint('[WebViewVerifyDialog] tryFetchOAuthToken timeout');
      if (mounted && fetchEpoch == currentEpoch && isManualTrigger) {
        statusMessageNotifier.value = '获取令牌超时，请点击刷新验证或重试获取';
      }
    } catch (e) {
      debugPrint('[WebViewVerifyDialog] tryFetchOAuthToken error: $e');
      if (mounted && fetchEpoch == currentEpoch && isManualTrigger) {
        statusMessageNotifier.value = '请求异常，请等待页面加载完成后重试';
      }
    } finally {
      if (mounted && fetchEpoch == currentEpoch) {
        isFetchingNotifier.value = false;
      }
    }
  }

  Widget buildWebViewBody(
    WebViewEnvironment? environment, {
    required bool isTurnstileMode,
  }) {
    return InAppWebView(
      webViewEnvironment: environment,
      initialUrlRequest: URLRequest(url: WebUri(initialLoadUrl)),
      initialSettings: InAppWebViewSettings(
        isInspectable: kDebugMode,
        javaScriptEnabled: true,
        userAgent: isTurnstileMode ? null : HttpApiClient.browserHeader['User-Agent'],
        loadWithOverviewMode: !isTurnstileMode,
        useWideViewPort:
          isTurnstileMode ?
          !(Platform.isAndroid || Platform.isIOS) :
          true,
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
      shouldOverrideUrlLoading:
        isTurnstileMode ?
        (controller, navigationAction) async {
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
        } :
        null,
      onLoadStart: (controller, url) {
        final String urlText = url?.toString() ?? '';
        currentPageUrl = urlText;

        if (isTurnstileMode) {
          final String? token = extractTurnstileTokenFromUrl(urlText);
          if (token != null) {
            completeVerification(token);
          }
        } else {
          // 页面跳转开始时作废旧文档中的在途 fetch，避免跨导航挂起锁死后续自动获取
          invalidatePendingFetchOnNavigation();
        }
      },
      onTitleChanged: (controller, title) {
        final String nextTitle = title?.trim() ?? '';
        final bool wasChallengeTitle = isLikelyVerificationPage(title: currentPageTitle);
        currentPageTitle = nextTitle;

        if (
          !isTurnstileMode &&
          wasChallengeTitle &&
          nextTitle.isNotEmpty &&
          !isLikelyVerificationPage(url: currentPageUrl, title: nextTitle) &&
          isOnTargetHost(currentPageUrl)
        ) {
          tryFetchOAuthToken();
        }
      },
      onLoadStop: (controller, url) async {
        pageController = controller;
        final String urlText = url?.toString() ?? '';
        currentPageUrl = urlText;

        if (isTurnstileMode) {
          final String? token = extractTurnstileTokenFromUrl(urlText);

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
        } else if (isOnTargetHost(urlText)) {
          final String? latestTitle = await controller.getTitle();
          if (!mounted || hasCompleted) return;
          if (latestTitle != null) {
            currentPageTitle = latestTitle.trim();
          }

          if (!isLikelyVerificationPage(url: urlText, title: currentPageTitle)) {
            tryFetchOAuthToken();
          }
        }
      },
      onUpdateVisitedHistory: (controller, url, _) {
        pageController = controller;
        final String urlText = url?.toString() ?? '';
        currentPageUrl = urlText;

        if (isTurnstileMode) {
          final String? token = extractTurnstileTokenFromUrl(urlText);
          if (token != null) {
            completeVerification(token);
          }
        }
      },
      onReceivedError:
        isTurnstileMode ?
        (controller, request, error) {
          final String reqUrl = request.url.toString();

          if (
            reqUrl.toLowerCase().contains(
              APPInformationRepository.bangumiTurnstileCallbackUri.toString().toLowerCase(),
            )
          ) {
            final String? directToken = extractTurnstileTokenFromUrl(reqUrl);

            if (directToken != null) {
              completeVerification(directToken);
            } else {
              tryReadTurnstileFromDom(controller);
            }
          }
        } :
        null,
    );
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
                      invalidatePendingFetchOnNavigation();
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
              child:
                environmentReadyFuture != null ?
                FutureBuilder<WebViewEnvironment?>(
                  future: environmentReadyFuture,
                  builder: (_, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    return buildWebViewBody(
                      snapshot.data ?? webviewModel.webViewEnvironment,
                      isTurnstileMode: isTurnstileMode,
                    );
                  },
                ) :
                buildWebViewBody(
                  webviewModel.webViewEnvironment,
                  isTurnstileMode: isTurnstileMode,
                ),
            ),
          ],
        ),
      ),
    );
  }
}
