import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// 统一的发帖 / 评论编辑页触发流程（供帖子详情页、时间线、小组、吐槽页及旧版 AppBar 共用）。
Future<void> openCommentComposerAction(
  BuildContext context, {
  Object? contentID,
  Object? draftKey,
  String? titleText,
  PostCommentType? postCommentType,
  bool usePostContentForString = false,
  bool showLoadingSnackBar = false,
  bool showSuccessSnackBar = true,
  String notLoggedInMessage = '评论功能需要先经过登录',
  Function((int?, Object))? onSendMessage,
}) async {
  final indexModel = context.read<IndexModel>();
  final accountModel = context.read<AccountModel>();
  final Color themeColor = getCurrentThemeColor(context);
  final Object? resolvedDraftKey = draftKey ?? contentID;

  void invokeToaster(String message) {
    if (!context.mounted) return;
    fadeToaster(
      color: themeColor,
      context: context,
      message: message,
    );
  }

  if (postCommentType == PostCommentType.postBlog) {
    invokeToaster('暂不支持发送长评');
    return;
  }

  if (!accountModel.isLogined()) {
    invokeToaster(notLoggedInMessage);
    return;
  }

  void invokeRequestSnackBar({String? message, bool? requestStatus}) {
    showRequestSnackBar(
      message: message,
      requestStatus: requestStatus,
      backgroundColor: themeColor,
    );
  }

  final dynamic content = await Navigator.of(context).pushNamed(
    Routes.sendComment,
    arguments: {
      'contentID': contentID,
      'postCommentType': postCommentType,
      'title': titleText,
      'preservationContent': indexModel.draftContent[resolvedDraftKey],
    },
  );

  if (!context.mounted) return;
  debugPrint('[PostContent] id:$contentID/$postCommentType');

  int? resultID;
  (String, String)? draftOnError;

  if (content is String) {
    if (showLoadingSnackBar) invokeRequestSnackBar();
    resultID =
      usePostContentForString ?
      await accountModel.postContent(
        subjectID: contentID,
        content: content,
        postContentType: postCommentType,
        actionType: UserContentActionType.post,
        fallbackAction: (errorMessage) => invokeRequestSnackBar(
          message: errorMessage,
          requestStatus: false,
        ),
      ) :
      await accountModel.toggleComment(
        contentID: contentID is int ? contentID : null,
        commentContent: content,
        postCommentType: postCommentType,
        actionType: UserContentActionType.post,
        fallbackAction: (errorMessage) => invokeRequestSnackBar(
          message: errorMessage,
          requestStatus: false,
        ),
      );
    draftOnError = ('', content);
  } else if (content is (String, String)) {
    if (showLoadingSnackBar) invokeRequestSnackBar();
    resultID = await accountModel.postContent(
      subjectID: contentID,
      title: content.$1,
      content: content.$2,
      postContentType: postCommentType,
      actionType: UserContentActionType.post,
      fallbackAction: (errorMessage) => invokeRequestSnackBar(
        message: errorMessage,
        requestStatus: false,
      ),
    );
    draftOnError = content;
  }

  if (resultID == null) return;
  debugPrint('[PostContent] sendMessageResult:$resultID SendContent: $content');

  if (resultID != 0) {
    if (showSuccessSnackBar) {
      invokeRequestSnackBar(message: '发送成功', requestStatus: true);
    }
    if (context.mounted) {
      onSendMessage?.call((resultID, content));
    }
  } else if (draftOnError != null) {
    invokeToaster('因错误未能发送 内容已保留至草稿纸');
    indexModel.draftContent[resolvedDraftKey] = draftOnError;
  }
}
