import 'dart:math';

import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/custom_bbcode_tag.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/extension.dart';
import 'package:bangu_lite/internal/utils/extract.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/informations/subjects/comment_details.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/custom_bbcode_text.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_comment_action_button.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_user_avatar.dart';
import 'package:bangu_lite/widgets/fragments/comment_reaction.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:bangu_lite/widgets/fragments/unvisible_response.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// 评论作者角色微标签（楼主 / 层主 / 自己）。
class const CommentAuthorRoleBadge({
  super.key,
  required final BangumiCommentAuthorType authorType,
  final Color? accentOverride,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final ({Color backgroundColor, Color foregroundColor}) badgeColors = switch (authorType) {
      BangumiCommentAuthorType.author => (
        backgroundColor:
          accentOverride != null ?
          accentOverride!.withValues(alpha: palette.isDark ? 0.22 : 0.14) :
          palette.accentSoft,
        foregroundColor: accentOverride ?? palette.accent,
      ),
      BangumiCommentAuthorType.levelAuthor => (
        backgroundColor: palette.amberSoft,
        foregroundColor: palette.amberFg,
      ),
      BangumiCommentAuthorType.self => (
        backgroundColor: palette.machaSoft,
        foregroundColor: palette.machaFg,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: badgeColors.backgroundColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: ScalableText(
        authorType.typeName,
        style: TextStyle(
          fontSize: AppFontSize.s12,
          color: badgeColors.foregroundColor,
          height: 1.2,
        ),
      ),
    );
  }
}

class const EpCommentTile({
  super.key,
  required final int contentID,
  required final EpCommentDetails epCommentData,
  required final PostCommentType? postCommentType,
  final Color? themeColor,
  final Color? readableThemeColor,
  final Function(String?)? onUpdateComment,
  final BangumiCommentAuthorType? authorType,
  final EdgeInsetsGeometry? contentPadding,
}) extends StatefulWidget {
  @override
  State<EpCommentTile> createState() => EpCommentTileState();
}

class EpCommentTileState extends State<EpCommentTile> {
  final GlobalKey<AnimatedListState> animatedTagsListKey = GlobalKey();
  final ValueNotifier<int> reactDataLikeNotifier = ValueNotifier(-1);
  late final ValueNotifier<bool?> expandedReplyNotifier;

  @override
  void initState() {
    bool isCollapsable = false;

    if (widget.epCommentData.epCommentIndex != null) {
      if (
        widget.epCommentData.epCommentIndex != '1' &&
        widget.postCommentType != PostCommentType.replyTopic
      ) {
        if (extractBBCodeSelectableContent(widget.epCommentData.comment ?? '').length > 400) {
          isCollapsable = true;
        }
      }
    }

    expandedReplyNotifier = ValueNotifier(isCollapsable ? false : null);
    super.initState();
  }

  @override
  void dispose() {
    reactDataLikeNotifier.dispose();
    expandedReplyNotifier.dispose();
    super.dispose();
  }

  void handleStickerSelected(int datalikeIndex) {
    int repeatIndex = unExistID;

    widget.epCommentData.commentReactions?.let((commentReactions) {
      final bool isReactionExist = commentReactions.keys.every(
        (currentDataLike) => currentDataLike == datalikeIndex,
      );

      final String currentUserName =
        AccountModel.loginedUserInformations.userInformation?.getName() ?? '';

      commentReactions.entries.any((userList) {
        if (userList.value.any((currentName) => currentName == currentUserName)) {
          repeatIndex = userList.key;
          return true;
        }
        return false;
      });

      if (!isReactionExist) {
        if (repeatIndex != -1) {
          commentReactions.remove(repeatIndex);
          animatedTagsListKey.currentState?.removeItem(
            repeatIndex == -1 ? max(0, commentReactions.length - 1) : 0,
            (_, animation) => FadeTransition(opacity: animation, child: const SizedBox.shrink()),
          );
        }

        WidgetsBinding.instance.addPostFrameCallback((_) {
          animatedTagsListKey.currentState?.insertItem(
            repeatIndex == -1 ? max(0, commentReactions.length - 1) : 0,
            duration: const Duration(milliseconds: 300),
          );
        });
      } else {
        if (repeatIndex == datalikeIndex) {
          commentReactions[datalikeIndex]!.remove(currentUserName);
          reactDataLikeNotifier.value = unExistID;
          return;
        }
      }

      reactDataLikeNotifier.value = datalikeIndex;
      commentReactions[datalikeIndex] = {
        ...commentReactions[datalikeIndex] ?? {},
        currentUserName,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final Color readableColor = palette.resolveReadableColor(widget.readableThemeColor);
    final DateTime commentStamp = DateTime.fromMillisecondsSinceEpoch(
      (widget.epCommentData.commentTimeStamp ?? 0) * 1000,
    );
    final bool commentBlockStatus =
      widget.epCommentData.state != null &&
      (widget.epCommentData.state?.isContentNerf() ?? true);

    final bool isSelfComment =
      widget.epCommentData.userInformation?.getName() ==
      AccountModel.loginedUserInformations.userInformation?.getName();
    final Color authorNameColor =
      isSelfComment ?
      getCurrentThemeColor(context) :
      readableColor;
    final String userSign = widget.epCommentData.userInformation?.sign?.trim() ?? '';

    return Padding(
      padding: widget.contentPadding ?? Padding12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 54),
            child: Row(
              spacing: 12,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                BangumiUserAvatar(
                  size: 48,
                  userInformation: widget.epCommentData.userInformation,
                  borderColor: palette.border,
                ),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 4,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ScalableText(
                            widget.epCommentData.userInformation?.nickName ??
                              widget.epCommentData.userInformation?.userName ??
                              'no data',
                            style: TextStyle(
                              color: authorNameColor,
                              fontSize: AppFontSize.s16,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),

                          if (widget.authorType != null)
                            CommentAuthorRoleBadge(
                              authorType: widget.authorType!,
                              accentOverride: widget.readableThemeColor,
                            ),

                          ScalableText(
                            '@${widget.epCommentData.userInformation?.userName ?? "no data"}',
                            style: TextStyle(
                              fontSize: AppFontSize.s13,
                              color: readableColor.withValues(alpha: 0.65),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),

                          if (commentBlockStatus)
                            Transform(
                              transform: Matrix4.skewX(-0.15),
                              child: ScalableText(
                                '${widget.epCommentData.state?.reason}了楼层',
                                style: TextStyle(
                                  fontSize: AppFontSize.s13,
                                  color: palette.textTertiary,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                        ],
                      ),

                      if (!commentBlockStatus && userSign.isNotEmpty)
                        ScalableText(
                          userSign,
                          style: TextStyle(
                            color: readableColor.withValues(alpha: 0.6),
                            fontSize: AppFontSize.s13,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),

                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 4,
                  children: [
                    if (widget.epCommentData.epCommentIndex != null)
                      ScalableText(
                        '#${widget.epCommentData.epCommentIndex}',
                        style: TextStyle(
                          color: readableColor,
                          fontSize: AppFontSize.s15,
                        ),
                      ),

                    ScalableText(
                      covertDisplayRecordTime(commentStamp.millisecondsSinceEpoch ~/ 1000),
                      style: TextStyle(
                        fontSize: AppFontSize.s13,
                        color: readableColor.withValues(alpha: 0.65),
                      ),
                    ),
                  ],
                ),

                if (!commentBlockStatus)
                  BangumiCommentActionButton(
                    contentID: widget.contentID,
                    commentData: widget.epCommentData,
                    commentBlockStatus: commentBlockStatus,
                    postCommentType: widget.postCommentType,
                    onUpdateComment: widget.onUpdateComment,
                    onSticker: handleStickerSelected,
                  ),
              ],
            ),
          ),

          if (!commentBlockStatus)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                ValueListenableBuilder<bool?>(
                  valueListenable: expandedReplyNotifier,
                  builder: (_, expandedStatus, commentBlockReasonChild) {
                    final double collapsedHeight = MediaQuery.sizeOf(context).height / 3;

                    final Widget commentBody = Column(
                      spacing: 6,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        (widget.epCommentData.comment?.isNotEmpty == true) ?
                        SizedBox(
                          width: double.infinity,
                          child: Selector<IndexModel, Map<int, String>>(
                            selector: (_, indexModel) => indexModel.userCommentMap,
                            shouldRebuild: (previous, next) => previous != next,
                            builder: (_, userCommentMap, _) {
                              return AdapterBBCodeText(
                                data: convertBangumiCommentSticker(
                                  userCommentMap[widget.epCommentData.commentID] ??
                                    widget.epCommentData.comment ??
                                    '',
                                ),
                                stylesheet: appDefaultBBStyleSheet(
                                  context,
                                  selectableText: true,
                                  fontSize: AppFontSize.s16,
                                  textColor: palette.textPrimary,
                                ),
                                errorBuilder: (_, error, _) {
                                  debugPrint(
                                    'renderError: ${widget.epCommentData.epCommentIndex} err:$error',
                                  );
                                  return ScalableText('${widget.epCommentData.comment}');
                                },
                              );
                            },
                          ),
                        ) :
                        commentBlockReasonChild!,

                        if (expandedStatus == true)
                          Align(
                            alignment: Alignment.centerRight,
                            child: InkWell(
                              onTap: () => expandedReplyNotifier.value = false,
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: PaddingH12V6,
                                decoration: BoxDecoration(
                                  color: palette.accentSoft,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: readableColor.withValues(alpha: 0.45),
                                  ),
                                ),
                                child: ScalableText(
                                  '收起全文',
                                  style: TextStyle(
                                    fontSize: AppFontSize.s12,
                                    color: readableColor,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    );

                    return Stack(
                      alignment: Alignment.bottomCenter,
                      children: [
                        ClipRect(
                          child: AnimatedSize(
                            duration: const Duration(milliseconds: 260),
                            curve: Curves.easeOutCubic,
                            alignment: Alignment.topCenter,
                            child:
                              expandedStatus == false ?
                              SizedBox(
                                height: collapsedHeight,
                                width: double.infinity,
                                child: SingleChildScrollView(
                                  physics: const NeverScrollableScrollPhysics(),
                                  child: commentBody,
                                ),
                              ) :
                              commentBody,
                          ),
                        ),

                        if (expandedStatus == false)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            height: 60,
                            child: UnVisibleResponse(
                              onTap: () => expandedReplyNotifier.value = true,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: const BorderRadius.vertical(
                                    bottom: Radius.circular(12),
                                  ),
                                  gradient: LinearGradient(
                                    begin: Alignment.bottomCenter,
                                    end: Alignment.topCenter,
                                    colors: [
                                      palette.surface,
                                      palette.surface.withValues(alpha: 0.0),
                                    ],
                                  ),
                                ),
                                child: Align(
                                  alignment: Alignment.bottomCenter,
                                  child: Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: palette.accentSoft,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: readableColor.withValues(alpha: 0.45),
                                        ),
                                      ),
                                      child: ScalableText(
                                        '展开全文',
                                        style: TextStyle(
                                          fontSize: AppFontSize.s12,
                                          color: readableColor,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      ScalableText(
                        '发言已隐藏',
                        style: TextStyle(
                          fontSize: AppFontSize.s14,
                          color: palette.textSecondary,
                        ),
                      ),
                      ScalableText(
                        '原因: ${widget.epCommentData.state?.reason}',
                        style: TextStyle(
                          fontSize: AppFontSize.s12,
                          color: palette.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),

                Builder(
                  builder: (_) {
                    final List<String> indexParts =
                      widget.epCommentData.epCommentIndex?.split('-') ?? const [];
                    final int? commentIndex =
                      indexParts.isNotEmpty ? int.tryParse(indexParts.first) : null;
                    final int? replyIndex =
                      indexParts.length > 1 ? int.tryParse(indexParts.last) : null;

                    return Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Flexible(
                          child: CommentReaction(
                            animatedReactionsListKey: animatedTagsListKey,
                            themeColor: readableColor,
                            postCommentType: widget.postCommentType,
                            commentID: widget.epCommentData.commentID,
                            commentIndex: commentIndex,
                            replyIndex: replyIndex,
                            commentReactions: widget.epCommentData.commentReactions,
                            reactDataLikeNotifier: reactDataLikeNotifier,
                          ),
                        ),
                      ],
                    );
                  },
                ),

                if (widget.epCommentData.epCommentIndex?.contains('-') == true)
                  const SocialHubDivider(),
              ],
            ),
        ],
      ),
    );
  }
}
