import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/bangumi_mirror.dart';
import 'package:bangu_lite/internal/custom_bbcode_tag.dart';
import 'package:bangu_lite/internal/proxy_cache.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/judge.dart';
import 'package:bangu_lite/models/informations/subjects/comment_details.dart';
import 'package:bangu_lite/models/informations/surf/user_details.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/custom_bbcode_text.dart';
import 'package:bangu_lite/widgets/components/general_content_filter_panel.dart';
import 'package:bangu_lite/widgets/components/general_content_header.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/dialogs/user_information_dialog.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_comment_action_button.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_user_avatar.dart';
import 'package:bangu_lite/widgets/fragments/comment_reaction.dart';
import 'package:bangu_lite/widgets/fragments/ep_comment_tile.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

export 'package:bangu_lite/widgets/components/general_content_filter_panel.dart';
export 'package:bangu_lite/widgets/components/general_content_header.dart';

/// 帖子详情页双栏切换断点宽度。
const double kGeneralContentLandscapeBreakpoint = 860;

/// 帖子详情页桌面端右侧栏固定宽度。
const double kGeneralContentSidebarWidth = 316;

/// 通用评论 / 主楼 BBCode 正文渲染器（自动响应当前用户在本地编辑后的评论覆盖）。
class const CommentBodyBBCode({
  super.key,
  required final int? commentID,
  required final String? fallbackBody,
  final Widget? emptyFallback,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return SizedBox(
      width: double.infinity,
      child: Selector<IndexModel, Map<int, String>>(
        selector: (_, indexModel) => indexModel.userCommentMap,
        shouldRebuild: (previous, next) => previous != next,
        builder: (_, userCommentMap, _) {
          final String rawBody = userCommentMap[commentID] ?? fallbackBody ?? '';

          if (rawBody.trim().isEmpty) {
            return emptyFallback ??
              ScalableText(
                '（无正文内容）',
                style: TextStyle(
                  fontSize: AppFontSize.s14,
                  color: palette.textTertiary,
                ),
              );
          }

          return AdapterBBCodeText(
            data: convertBangumiCommentSticker(rawBody),
            stylesheet: appDefaultBBStyleSheet(
              context,
              selectableText: true,
              fontSize: AppFontSize.s16,
              textColor: palette.textPrimary,
            ),
            errorBuilder: (_, _, _) => ScalableText(rawBody),
          );
        },
      ),
    );
  }
}

/// 主楼作者内容卡片（#1）：包含类型/来源徽章、完整标题、作者信息、正文、附图与贴条。
class const GeneralContentAuthorContentCard({
  super.key,
  required final int contentID,
  required final String titleText,
  required final EpCommentDetails authorCommentData,
  required final PostCommentType postCommentType,
  required final bool isLandscape,
  final String? sourceTitle,
  final VoidCallback? onSourceTap,
  final Color? readableThemeColor,
  final List<String>? trailingPhotos,
}) extends StatefulWidget {
  @override
  State<GeneralContentAuthorContentCard> createState() => GeneralContentAuthorContentCardState();
}

class GeneralContentAuthorContentCardState extends State<GeneralContentAuthorContentCard> {
  final ValueNotifier<int> reactDataLikeNotifier = ValueNotifier(unExistID);

  @override
  void dispose() {
    reactDataLikeNotifier.dispose();
    super.dispose();
  }

  void handleAuthorSticker(int datalikeIndex) {
    final Map<int, Set<String>> reactions = widget.authorCommentData.commentReactions ??= {};
    final String currentUserName =
      AccountModel.loginedUserInformations.userInformation?.getName() ?? '';

    final int nextSelected = applyCommentReactionToggle(
      reactions: reactions,
      targetDataLike: datalikeIndex,
      currentUserName: currentUserName,
    );

    if (reactDataLikeNotifier.value != nextSelected) {
      reactDataLikeNotifier.value = nextSelected;
    } else {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final Color readableColor = palette.resolveReadableColor(widget.readableThemeColor);
    final postTypeBadge = resolvePostTypeBadgeColor(widget.postCommentType, palette);
    final UserInformation? authorUser = widget.authorCommentData.userInformation;
    final String authorSign = authorUser?.sign?.trim() ?? '';
    final String trimmedSource = widget.sourceTitle?.trim() ?? '';
    final int commentStampSec = widget.authorCommentData.commentTimeStamp ?? 0;

    return AppSurfaceCard(
      radius: widget.isLandscape ? 18 : 12,
      padding: widget.isLandscape ? const EdgeInsets.all(18) : Padding12,
      elevated: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Row(
            spacing: 6,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                      decoration: BoxDecoration(
                        color: postTypeBadge.backgroundColor,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: ScalableText(
                        postTypeBadge.label,
                        style: TextStyle(
                          fontSize: AppFontSize.s12,
                          color: postTypeBadge.foregroundColor,
                        ),
                      ),
                    ),

                    if (trimmedSource.isNotEmpty) ...[
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: palette.textTertiary,
                      ),

                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: widget.onSourceTap,
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                            decoration: BoxDecoration(
                              color: palette.postInset,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color:
                                  widget.onSourceTap != null ?
                                  readableColor.withValues(alpha: 0.35) :
                                  palette.border,
                              ),
                            ),
                            child: ScalableText(
                              trimmedSource,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: AppFontSize.s12,
                                color:
                                  widget.onSourceTap != null ?
                                  readableColor :
                                  palette.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: readableColor.withValues(alpha: palette.isDark ? 0.22 : 0.14),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: ScalableText(
                  '#1',
                  style: TextStyle(
                    fontSize: AppFontSize.s13,
                    color: readableColor,
                  ),
                ),
              ),

              if (commentStampSec > 0)
                ScalableText(
                  covertDisplayRecordTime(commentStampSec),
                  style: TextStyle(
                    fontSize: AppFontSize.s13,
                    color: readableColor.withValues(alpha: 0.65),
                  ),
                ),

              BangumiCommentActionButton(
                contentID: widget.contentID,
                commentData: widget.authorCommentData,
                postCommentType: widget.postCommentType,
                onSticker: handleAuthorSticker,
              ),
            ],
          ),

          if (widget.titleText.trim().isNotEmpty)
            ScalableText(
              widget.titleText,
              style: TextStyle(
                fontSize: widget.isLandscape ? AppFontSize.s18 : AppFontSize.s17,
                color: palette.textPrimary,
                height: 1.35,
              ),
            ),

          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 54),
            child: Row(
              spacing: 12,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                BangumiUserAvatar(
                  size: widget.isLandscape ? 48 : 42,
                  userInformation: authorUser,
                  borderColor: readableColor,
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
                            authorUser?.nickName ?? authorUser?.userName ?? '未知作者',
                            style: TextStyle(
                              fontSize: AppFontSize.s16,
                              color: readableColor,
                            ),
                          ),

                          CommentAuthorRoleBadge(
                            authorType: BangumiCommentAuthorType.author,
                            accentOverride: widget.readableThemeColor,
                          ),

                          if (authorUser?.userName != null)
                            ScalableText(
                              '@${authorUser!.userName}',
                              style: TextStyle(
                                fontSize: AppFontSize.s13,
                                color: readableColor.withValues(alpha: 0.65),
                              ),
                            ),
                        ],
                      ),

                      if (authorSign.isNotEmpty)
                        ScalableText(
                          authorSign,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: AppFontSize.s13,
                            color: readableColor.withValues(alpha: 0.80),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SocialHubDivider(),

          CommentBodyBBCode(
            commentID: widget.authorCommentData.commentID,
            fallbackBody: widget.authorCommentData.comment,
          ),

          if (widget.trailingPhotos != null && widget.trailingPhotos!.isNotEmpty)
            Column(
              spacing: 12,
              children: [
                for (final photoUrl in widget.trailingPhotos!)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: CachedNetworkImage(
                      imageUrl: BangumiHostConfig.rewriteResourceUrl(photoUrl),
                      httpHeaders: HttpApiClient.browserHeader,
                      cacheManager: ProxyCacheManager.resolve(
                        useProxy: judgeIsProxyMode(context),
                        proxyAddress: HttpApiClient.currentProxyAddress,
                      ),
                    ),
                  ),
              ],
            ),

          if (widget.postCommentType == PostCommentType.replyBlog)
            Align(
              alignment: Alignment.centerRight,
              child: ScalableText(
                '*Blog页面 API暂不支持贴条数据',
                style: TextStyle(
                  color: palette.textTertiary,
                  fontSize: AppFontSize.s12,
                ),
              ),
            ),

          Align(
            alignment: Alignment.centerRight,
            child: CommentReaction(
              themeColor: readableColor,
              postCommentType: widget.postCommentType,
              commentID: widget.authorCommentData.commentID,
              commentReactions: widget.authorCommentData.commentReactions,
              reactDataLikeNotifier: reactDataLikeNotifier,
            ),
          ),
        ],
      ),
    );
  }
}

/// 桌面右侧栏上方卡片：楼主名片（复用作者 UserInformation，一键直达用户弹窗）。
class const GeneralContentAuthorInformationCard({
  super.key,
  required final UserInformation? authorUser,
  final Color? readableThemeColor,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    if (authorUser == null) return const SizedBox.shrink();

    final palette = AppSurfacePalette.of(context);
    final Color readableColor = palette.resolveReadableColor(readableThemeColor);
    final String sign = authorUser!.sign?.trim() ?? '';
    final String handle = authorUser!.userName ?? '';
    final String metaLine =
      (handle.isNotEmpty && sign.isNotEmpty) ?
      '@$handle · $sign' :
      (handle.isNotEmpty ? '@$handle' : sign);

    return AppSurfaceCard(
      radius: 16,
      padding: Padding16,
      elevated: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Row(
            spacing: 12,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              BangumiUserAvatar(
                size: 42,
                userInformation: authorUser,
                borderColor: readableColor,
              ),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Row(
                      spacing: 6,
                      children: [
                        Flexible(
                          child: ScalableText(
                            authorUser!.nickName ?? authorUser!.userName ?? '未知作者',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppFontSize.s15,
                              color: readableColor,
                            ),
                          ),
                        ),

                        CommentAuthorRoleBadge(
                          authorType: BangumiCommentAuthorType.author,
                          accentOverride: readableThemeColor,
                        ),
                      ],
                    ),

                    if (metaLine.isNotEmpty)
                      ScalableText(
                        metaLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppFontSize.s12,
                          color: readableColor.withValues(alpha: 0.65),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),

          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                if (authorUser!.userName == null) return;
                showUserInfomationDialog(context, authorUser);
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: double.infinity,
                padding: PaddingV6,
                decoration: BoxDecoration(
                  color: palette.postInset,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: palette.border),
                ),
                alignment: Alignment.center,
                child: ScalableText(
                  '查看 TA 的用户卡片 ›',
                  style: TextStyle(
                    fontSize: AppFontSize.s13,
                    color: readableColor,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 帖子详情与独立时间线吐槽共用的响应式双栏/单栏骨架。
class const GeneralContentTwoColumnLayout({
  super.key,
  required final bool isLandscape,
  required final Widget mainScrollView,
  required final List<Widget> sidebarChildren,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    if (!isLandscape) {
      return Padding(
        padding: PaddingH12,
        child: mainScrollView,
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 18,
        children: [
          Expanded(child: mainScrollView),

          SizedBox(
            width: kGeneralContentSidebarWidth,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(top: 18, bottom: 24),
              child: Column(
                spacing: 12,
                children: sidebarChildren,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 帖子详情页桌面宽屏布局（拉宽窗口时左侧主阅读流保持与右侧栏及窗口边距并随窗口自适应变宽）。
class const GeneralContentLandscape({
  super.key,
  required final Widget mainScrollView,
  required final UserInformation? authorUser,
  required final int repliedCount,
  required final ValueNotifier<BangumiCommentRelatedType> commentFilterTypeNotifier,
  required final ValueChanged<BangumiCommentRelatedType> onFilterSelected,
  required final VoidCallback onReplyTap,
  final Color? readableThemeColor,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return GeneralContentTwoColumnLayout(
      isLandscape: true,
      mainScrollView: mainScrollView,
      sidebarChildren: [
        GeneralContentAuthorInformationCard(
          authorUser: authorUser,
          readableThemeColor: readableThemeColor,
        ),

        GeneralContentFilterPanel(
          repliedCount: repliedCount,
          commentFilterTypeNotifier: commentFilterTypeNotifier,
          onFilterSelected: onFilterSelected,
          onReplyTap: onReplyTap,
          authorDisplayName: authorUser?.getName(),
          readableThemeColor: readableThemeColor,
        ),
      ],
    );
  }
}

/// 帖子详情页移动端窄屏单栏布局。
class const GeneralContentPortrait({
  super.key,
  required final Widget mainScrollView,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: PaddingH12,
      child: mainScrollView,
    );
  }
}
