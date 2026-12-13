import 'dart:math';

import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/services/comment_composer_action.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:bangu_lite/widgets/fragments/toggle_theme_mode_button.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher_string.dart';

export 'package:bangu_lite/internal/services/comment_composer_action.dart';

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
