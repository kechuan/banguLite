import 'dart:math';

import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/custom_bbcode_tag.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/models/informations/subjects/comment_details.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/custom_bbcode_text.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/dialogs/comment_replied_sheet.dart';
import 'package:bangu_lite/widgets/fragments/ep_comment_tile.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';

/// 单条楼中楼预览行（顶部对齐作者与微标签，支持可选引用胶囊与 BBCode 正文）。
class const SubReplyPreviewRow({
  super.key,
  required final EpCommentDetails repliedComment,
  required final int contentID,
  required final EpCommentDetails parentCommentData,
  required final int replyIndex,
  final PostCommentType? postCommentType,
  final Color? themeColor,
  final Color? readableThemeColor,
  final int? floorHostUserID,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final Color readableColor = palette.resolveReadableColor(readableThemeColor);
    final bool isAuthorReply =
      floorHostUserID != null &&
      repliedComment.userInformation?.userID == floorHostUserID;
    final bool isHidden = repliedComment.state?.isContentNerf() == true;

    final String quoteContent =
      quoteBBcodeContentRegexp
        .firstMatch(repliedComment.comment ?? '')
        ?.group(1)
        ?.replaceAll(bbcodeRegexp, '')
        .trim() ??
      '';

    final String mainContent =
      repliedComment.comment
        ?.split(quoteBBcodeRegexp)
        .last
        .replaceAll(bbcodeRegexp, '')
        .trim() ??
      '';

    return ShowCommentTap(
      contentID: contentID,
      postCommentType: postCommentType,
      epCommentData: parentCommentData,
      onClickCommentIndex: replyIndex,
      themeColor: themeColor,
      readableThemeColor: readableThemeColor,
      floorHostUserID: floorHostUserID,
      child: Padding(
        padding: PaddingV6,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ScalableText(
                  repliedComment.userInformation?.nickName ??
                    repliedComment.userInformation?.userName ??
                    '',
                  style: TextStyle(
                    fontSize: AppFontSize.s14,
                    color: isAuthorReply ? readableColor : palette.textPrimary,
                  ),
                ),

                if (isAuthorReply)
                  CommentAuthorRoleBadge(
                    authorType: BangumiCommentAuthorType.author,
                    accentOverride: readableThemeColor,
                  ),
              ],
            ),

            if (isHidden)
              ScalableText(
                '发言已隐藏',
                style: TextStyle(
                  fontSize: AppFontSize.s13,
                  color: palette.textTertiary,
                ),
              )
            else ...[
              if (quoteContent.isNotEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  decoration: BoxDecoration(
                    color: palette.subtle,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: ScalableText(
                    quoteContent.length > 48 ?
                      '${quoteContent.substring(0, 48)}…' :
                      quoteContent,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppFontSize.s13,
                      color: palette.textSecondary,
                    ),
                  ),
                ),

              AdapterBBCodeText(
                data: convertBangumiCommentSticker(mainContent),
                stylesheet: appDefaultBBStyleSheet(
                  context,
                  richless: true,
                  fontSize: AppFontSize.s14,
                  textColor: palette.textPrimary,
                ),
                maxLine: 3,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class const EpRepliedTile({
  super.key,
  required final int contentID,
  required final EpCommentDetails epCommentData,
  final PostCommentType? postCommentType,
  final Color? themeColor,
  final Color? readableThemeColor,
  final Function(String?)? onUpdateComment,
  final int? floorHostUserID,
  final EdgeInsetsGeometry? outerPadding,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final List<EpCommentDetails>? replies = epCommentData.repliedComment;
    if (replies == null || replies.isEmpty) {
      return const SizedBox.shrink();
    }

    final palette = AppSurfacePalette.of(context);
    final Color readableColor = palette.resolveReadableColor(readableThemeColor);
    final int visibleCount = min(3, replies.length);

    return Padding(
      padding: outerPadding ?? const EdgeInsets.fromLTRB(18, 0, 18, 12),
      child: Container(
        width: double.infinity,
        padding: PaddingH12V6,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: palette.postInset,
          border: Border.all(color: palette.border.withValues(alpha: 0.75)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (int index = 0; index < visibleCount; index++) ...[
              SubReplyPreviewRow(
                repliedComment: replies[index],
                contentID: contentID,
                parentCommentData: epCommentData,
                replyIndex: index + 1,
                postCommentType: postCommentType,
                themeColor: themeColor,
                readableThemeColor: readableThemeColor,
                floorHostUserID: floorHostUserID,
              ),

              if (index < visibleCount - 1)
                const SocialHubDivider(),
            ],

            if (replies.length > 3) ...[
              const SocialHubDivider(),
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 2),
                child: ShowCommentTap(
                  contentID: contentID,
                  themeColor: themeColor,
                  readableThemeColor: readableThemeColor,
                  postCommentType: postCommentType,
                  epCommentData: epCommentData,
                  floorHostUserID: floorHostUserID,
                  child: ScalableText(
                    '查看全部 ${replies.length} 条楼中楼回复 ›',
                    style: TextStyle(
                      color: readableColor,
                      fontSize: AppFontSize.s13,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class const ShowCommentTap({
  super.key,
  final Widget? child,
  required final int contentID,
  required final EpCommentDetails epCommentData,
  final int? onClickCommentIndex,
  final PostCommentType? postCommentType,
  final Color? themeColor,
  final Color? readableThemeColor,
  final int? floorHostUserID,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return InkResponse(
      hoverColor: Colors.transparent,
      highlightColor: Colors.transparent,
      containedInkWell: true,
      onTap: () {
        showModalBottomSheet(
          isScrollControlled: true,
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width,
            maxHeight: MediaQuery.sizeOf(context).height * 3 / 4,
          ),
          context: context,
          backgroundColor: palette.surface,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
          ),
          builder: (_) {
            return EpRepliedCommentBottomSheet(
              contentID: contentID,
              currentLevelComment: epCommentData,
              onClickCommentIndex: onClickCommentIndex,
              floorHostUserID: floorHostUserID,
              postCommentType: postCommentType,
              readableThemeColor: readableThemeColor,
            );
          },
        );
      },
      child: child,
    );
  }
}
