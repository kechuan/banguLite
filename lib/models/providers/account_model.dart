

import 'dart:convert';
import 'dart:io';

import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/hive.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/services/bangumi_content_service.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/internal/utils/template.dart';
import 'package:bangu_lite/models/informations/surf/user_details.dart';
import 'package:bangu_lite/models/informations/surf/user_notification_details.dart';
import 'package:bangu_lite/widgets/dialogs/webview_verify_dialog.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher_string.dart';

class AccountModel extends ChangeNotifier {

  AccountModel();

  static LoginedUserInformations loginedUserInformations = getDefaultLoginedUserInformations();

  Set<UserNotification> currentUserNotifications = {};
  int unreadNotifications = 0;

  //HeadlessInAppWebView? headlessWebView;

  LoginStatus accountLoginStatus = LoginStatus.logout;
  int authSessionToken = 0;

  bool isLogined() => loginedUserInformations.accessToken != null;

  void restoreData() {
    accountLoginStatus = LoginStatus.logout;
    loginedUserInformations = getDefaultLoginedUserInformations();
    updateLoginInformation(getDefaultLoginedUserInformations());
    currentUserNotifications.clear();
    unreadNotifications = 0;

  }

  /// 在 [BangumiIndexPage] 首帧渲染完成后初始化
  /// 避免在首帧 build 阶段同步触发 [notifyListeners]，并确保可以正常激活 [showRequestSnackBar]
  Future<void> initModel(BuildContext context) async {
    loadUserDetail();

    Duration overlapDuration = Duration.zero;
    final int? expiredTime = loginedUserInformations.expiredTime;

    if (expiredTime != null) {
      overlapDuration = DateTime.fromMillisecondsSinceEpoch(expiredTime * 1000).difference(DateTime.now());

      //效果还剩3天时自动刷新令牌
      if (overlapDuration < const Duration(days: 3) && overlapDuration > const Duration(minutes: 1)) {
        await updateAccessToken(
          loginedUserInformations.refreshToken,
          onNeedWebViewVerify: (tokenUrl, requestBody) async {
            if (!context.mounted) return null;
            return showOAuthTokenVerifyDialog(
              context,
              tokenUrl: tokenUrl,
              requestBody: requestBody,
            );
          },
        );
      }

      else if (overlapDuration <= Duration.zero) {
        logout();

        if (context.mounted) {
          showRequestSnackBar(
            backgroundColor: getCurrentThemeColor(context),
            message: "登录已过期",
            requestStatus: false,
          );
        }

        return;
      }
    }

    final bool status = await verifySessionValidity(
      loginedUserInformations.accessToken,
      fallbackAction: (message) {
        if (context.mounted) {
          showRequestSnackBar(
            backgroundColor: getCurrentThemeColor(context),
            message: message,
            requestStatus: false,
          );
        }
      },
    );

    if (status) {
      debugPrint("[Session Expired countDown] :${overlapDuration.inDays} Days ${(((overlapDuration.inHours / 24) % 1) * 24).toStringAsFixed(1)} Hours");
      getNotifications();
    }

    notifyListeners();
  }

  void logout() {
    restoreData();

    notifyListeners();
  }

  void loginWebAuth({
    Future<bool> Function(String url)? launchAuthUrl,
  }) {
    authSessionToken += 1;
    accountLoginStatus = LoginStatus.logining;
    final String authUrl = BangumiWebUrls.webAuthPage();
    if (launchAuthUrl != null) {
      launchAuthUrl(authUrl);
    } else {
      launchUrlString(
        authUrl,
        mode: LaunchMode.externalApplication,
      );
    }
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
    loginedUserInformations = MyHive.loginUserDataBase.get('loginUserInformations') ?? getDefaultLoginedUserInformations();
  }

  void updateLoginInformation(LoginedUserInformations loginedUserInformations) {
    MyHive.loginUserDataBase.put('loginUserInformations', loginedUserInformations);
  }

  Future<bool> verifySessionValidity(
    String? accessToken,
    {Function(String)? fallbackAction}
  ) async {

    if (accessToken == null) {
      debugPrint("账号未登录");
      return false;
    }

    return generalRequest<bool>(
      BangumiAPIUrls.me,
      options: Options(
        headers: BangumiQuerys.bearerTokenAccessQuery(accessToken)
      ),
      onSuccess: (response) {
        debugPrint("accessToken: Valid, ${DateTime.now().millisecondsSinceEpoch ~/ 1000} / ${loginedUserInformations.expiredTime}");
        loginedUserInformations.userInformation = loadUserInformations(response.data);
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
        }

        else {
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

  Future<bool> applyOAuthTokenData(
    Map<String, dynamic> tokenData, {
    Function(String)? fallbackAction,
  }) async {
    final String accessToken = tokenData['access_token'] as String;
    final int expiresIn = tokenData['expires_in'] is int
      ? tokenData['expires_in'] as int
      : int.tryParse('${tokenData['expires_in']}') ?? 0;
    final String? refreshToken = tokenData['refresh_token']?.toString();

    final isValid = await verifySessionValidity(
      accessToken,
      fallbackAction: (message) {
        fallbackAction?.call('[verifySessionValidity] $message');
      },
    );

    if (isValid) {
      loginedUserInformations
        ..accessToken = accessToken
        ..expiredTime = DateTime.now().millisecondsSinceEpoch ~/ 1000 + expiresIn
        ..refreshToken = refreshToken
      ;

      updateLoginInformation(loginedUserInformations);
      accountLoginStatus = LoginStatus.logined;
      getNotifications();
    } else {
      logout();
    }

    notifyListeners();
    return isValid;
  }

  Future<bool> getAccessToken(
    String code, {
    Future<Map<String, dynamic>?> Function(
      String tokenUrl,
      Map<String, dynamic> requestBody,
    )? onNeedWebViewVerify,
    Function(String)? fallbackAction,
  }) async {
    final int sessionTokenAtStart = authSessionToken;
    final String tokenUrl = BangumiWebUrls.oAuthToken;
    final Map<String, dynamic> requestBody = BangumiQuerys.getAccessTokenQuery(code);

    bool isSessionStale() => authSessionToken != sessionTokenAtStart;

    bool needWebViewFallback = false;

    try {
      final response = await HttpApiClient.client.post(
        tokenUrl,
        data: requestBody,
        options: BangumiAPIUrls.bangumiAccessOption(),
      );

      if (isSessionStale()) return false;

      final parsedJson = parseOAuthJsonMap(response.data);

      if (isValidOAuthTokenMap(parsedJson)) {
        return await applyOAuthTokenData(parsedJson!, fallbackAction: fallbackAction);
      }

      if (isOfficialOAuthErrorMap(parsedJson)) {
        fallbackAction?.call('[AccessToken] ${extractOAuthErrorMessage(parsedJson!)}');
        accountLoginStatus = LoginStatus.failed;
        notifyListeners();
        return false;
      }

      // 返回 2xx 但并非官方 OAuth JSON（例如镜像站返回 HTML 验证页）
      needWebViewFallback = true;
    }

    on DioException catch (e) {
      if (isSessionStale()) return false;

      final errorJson = parseOAuthJsonMap(e.response?.data);

      if (isOfficialOAuthErrorMap(errorJson)) {
        fallbackAction?.call('[AccessToken] ${extractOAuthErrorMessage(errorJson!)}');
        accountLoginStatus = LoginStatus.failed;
        notifyListeners();
        return false;
      }

      final int? statusCode = e.response?.statusCode;
      final bool isHtmlChallenge = e.response?.data is String &&
        statusCode != null &&
        (statusCode == HttpStatus.forbidden || statusCode == HttpStatus.serviceUnavailable || statusCode == HttpStatus.tooManyRequests);

      if (isHtmlChallenge) {
        needWebViewFallback = true;
      }

      else {
        fallbackAction?.call('[AccessToken] ${statusCode ?? ''} ${extractDioException(e)}'.trim());
        accountLoginStatus = LoginStatus.failed;
        notifyListeners();
        return false;
      }
    }

    catch (e) {
      if (isSessionStale()) return false;

      fallbackAction?.call('[AccessToken] 请求处理异常: $e');
      accountLoginStatus = LoginStatus.failed;
      notifyListeners();
      return false;
    }

    if (needWebViewFallback && onNeedWebViewVerify != null) {
      final webViewResult = await onNeedWebViewVerify(tokenUrl, requestBody);
      if (isSessionStale()) return false;

      if (isValidOAuthTokenMap(webViewResult)) {
        return await applyOAuthTokenData(webViewResult!, fallbackAction: fallbackAction);
      }

      if (isOfficialOAuthErrorMap(webViewResult)) {
        fallbackAction?.call('[AccessToken] ${extractOAuthErrorMessage(webViewResult!)}');
        accountLoginStatus = LoginStatus.failed;
        notifyListeners();
        return false;
      }

      fallbackAction?.call('[AccessToken] 已取消站点验证或未获取到官方 OAuth 令牌');
      accountLoginStatus = LoginStatus.failed;
      notifyListeners();
      return false;
    }

    if (isSessionStale()) return false;

    fallbackAction?.call('[AccessToken] 返回内容非有效 JSON（可能被站点验证页拦截，请检查网络或代理设置）');
    accountLoginStatus = LoginStatus.failed;
    notifyListeners();
    return false;
  }

  Future<void> updateAccessToken(
    String? refreshToken, {
    Future<Map<String, dynamic>?> Function(
      String tokenUrl,
      Map<String, dynamic> requestBody,
    )? onNeedWebViewVerify,
  }) async {
    if (refreshToken == null) return;

    final String tokenUrl = BangumiWebUrls.oAuthToken;
    final Map<String, dynamic> requestBody = BangumiQuerys.refreshTokenQuery(refreshToken);

    void applyRefreshedToken(Map<String, dynamic> responseData) {
      final int expiresIn = responseData['expires_in'] is int
        ? responseData['expires_in'] as int
        : int.tryParse('${responseData['expires_in']}') ?? 0;

      debugPrint(
        "[LoginSession] session update succ, ${DateTime.fromMillisecondsSinceEpoch((loginedUserInformations.expiredTime ?? 0) * 1000)} => "
        "${DateTime.now().add(Duration(seconds: expiresIn))}"
      );

      loginedUserInformations
        ..accessToken = responseData['access_token'] as String
        ..expiredTime = DateTime.now().millisecondsSinceEpoch ~/ 1000 + expiresIn
        ..refreshToken = responseData['refresh_token']?.toString()
      ;
      updateLoginInformation(loginedUserInformations);
    }

    try {
      final response = await HttpApiClient.client.post(
        tokenUrl,
        data: requestBody,
      );

      final parsedJson = parseOAuthJsonMap(response.data);

      if (response.statusCode == HttpStatus.ok && isValidOAuthTokenMap(parsedJson)) {
        applyRefreshedToken(parsedJson!);
        return;
      }

      if (!isOfficialOAuthErrorMap(parsedJson) && onNeedWebViewVerify != null) {
        final webViewResult = await onNeedWebViewVerify(tokenUrl, requestBody);

        if (isValidOAuthTokenMap(webViewResult)) {
          applyRefreshedToken(webViewResult!);
          return;
        }
      }

      debugPrint("update fail. token may already expired or response invalid");
      launchUrlString(BangumiWebUrls.webAuthPage());
    }

    on DioException catch (e) {
      final int? statusCode = e.response?.statusCode;
      final bool isHtmlChallenge = e.response?.data is String &&
        parseOAuthJsonMap(e.response?.data) == null &&
        statusCode != null &&
        (statusCode == HttpStatus.forbidden || statusCode == HttpStatus.serviceUnavailable || statusCode == HttpStatus.tooManyRequests);

      if (isHtmlChallenge && onNeedWebViewVerify != null) {
        final webViewResult = await onNeedWebViewVerify(tokenUrl, requestBody);

        if (isValidOAuthTokenMap(webViewResult)) {
          applyRefreshedToken(webViewResult!);
          return;
        }
      }

      debugPrint("[UpdateToken] ${e.response?.statusCode} error:${e.message}");
    }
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
    Function(String)? fallbackAction
  }) async {

    if (loginedUserInformations.accessToken == null) {
      fallbackAction?.call("401 - 账号未登录");
      return false;
    }

    Map<String, dynamic> notificationsQuery = BangumiQuerys.notificationsQuery(limit: limit);

    if (unread == true) notificationsQuery["unread"] = true;

    try {
      final response = await HttpApiClient.client.get(
        BangumiAPIUrls.notify,
        queryParameters: notificationsQuery,
        options: BangumiAPIUrls.bangumiAccessOption(),
      );

      if (response.statusCode == HttpStatus.ok) {

        if (unread == true) {

          final notificationsList = loadUserNotifications(response.data["data"]);

          currentUserNotifications.addAll(notificationsList);
          unreadNotifications += notificationsList.length;
        }

        else {

          unreadNotifications = 0;
          currentUserNotifications = loadUserNotifications(response.data["data"]).toSet();

          for (final currentNotification in currentUserNotifications){
            if (currentNotification.isUnRead == true) {
              unreadNotifications += 1;
            }
          }

        }

        notifyListeners();
        return true;
      }

      fallbackAction?.call("${response.statusCode} ${response.data is Map ? response.data["message"] : response.statusMessage}");
      return false;
    } on DioException catch (e) {
      fallbackAction?.call("${e.response?.statusCode} ${extractDioException(e)}");
      return false;
    }
  }

  Future<bool> clearNotifications({
    List<int>? notificationIDList,
    Function(String)? fallbackAction
  }) async {

    if (loginedUserInformations.accessToken == null) {
      debugPrint("账号未登录");
      return false;
    }

    try {
      final response = await HttpApiClient.client.post(
        BangumiAPIUrls.clearNotify,
        options: BangumiAPIUrls.bangumiAccessOption(),
        data: BangumiQuerys.clearNotificationsQuery(notificationIDList: notificationIDList)
      );

      if (response.statusCode == HttpStatus.ok) {

        if (notificationIDList == null) {
          unreadNotifications = 0;
        }

        else {
          currentUserNotifications = currentUserNotifications.map((currentNotification) {
            if (notificationIDList.contains(currentNotification.notificationID)) {
              if (currentNotification.isUnRead == true && unreadNotifications > 0) {
                unreadNotifications -= 1;
              }
              currentNotification.isUnRead = false;
            }
            return currentNotification;
          }).toSet();
        }

        notifyListeners();
        return true;
      }

      fallbackAction?.call("${response.data is Map ? response.data["message"] : response.statusMessage}");
      return false;
    } on DioException catch (e) {
      fallbackAction?.call("${e.response?.statusCode} ${extractDioException(e)}");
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

