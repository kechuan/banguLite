import 'dart:math';

import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:bangu_lite/widgets/fragments/toggle_theme_mode_button.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher_string.dart';

/// 统一的评论/发帖编辑页触发逻辑（供通用帖子页侧栏、顶栏及旧版 AppBar 共用）。
Future<void> openCommentComposerAction(
  BuildContext context, {
  int? contentID,
  String? titleText,
  PostCommentType? postCommentType,
  Function((int?, Object))? onSendMessage,
}) async {
  final indexModel = context.read<IndexModel>();
  final accountModel = context.read<AccountModel>();

  void invokeToaster({String? message}) => fadeToaster(
    color: getCurrentThemeColor(context),
    context: context,
    message: message ?? '请求中',
  );

  if (postCommentType == PostCommentType.postBlog) {
    invokeToaster(message: '暂不支持发送长评');
    return;
  }

  void invokeRequestSnackBar({String? message, bool? requestStatus}) => showRequestSnackBar(
    message: message,
    requestStatus: requestStatus,
    backgroundColor: getCurrentThemeColor(context),
  );

  Future<int> invokeSendComment(String message) => accountModel.toggleComment(
    contentID: contentID,
    commentContent: message,
    postCommentType: postCommentType,
    actionType: UserContentActionType.post,
    fallbackAction: (errorMessage) => invokeRequestSnackBar(
      message: errorMessage,
      requestStatus: false,
    ),
  );

  Future<int> invokePostContent((String, String) content) => accountModel.postContent(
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

  if (accountModel.isLogined() == false) {
    invokeToaster(message: '评论功能需要先经过登录');
    return;
  }

  final dynamic content = await Navigator.of(context).pushNamed(
    Routes.sendComment,
    arguments: {
      'contentID': contentID,
      'postCommentType': postCommentType,
      'title': titleText,
      'preservationContent': indexModel.draftContent[contentID],
    },
  );

  debugPrint('[PostContent] id:$contentID/$postCommentType');

  if (content is String) {
    final int result = await invokeSendComment(content);
    debugPrint('[PostContent] sendMessageResult:$result SendContent: $content');
    if (result != 0) {
      invokeRequestSnackBar(message: '回帖成功', requestStatus: true);
      onSendMessage?.call((result, content));
    } else {
      invokeToaster(message: '因错误未能发送 内容已保留至草稿纸');
      indexModel.draftContent.addAll({contentID: ('', content)});
    }
  }

  if (content is (String, String)) {
    final int result = await invokePostContent(content);
    debugPrint('[PostContent] sendMessageResult:$result SendContent: $content');
    if (result != 0) {
      invokeRequestSnackBar(message: '回帖成功', requestStatus: true);
      onSendMessage?.call((result, content));
    } else {
      invokeToaster(message: '因错误而未能发送 内容已保留至草稿纸');
      indexModel.draftContent.addAll({contentID: (content.$1, content.$2)});
    }
  }
}

class const BangumiContentAppbar({
  super.key,
  final int? contentID,
  final String? titleText,
  final String? webUrl,
  final PostCommentType? postCommentType,
  final Color? surfaceColor,
  final Function((int?, Object))? onSendMessage,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final accountModel = context.read<AccountModel>();

    return Container(
      color: surfaceColor,
      height: kToolbarHeight,
      child: Row(
        spacing: 12,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            onPressed: () {
              debugPrint('back Trigger');
              Navigator.of(context).maybePop();
            },
            icon: const Icon(Icons.arrow_back),
          ),

          Expanded(
            child: ScalableText(
              '$titleText',
              overflow: TextOverflow.ellipsis,
            ),
          ),

          if (kDebugMode)
            DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: PaddingH6,
                child: Row(
                  spacing: 6,
                  children: [
                    const ToggleThemeModeButton(),

                    IconButton(
                      onPressed: () {
                        debugPrint('new replied in UI');
                        onSendMessage?.call((
                          Random().nextInt(65535),
                          '一个回帖测试',
                        ));
                      },
                      icon: const Icon(Icons.download_outlined, size: 30),
                    ),
                  ],
                ),
              ),
            ),

          IconButton(
            onPressed: () => openCommentComposerAction(
              context,
              contentID: contentID,
              titleText: titleText,
              postCommentType: postCommentType,
              onSendMessage: onSendMessage,
            ),
            icon: Icon(
              Icons.edit_document,
              color: accountModel.isLogined() ? null : Colors.grey,
            ),
          ),

          if (webUrl != null)
            IconButton(
              onPressed: () async {
                if (await canLaunchUrlString(webUrl ?? '')) {
                  await launchUrlString(webUrl ?? '');
                }
              },
              onLongPress: () {
                Clipboard.setData(ClipboardData(text: webUrl ?? ''));
                fadeToaster(
                  color: getCurrentThemeColor(context),
                  context: context,
                  message: '已复制链接',
                );
              },
              icon: const Icon(Icons.link),
            ),
        ],
      ),
    );
  }
}
