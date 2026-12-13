import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher_string.dart';

/// 根据 [PostCommentType] 解析帖子类型展示文案与配色。
({String label, Color backgroundColor, Color foregroundColor}) resolvePostTypeBadgeColor(
  PostCommentType postCommentType,
  AppSurfacePalette palette,
) {
  switch (postCommentType) {
    case PostCommentType.postGroupTopic:
    case PostCommentType.replyGroupTopic:
      return (label: '小组讨论', backgroundColor: palette.seaSoft, foregroundColor: palette.seaFg);
    case PostCommentType.postTopic:
    case PostCommentType.replyTopic:
      return (label: '条目讨论', backgroundColor: palette.amberSoft, foregroundColor: palette.amberFg);
    case PostCommentType.postBlog:
    case PostCommentType.replyBlog:
      return (label: '日志长评', backgroundColor: palette.rubySoft, foregroundColor: palette.rubyFg);
    case PostCommentType.postTimeline:
    case PostCommentType.replyTimeline:
      return (label: '时间线', backgroundColor: palette.machaSoft, foregroundColor: palette.machaFg);
    case PostCommentType.subjectComment:
    case PostCommentType.replyEpComment:
      return (label: '吐槽讨论', backgroundColor: palette.amberSoft, foregroundColor: palette.amberFg);
  }
}

/// 帖子详情页顶部无边框圆形图标按钮（返回 / 链接）。
class const GeneralContentHeaderIconButton({
  super.key,
  required final String tooltip,
  required final IconData icon,
  required final VoidCallback onTap,
  final VoidCallback? onLongPress,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Tooltip(
      message: tooltip,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          customBorder: const CircleBorder(),
          hoverColor: palette.subtle.withValues(alpha: 0.75),
          child: SizedBox(
            width: 42,
            height: 42,
            child: Icon(
              icon,
              size: 24,
              color: palette.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

/// 帖子详情页顶部链接按钮（短按打开原网页，长按复制链接，无外框）。
class const GeneralContentLinkButton({
  super.key,
  required final String webUrl,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return GeneralContentHeaderIconButton(
      tooltip: '打开原网页（长按复制链接）',
      icon: Icons.link_rounded,
      onTap: () async {
        if (await canLaunchUrlString(webUrl)) {
          await launchUrlString(webUrl);
        }
      },
      onLongPress: () {
        Clipboard.setData(ClipboardData(text: webUrl));
        fadeToaster(
          color: getCurrentThemeColor(context),
          context: context,
          message: '已复制链接',
        );
      },
    );
  }
}

/// 帖子详情页顶部吸顶栏（占满整个窗口宽度，窄屏展示「回复」按钮，宽屏将回复入口交由右侧栏）。
class const GeneralContentHeaderBar({
  super.key,
  required final String titleText,
  required final bool isLandscape,
  final String? webUrl,
  final VoidCallback? onReplyTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final bool showPortraitReply = !isLandscape && onReplyTap != null;
    final bool isLogined =
      showPortraitReply ?
      context.watch<AccountModel>().isLogined() :
      false;

    return PinnedFrostedHeader(
      showBottomBorder: false,
      padding: EdgeInsets.symmetric(
        horizontal: isLandscape ? 18 : 12,
        vertical: 6,
      ),
      child: Row(
        spacing: isLandscape ? 12 : 6,
        children: [
          GeneralContentHeaderIconButton(
            icon: Icons.arrow_back_rounded,
            tooltip: '返回',
            onTap: () => Navigator.of(context).maybePop(),
          ),

          Expanded(
            child: ScalableText(
              titleText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: isLandscape ? AppFontSize.s17 : AppFontSize.s16,
                color: palette.textPrimary,
              ),
            ),
          ),

          if (showPortraitReply)
            SocialHubPrimaryButton(
              label: '回复',
              icon: Icons.edit_outlined,
              compact: true,
              radius: 16,
              useDisabledStyle: !isLogined,
              onTap: onReplyTap!,
            ),

          if (webUrl != null && webUrl!.isNotEmpty)
            GeneralContentLinkButton(webUrl: webUrl!),
        ],
      ),
    );
  }
}
