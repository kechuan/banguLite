import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/hive.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/services/bangumi_content_service.dart';
import 'package:bangu_lite/internal/utils/template.dart';
import 'package:bangu_lite/models/informations/surf/user_details.dart';
import 'package:bangu_lite/models/informations/surf/user_notification_details.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher_string.dart';

typedef OAuthWebViewVerifyCallback = Future<Map<String, dynamic>?> Function(
  String tokenUrl,
  Map<String, dynamic> requestBody,
);

typedef OAuthTokenRequestResult = ({
  Map<String, dynamic>? tokenData,
  String? errorMessage,
  bool isStale,
});

class AccountModel extends ChangeNotifier {
  AccountModel();

  static LoginedUserInformations loginedUserInformations = getDefaultLoginedUserInformations();

  Set<UserNotification> currentUserNotifications = {};
  int unreadNotifications = 0;

  LoginStatus accountLoginStatus = LoginStatus.logout;
  int authSessionToken = 0;
  Future<void>? activeInitFuture;

  bool isLogined() => loginedUserInformations.accessToken != null;

  int recountUnreadNotifications() {
    return currentUserNotifications.where((item) => item.isUnRead == true).length;
  }

  void restoreData() {
    accountLoginStatus = LoginStatus.logout;
    final LoginedUserInformations defaultUserInfo = getDefaultLoginedUserInformations();
    loginedUserInformations = defaultUserInfo;
    updateLoginInformation(defaultUserInfo);
    currentUserNotifications.clear();
    unreadNotifications = 0;
  }

  /// 在 [BangumiIndexPage] 首帧渲染完成后初始化
  /// 避免在 build 阶段同步触发 [notifyListeners]，并允许调用方按需注入 UI 验证与错误回调
  Future<void> initModel({
    OAuthWebViewVerifyCallback? onNeedWebViewVerify,
    Function(String message)? onError,
  }) {
    final Future<void>? existing = activeInitFuture;
    if (existing != null) return existing;

    final Future<void> runFuture = _runInitModel(
      onNeedWebViewVerify: onNeedWebViewVerify,
      onError: onError,
    );
    activeInitFuture = runFuture;

    return runFuture.whenComplete(() {
      if (identical(activeInitFuture, runFuture)) {
        activeInitFuture = null;
      }
    });
  }

  Future<void> _runInitModel({
    OAuthWebViewVerifyCallback? onNeedWebViewVerify,
    Function(String message)? onError,
  }) async {
    final int sessionTokenAtStart = authSessionToken;
    loadUserDetail();

    Duration overlapDuration = Duration.zero;
    final int? expiredTime = loginedUserInformations.expiredTime;

    if (expiredTime != null) {
      overlapDuration = DateTime.fromMillisecondsSinceEpoch(expiredTime * 1000).difference(DateTime.now());

      if (overlapDuration <= Duration.zero) {
        logout();
        onError?.call("登录已过期");
        return;
      }

      // 有效期剩余不足 3 天时自动刷新令牌
      if (overlapDuration < const Duration(days: 3)) {
        await updateAccessToken(
          loginedUserInformations.refreshToken,
          onNeedWebViewVerify: onNeedWebViewVerify,
        );
        if (authSessionToken != sessionTokenAtStart) return;
      }
    }

    final bool status = await verifySessionValidity(
      loginedUserInformations.accessToken,
      fallbackAction: onError,
    );
    if (authSessionToken != sessionTokenAtStart) return;

    if (status) {
      debugPrint(
        "[Session Expired countDown] :${overlapDuration.inDays} Days ${overlapDuration.inHours % 24} Hours",
      );
      unawaited(getNotifications());
    }

    notifyListeners();
  }

  void logout() {
    authSessionToken += 1;
    restoreData();
    notifyListeners();
  }

  void loginWebAuth({
    Future<bool> Function(String url)? launchAuthUrl,
  }) {
    final int currentSessionToken = ++authSessionToken;
    accountLoginStatus = LoginStatus.logining;
    final String authUrl = BangumiWebUrls.webAuthPage();

    final Future<bool> launchFuture =
      launchAuthUrl != null ?
      launchAuthUrl(authUrl) :
      launchUrlString(
        authUrl,
        mode: LaunchMode.externalApplication,
      );

    unawaited(
      launchFuture.then((launched) {
        if (
          !launched &&
          authSessionToken == currentSessionToken &&
          accountLoginStatus == LoginStatus.logining
        ) {
          accountLoginStatus = LoginStatus.failed;
          notifyListeners();
        }
      }).catchError((Object error) {
        debugPrint('[loginWebAuth] launch error: $error');
        if (
          authSessionToken == currentSessionToken &&
          accountLoginStatus == LoginStatus.logining
        ) {
          accountLoginStatus = LoginStatus.failed;
          notifyListeners();
        }
      }),
    );

    notifyListeners();
  }

  /// 取消等待外部浏览器 OAuth 回调，重置为未登录状态（不影响已登录态）。
  void cancelLoginAuth() {
    if (accountLoginStatus != LoginStatus.logining) return;
    authSessionToken += 1;
    accountLoginStatus = LoginStatus.logout;
    notifyListeners();
  }

  void loadUserDetail() {
    loginedUserInformations =
      MyHive.loginUserDataBase.get('loginUserInformations') ??
      getDefaultLoginedUserInformations();
  }

  void updateLoginInformation(LoginedUserInformations loginedUserInformations) {
    MyHive.loginUserDataBase.put('loginUserInformations', loginedUserInformations);
  }

  Future<bool> verifySessionValidity(
    String? accessToken, {
    Function(String)? fallbackAction,
  }) async {
    if (accessToken == null) {
      debugPrint("账号未登录");
      return false;
    }

    final int sessionTokenAtStart = authSessionToken;

    return generalRequest<bool>(
      BangumiAPIUrls.me,
      options: Options(
        headers: BangumiQuerys.bearerTokenAccessQuery(accessToken),
      ),
      onSuccess: (response) {
        if (authSessionToken != sessionTokenAtStart) return false;
        debugPrint(
          "accessToken: Valid, ${DateTime.now().millisecondsSinceEpoch ~/ 1000} / ${loginedUserInformations.expiredTime}",
        );
        loginedUserInformations.userInformation = loadUserInformations(response.data);
        if (loginedUserInformations.accessToken == accessToken) {
          updateLoginInformation(loginedUserInformations);
        }
        accountLoginStatus = LoginStatus.logined;
        return true;
      },
      onError: (errorMessage) {
        fallbackAction?.call(errorMessage);
        return false;
      },
      onDataError: (summary, detail) {
        if (scaffoldMessengerKey.currentState != null) {
          showRequestSnackBar(
            requestStatus: false,
            message: summary,
            detailText: detail,
          );
        } else {
          fallbackAction?.call(summary);
        }

        return false;
      },
    );
  }

  static Map<String, dynamic>? parseOAuthJsonMap(dynamic rawData) {
    if (rawData is Map) {
      return Map<String, dynamic>.from(rawData);
    }

    if (rawData is String) {
      final trimmed = rawData.trim();
      if (trimmed.isEmpty || !trimmed.startsWith('{')) return null;

      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map) {
          return Map<String, dynamic>.from(decoded);
        }
      } catch (_) {
        return null;
      }
    }

    return null;
  }

  static bool isValidOAuthTokenMap(Map<String, dynamic>? data) {
    if (data == null) return false;
    final accessToken = data['access_token'];
    return accessToken is String && accessToken.isNotEmpty;
  }

  static bool isOfficialOAuthErrorMap(Map<String, dynamic>? data) {
    return data != null && data['error'] != null;
  }

  static String extractOAuthErrorMessage(Map<String, dynamic> data) {
    final description = data['error_description']?.toString().trim();
    if (description != null && description.isNotEmpty) return description;
    return data['error']?.toString() ?? 'OAuth 验证失败';
  }

  static int parseExpiresInSeconds(Map<String, dynamic> tokenData) {
    final dynamic rawValue = tokenData['expires_in'];
    return rawValue is int ? rawValue : int.tryParse('$rawValue') ?? 0;
  }

  static bool isHtmlChallengeError(DioException exception) {
    final int? statusCode = exception.response?.statusCode;
    return
      exception.response?.data is String &&
      parseOAuthJsonMap(exception.response?.data) == null &&
      statusCode != null &&
      (
        statusCode == HttpStatus.forbidden ||
        statusCode == HttpStatus.serviceUnavailable ||
        statusCode == HttpStatus.tooManyRequests
      );
  }

  void persistTokenFields(
    Map<String, dynamic> tokenData, {
    required String accessToken,
    bool preserveExistingRefreshToken = false,
  }) {
    final int expiresIn = parseExpiresInSeconds(tokenData);
    final String? incomingRefreshToken = tokenData['refresh_token']?.toString();

    loginedUserInformations
      ..accessToken = accessToken
      ..expiredTime = DateTime.now().millisecondsSinceEpoch ~/ 1000 + expiresIn
      ..refreshToken =
        preserveExistingRefreshToken ?
        (incomingRefreshToken ?? loginedUserInformations.refreshToken) :
        incomingRefreshToken;

    updateLoginInformation(loginedUserInformations);
  }

  Future<OAuthTokenRequestResult> requestOAuthToken({
    required Map<String, dynamic> requestBody,
    required int sessionTokenAtStart,
    Options? options,
    OAuthWebViewVerifyCallback? onNeedWebViewVerify,
    required String errorPrefix,
  }) async {
    final String tokenUrl = BangumiWebUrls.oAuthToken;
    bool isSessionStale() => authSessionToken != sessionTokenAtStart;
    bool needWebViewFallback = false;

    try {
      final response = await HttpApiClient.client.post(
        tokenUrl,
        data: requestBody,
        options: options,
      );

      if (isSessionStale()) {
        return (tokenData: null, errorMessage: null, isStale: true);
      }

      final parsedJson = parseOAuthJsonMap(response.data);

      if (response.statusCode == HttpStatus.ok && isValidOAuthTokenMap(parsedJson)) {
        return (tokenData: parsedJson, errorMessage: null, isStale: false);
      }

      if (isOfficialOAuthErrorMap(parsedJson)) {
        return (
          tokenData: null,
          errorMessage: '$errorPrefix ${extractOAuthErrorMessage(parsedJson!)}',
          isStale: false,
        );
      }

      // 返回 2xx 但并非官方 OAuth JSON（例如镜像站返回 HTML 验证页）
      needWebViewFallback = true;
    } on DioException catch (e) {
      if (isSessionStale()) {
        return (tokenData: null, errorMessage: null, isStale: true);
      }

      final errorJson = parseOAuthJsonMap(e.response?.data);
      if (isOfficialOAuthErrorMap(errorJson)) {
        return (
          tokenData: null,
          errorMessage: '$errorPrefix ${extractOAuthErrorMessage(errorJson!)}',
          isStale: false,
        );
      }

      if (isHtmlChallengeError(e)) {
        needWebViewFallback = true;
      } else {
        return (
          tokenData: null,
          errorMessage: '$errorPrefix ${e.response?.statusCode ?? ''} ${extractDioException(e)}'.trim(),
          isStale: false,
        );
      }
    } catch (e) {
      if (isSessionStale()) {
        return (tokenData: null, errorMessage: null, isStale: true);
      }

      return (
        tokenData: null,
        errorMessage: '$errorPrefix 请求处理异常: $e',
        isStale: false,
      );
    }

    if (needWebViewFallback && onNeedWebViewVerify != null) {
      final webViewResult = await onNeedWebViewVerify(tokenUrl, requestBody);
      if (isSessionStale()) {
        return (tokenData: null, errorMessage: null, isStale: true);
      }

      if (isValidOAuthTokenMap(webViewResult)) {
        return (tokenData: webViewResult, errorMessage: null, isStale: false);
      }

      if (isOfficialOAuthErrorMap(webViewResult)) {
        return (
          tokenData: null,
          errorMessage: '$errorPrefix ${extractOAuthErrorMessage(webViewResult!)}',
          isStale: false,
        );
      }

      return (
        tokenData: null,
        errorMessage: '$errorPrefix 已取消站点验证或未获取到官方 OAuth 令牌',
        isStale: false,
      );
    }

    if (isSessionStale()) {
      return (tokenData: null, errorMessage: null, isStale: true);
    }

    return (
      tokenData: null,
      errorMessage: '$errorPrefix 返回内容非有效 JSON（可能被站点验证页拦截，请检查网络或代理设置）',
      isStale: false,
    );
  }

  bool failAccessTokenAuth(String message, Function(String)? fallbackAction) {
    fallbackAction?.call(message);
    accountLoginStatus = LoginStatus.failed;
    notifyListeners();
    return false;
  }

  Future<bool> applyOAuthTokenData(
    Map<String, dynamic> tokenData, {
    Function(String)? fallbackAction,
    int? expectedSessionToken,
  }) async {
    final Object? rawAccessToken = tokenData['access_token'];
    if (rawAccessToken is! String || rawAccessToken.isEmpty) {
      logout();
      return false;
    }

    final int sessionTokenAtStart = expectedSessionToken ?? authSessionToken;
    final bool isValid = await verifySessionValidity(
      rawAccessToken,
      fallbackAction: (message) {
        fallbackAction?.call('[verifySessionValidity] $message');
      },
    );

    if (authSessionToken != sessionTokenAtStart) return false;

    if (isValid) {
      persistTokenFields(
        tokenData,
        accessToken: rawAccessToken,
      );
      accountLoginStatus = LoginStatus.logined;
      unawaited(getNotifications());
    } else {
      logout();
    }

    notifyListeners();
    return isValid;
  }

  Future<bool> getAccessToken(
    String code, {
    OAuthWebViewVerifyCallback? onNeedWebViewVerify,
    Function(String)? fallbackAction,
  }) async {
    final int sessionTokenAtStart = authSessionToken;
    final OAuthTokenRequestResult result = await requestOAuthToken(
      requestBody: BangumiQuerys.getAccessTokenQuery(code),
      sessionTokenAtStart: sessionTokenAtStart,
      options: BangumiAPIUrls.bangumiAccessOption(),
      onNeedWebViewVerify: onNeedWebViewVerify,
      errorPrefix: '[AccessToken]',
    );

    if (result.isStale) return false;

    if (result.tokenData != null) {
      return applyOAuthTokenData(
        result.tokenData!,
        fallbackAction: fallbackAction,
        expectedSessionToken: sessionTokenAtStart,
      );
    }

    return failAccessTokenAuth(
      result.errorMessage ?? '[AccessToken] OAuth 验证失败',
      fallbackAction,
    );
  }

  Future<bool> updateAccessToken(
    String? refreshToken, {
    OAuthWebViewVerifyCallback? onNeedWebViewVerify,
  }) async {
    if (refreshToken == null || refreshToken.isEmpty) return false;

    final int sessionTokenAtStart = authSessionToken;
    final OAuthTokenRequestResult result = await requestOAuthToken(
      requestBody: BangumiQuerys.refreshTokenQuery(refreshToken),
      sessionTokenAtStart: sessionTokenAtStart,
      onNeedWebViewVerify: onNeedWebViewVerify,
      errorPrefix: '[UpdateToken]',
    );

    if (result.isStale) return false;

    final Map<String, dynamic>? responseData = result.tokenData;
    if (responseData != null) {
      final Object? rawAccessToken = responseData['access_token'];
      if (rawAccessToken is String && rawAccessToken.isNotEmpty) {
        final int expiresIn = parseExpiresInSeconds(responseData);
        debugPrint(
          "[LoginSession] session update succ, ${DateTime.fromMillisecondsSinceEpoch((loginedUserInformations.expiredTime ?? 0) * 1000)} => "
          "${DateTime.now().add(Duration(seconds: expiresIn))}",
        );
        persistTokenFields(
          responseData,
          accessToken: rawAccessToken,
          preserveExistingRefreshToken: true,
        );
        return true;
      }
    }

    debugPrint(result.errorMessage ?? '[UpdateToken] token refresh failed');
    return false;
  }

  // 账户相关写操作委托给无状态的 BangumiContentService
  Future<bool> userRelationAction(
    String? username, {
    UserRelationsActionType relationType = UserRelationsActionType.add,
    Function(String)? fallbackAction,
  }) =>
      BangumiContentService.userRelationAction(
        username,
        relationType: relationType,
        fallbackAction: fallbackAction,
      );

  Future<int> postContent({
    dynamic subjectID,
    String? title,
    String? content,
    PostCommentType? postContentType,
    UserContentActionType actionType = UserContentActionType.post,
    Map<String, dynamic>? subjectCommentData,
    Function(String message)? fallbackAction,
  }) =>
      BangumiContentService.postContent(
        subjectID: subjectID,
        title: title,
        content: content,
        postContentType: postContentType,
        actionType: actionType,
        subjectCommentData: subjectCommentData,
        fallbackAction: fallbackAction,
      );

  Future<int> toggleComment({
    int? contentID,
    int? commentID,
    String? commentContent,
    PostCommentType? postCommentType,
    UserContentActionType actionType = UserContentActionType.post,
    Function(String message)? fallbackAction,
  }) =>
      BangumiContentService.toggleComment(
        contentID: contentID,
        commentID: commentID,
        commentContent: commentContent,
        postCommentType: postCommentType,
        actionType: actionType,
        fallbackAction: fallbackAction,
      );

  Future<bool> toggleCommentLike(
    int? commentID,
    int stickerLikeIndex,
    PostCommentType? postCommentType, {
    UserContentActionType actionType = UserContentActionType.post,
    Function(String message)? fallbackAction,
  }) =>
      BangumiContentService.toggleCommentLike(
        commentID,
        stickerLikeIndex,
        postCommentType,
        actionType: actionType,
        fallbackAction: fallbackAction,
      );

  Future<bool> getNotifications({
    bool? unread,
    int? limit,
    Function(String)? fallbackAction,
  }) async {
    if (loginedUserInformations.accessToken == null) {
      fallbackAction?.call("401 - 账号未登录");
      return false;
    }

    final Map<String, dynamic> notificationsQuery = BangumiQuerys.notificationsQuery(limit: limit);
    if (unread == true) notificationsQuery["unread"] = true;

    try {
      final response = await HttpApiClient.client.get(
        BangumiAPIUrls.notify,
        queryParameters: notificationsQuery,
        options: BangumiAPIUrls.bangumiAccessOption(),
      );

      if (response.statusCode == HttpStatus.ok) {
        final dynamic responseBody = response.data;
        if (responseBody is! Map || responseBody["data"] is! List) {
          fallbackAction?.call("通知数据格式异常，请稍后重试");
          return false;
        }

        final List<UserNotification> notificationsList = loadUserNotifications(
          responseBody["data"] as List<dynamic>,
        );

        if (unread == true) {
          currentUserNotifications
            ..removeAll(notificationsList)
            ..addAll(notificationsList);
        } else {
          currentUserNotifications = notificationsList.toSet();
        }

        unreadNotifications = recountUnreadNotifications();
        notifyListeners();
        return true;
      }

      fallbackAction?.call(
        "${response.statusCode} ${response.data is Map ? response.data["message"] : response.statusMessage}",
      );
      return false;
    } on DioException catch (e) {
      fallbackAction?.call("${e.response?.statusCode} ${extractDioException(e)}");
      return false;
    } catch (e) {
      fallbackAction?.call("通知请求异常: $e");
      return false;
    }
  }

  Future<bool> clearNotifications({
    List<int>? notificationIDList,
    Function(String)? fallbackAction,
  }) async {
    if (loginedUserInformations.accessToken == null) {
      debugPrint("账号未登录");
      return false;
    }

    try {
      final response = await HttpApiClient.client.post(
        BangumiAPIUrls.clearNotify,
        options: BangumiAPIUrls.bangumiAccessOption(),
        data: BangumiQuerys.clearNotificationsQuery(notificationIDList: notificationIDList),
      );

      if (response.statusCode == HttpStatus.ok) {
        if (notificationIDList == null) {
          for (final currentNotification in currentUserNotifications) {
            currentNotification.isUnRead = false;
          }
          unreadNotifications = 0;
        } else {
          final Set<int> clearedIDs = notificationIDList.toSet();
          for (final currentNotification in currentUserNotifications) {
            if (clearedIDs.contains(currentNotification.notificationID)) {
              currentNotification.isUnRead = false;
            }
          }
          unreadNotifications = recountUnreadNotifications();
        }

        notifyListeners();
        return true;
      }

      fallbackAction?.call(
        "${response.data is Map ? response.data["message"] : response.statusMessage}",
      );
      return false;
    } on DioException catch (e) {
      fallbackAction?.call("${e.response?.statusCode} ${extractDioException(e)}");
      return false;
    } catch (e) {
      fallbackAction?.call("清理通知异常: $e");
      return false;
    }
  }

  Future<bool> reportContent(
    int contentID,
    int type,
    int value, {
    required String comment,
    Function(String message)? fallbackAction,
  }) =>
      BangumiContentService.reportContent(
        contentID,
        type,
        value,
        comment: comment,
        fallbackAction: fallbackAction,
      );
}
