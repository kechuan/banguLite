import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/custom_bbcode_tag.dart';
import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/proxy_cache.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/internal/utils/judge.dart';
import 'package:bangu_lite/models/informations/subjects/comment_details.dart';
import 'package:bangu_lite/models/informations/surf/user_details.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/custom_bbcode_text.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/dialogs/user_information_dialog.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_comment_action_button.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_user_avatar.dart';
import 'package:bangu_lite/widgets/fragments/comment_reaction.dart';
import 'package:bangu_lite/widgets/fragments/ep_comment_tile.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher_string.dart';

/// 帖子详情页双栏切换断点宽度。
const double kGeneralContentLandscapeBreakpoint = 860;

/// 帖子详情页桌面端右侧栏固定宽度。
const double kGeneralContentRailWidth = 316;

/// 根据 [PostCommentType] 解析帖子类型展示文案与配色。
({String label, Color bg, Color fg}) resolvePostTypeBadgeTone(
  PostCommentType postCommentType,
  AppSurfacePalette palette,
) {
  switch (postCommentType) {
    case PostCommentType.postGroupTopic:
    case PostCommentType.replyGroupTopic:
      return (label: '小组讨论', bg: palette.seaSoft, fg: palette.seaFg);
    case PostCommentType.postTopic:
    case PostCommentType.replyTopic:
      return (label: '条目讨论', bg: palette.amberSoft, fg: palette.amberFg);
    case PostCommentType.postBlog:
    case PostCommentType.replyBlog:
      return (label: '日志长评', bg: palette.rubySoft, fg: palette.rubyFg);
    case PostCommentType.postTimeline:
    case PostCommentType.replyTimeline:
      return (label: '时间线', bg: palette.machaSoft, fg: palette.machaFg);
    case PostCommentType.subjectComment:
    case PostCommentType.replyEpComment:
      return (label: '吐槽讨论', bg: palette.amberSoft, fg: palette.amberFg);
  }
}

/// 评论筛选选项的短描述（桌面右侧栏展示）。
String resolveCommentFilterSubtitle(
  BangumiCommentRelatedType type, {
  String? opDisplayName,
}) {
  switch (type) {
    case BangumiCommentRelatedType.normal:
      return '按楼层从早到晚';
    case BangumiCommentRelatedType.reversed:
      return '最新回复优先';
    case BangumiCommentRelatedType.author:
      return (opDisplayName != null && opDisplayName.isNotEmpty) ?
        '仅显示 $opDisplayName 的楼层' :
        '仅显示楼主的楼层';
    case BangumiCommentRelatedType.involved:
      return '包含我回复或被提及的楼层';
    case BangumiCommentRelatedType.id:
      return '精准定位楼层';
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

/// 帖子详情页顶部吸顶栏（占满整个窗口宽度，自动在宽屏与窄屏间切换）。
class const GeneralContentHeaderBar({
  super.key,
  required final String titleText,
  required final bool isLandscape,
  final String? webUrl,
  final VoidCallback? onReplyTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return PinnedFrostedHeader(
      showBottomBorder: false,
      padding: EdgeInsets.symmetric(
        horizontal: isLandscape ? 18 : 12,
        vertical: 6,
      ),
      child:
        isLandscape ?
        GeneralContentHeaderLandscape(
          titleText: titleText,
          webUrl: webUrl,
        ) :
        GeneralContentHeaderPortrait(
          titleText: titleText,
          webUrl: webUrl,
          onReplyTap: onReplyTap,
        ),
    );
  }
}

/// 桌面宽屏顶部栏：占满全宽，左侧返回 + 标题，右侧仅保留链接按钮。
class const GeneralContentHeaderLandscape({
  super.key,
  required final String titleText,
  final String? webUrl,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Row(
      spacing: 12,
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
              fontSize: AppFontSize.s17,
              color: palette.textPrimary,
            ),
          ),
        ),

        if (webUrl != null && webUrl!.isNotEmpty)
          GeneralContentLinkButton(webUrl: webUrl!),
      ],
    );
  }
}

/// 移动端窄屏顶部栏：左侧返回 + 标题，右侧「回复」胶囊 + 最右侧链接按钮。
class const GeneralContentHeaderPortrait({
  super.key,
  required final String titleText,
  final String? webUrl,
  final VoidCallback? onReplyTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final bool isLogined = context.watch<AccountModel>().isLogined();

    return Row(
      spacing: 6,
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
              fontSize: AppFontSize.s16,
              color: palette.textPrimary,
            ),
          ),
        ),

        if (onReplyTap != null)
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onReplyTap,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                height: 36,
                padding: PaddingH12,
                decoration: BoxDecoration(
                  color: isLogined ? palette.accent : palette.subtle,
                  borderRadius: BorderRadius.circular(18),
                  border: isLogined ? null : Border.all(color: palette.border),
                  boxShadow: isLogined ? palette.buttonShadow : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    Icon(
                      Icons.edit_outlined,
                      size: 18,
                      color: isLogined ? palette.onAccent : palette.textTertiary,
                    ),
                    ScalableText(
                      '回复',
                      style: TextStyle(
                        fontSize: AppFontSize.s13,
                        color: isLogined ? palette.onAccent : palette.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

        if (webUrl != null && webUrl!.isNotEmpty)
          GeneralContentLinkButton(webUrl: webUrl!),
      ],
    );
  }
}

/// 主楼 Hero 卡片（#1）：包含类型/来源徽章、完整标题、作者信息、正文、附图与贴条。
class const GeneralContentHeroCard({
  super.key,
  required final int contentID,
  required final String titleText,
  required final EpCommentDetails opCommentData,
  required final PostCommentType postCommentType,
  required final bool isLandscape,
  final String? sourceTitle,
  final VoidCallback? onSourceTap,
  final Color? readableThemeColor,
  final List<String>? trailingPhotos,
}) extends StatefulWidget {
  @override
  State<GeneralContentHeroCard> createState() => GeneralContentHeroCardState();
}

class GeneralContentHeroCardState extends State<GeneralContentHeroCard> {
  final GlobalKey<AnimatedListState> animatedTagsListKey = GlobalKey();
  final ValueNotifier<int> reactDataLikeNotifier = ValueNotifier(-1);

  @override
  void dispose() {
    reactDataLikeNotifier.dispose();
    super.dispose();
  }

  void handleOpSticker(int datalikeIndex) {
    final commentReactions = widget.opCommentData.commentReactions;
    if (commentReactions == null) return;

    final String currentUserName =
      AccountModel.loginedUserInformations.userInformation?.getName() ?? '';
    int repeatIndex = unExistID;

    final bool isReactionExist = commentReactions.keys.every(
      (currentDataLike) => currentDataLike == datalikeIndex,
    );

    commentReactions.entries.any((entry) {
      if (entry.value.any((name) => name == currentUserName)) {
        repeatIndex = entry.key;
        return true;
      }
      return false;
    });

    if (!isReactionExist) {
      if (repeatIndex != -1) {
        commentReactions.remove(repeatIndex);
        animatedTagsListKey.currentState?.removeItem(
          0,
          (_, animation) => FadeTransition(opacity: animation, child: const SizedBox.shrink()),
        );
      }

      WidgetsBinding.instance.addPostFrameCallback((_) {
        animatedTagsListKey.currentState?.insertItem(
          0,
          duration: const Duration(milliseconds: 300),
        );
      });
    } else if (repeatIndex == datalikeIndex) {
      commentReactions[datalikeIndex]?.remove(currentUserName);
      reactDataLikeNotifier.value = unExistID;
      return;
    }

    reactDataLikeNotifier.value = datalikeIndex;
    commentReactions[datalikeIndex] = {
      ...commentReactions[datalikeIndex] ?? {},
      currentUserName,
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final Color readableTone = palette.resolveReadableTone(widget.readableThemeColor);
    final typeTone = resolvePostTypeBadgeTone(widget.postCommentType, palette);
    final UserInformation? opUser = widget.opCommentData.userInformation;
    final String opSign = opUser?.sign?.trim() ?? '';
    final String trimmedSource = widget.sourceTitle?.trim() ?? '';
    final int commentStampSec = widget.opCommentData.commentTimeStamp ?? 0;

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
                        color: typeTone.bg,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: ScalableText(
                        typeTone.label,
                        style: TextStyle(
                          fontSize: AppFontSize.s12,
                          color: typeTone.fg,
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
                          borderRadius: BorderRadius.circular(18),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                            decoration: BoxDecoration(
                              color: palette.postInset,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color:
                                  widget.onSourceTap != null ?
                                  readableTone.withValues(alpha: 0.35) :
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
                                  readableTone :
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
                  color: readableTone.withValues(alpha: palette.isDark ? 0.22 : 0.14),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: ScalableText(
                  '#1',
                  style: TextStyle(
                    fontSize: AppFontSize.s13,
                    color: readableTone,
                  ),
                ),
              ),

              if (commentStampSec > 0)
                ScalableText(
                  covertDisplayRecordTime(commentStampSec),
                  style: TextStyle(
                    fontSize: AppFontSize.s13,
                    color: readableTone.withValues(alpha: 0.65),
                  ),
                ),

              BangumiCommentActionButton(
                contentID: widget.contentID,
                commentData: widget.opCommentData,
                postCommentType: widget.postCommentType,
                onSticker: handleOpSticker,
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
                  userInformation: opUser,
                  borderColor: readableTone,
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
                            opUser?.nickName ?? opUser?.userName ?? '未知作者',
                            style: TextStyle(
                              fontSize: AppFontSize.s16,
                              color: readableTone,
                            ),
                          ),

                          CommentAuthorRoleBadge(
                            authorType: BangumiCommentAuthorType.author,
                            accentOverride: widget.readableThemeColor,
                          ),

                          if (opUser?.userName != null)
                            ScalableText(
                              '@${opUser!.userName}',
                              style: TextStyle(
                                fontSize: AppFontSize.s13,
                                color: readableTone.withValues(alpha: 0.65),
                              ),
                            ),
                        ],
                      ),

                      if (opSign.isNotEmpty)
                        ScalableText(
                          opSign,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: AppFontSize.s13,
                            color: readableTone.withValues(alpha: 0.80),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SocialHubDivider(),

          SizedBox(
            width: double.infinity,
            child: Selector<IndexModel, Map<int, String>>(
              selector: (_, indexModel) => indexModel.userCommentMap,
              shouldRebuild: (previous, next) => previous != next,
              builder: (_, userCommentMap, _) {
                final String rawBody =
                  userCommentMap[widget.opCommentData.commentID] ??
                  widget.opCommentData.comment ??
                  '';

                if (rawBody.trim().isEmpty) {
                  return ScalableText(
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
          ),

          if (widget.trailingPhotos != null && widget.trailingPhotos!.isNotEmpty)
            Column(
              spacing: 12,
              children: [
                for (final photoUrl in widget.trailingPhotos!)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: CachedNetworkImage(
                      imageUrl: photoUrl,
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

          if (widget.opCommentData.commentReactions?.isNotEmpty == true)
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Flexible(
                  child: CommentReaction(
                    animatedReactionsListKey: animatedTagsListKey,
                    themeColor: readableTone,
                    postCommentType: widget.postCommentType,
                    commentID: widget.opCommentData.commentID,
                    commentReactions: widget.opCommentData.commentReactions,
                    reactDataLikeNotifier: reactDataLikeNotifier,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// 回复区顶栏：左侧「回复 + 数量胶囊」，右侧桌面显示当前筛选徽章，移动端提供下拉筛选胶囊。
class const GeneralContentRepliesHeader({
  super.key,
  required final int repliedCount,
  required final ValueNotifier<BangumiCommentRelatedType> commentFilterTypeNotifier,
  required final bool isLandscape,
  required final ValueChanged<BangumiCommentRelatedType> onFilterSelected,
  final Color? readableThemeColor,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final Color readableTone = palette.resolveReadableTone(readableThemeColor);

    return ValueListenableBuilder<BangumiCommentRelatedType>(
      valueListenable: commentFilterTypeNotifier,
      builder: (_, activeFilter, _) {
        return Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isLandscape ? 18 : 12,
            vertical: 12,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                spacing: 6,
                children: [
                  ScalableText(
                    '回复',
                    style: TextStyle(
                      fontSize: AppFontSize.s16,
                      color: palette.textPrimary,
                    ),
                  ),

                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: palette.subtle,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: ScalableText(
                      '$repliedCount',
                      style: TextStyle(
                        fontSize: AppFontSize.s12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),

              if (isLandscape)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: readableTone.withValues(alpha: palette.isDark ? 0.22 : 0.14),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: ScalableText(
                    '当前：${activeFilter.typeName}',
                    style: TextStyle(
                      fontSize: AppFontSize.s12,
                      color: readableTone,
                    ),
                  ),
                )
              else
                GeneralContentFilterPopupPill(
                  activeFilter: activeFilter,
                  readableTone: readableTone,
                  onSelected: onFilterSelected,
                ),
            ],
          ),
        );
      },
    );
  }
}

/// 移动端回复区下拉筛选胶囊。
class const GeneralContentFilterPopupPill({
  super.key,
  required final BangumiCommentRelatedType activeFilter,
  required final Color readableTone,
  required final ValueChanged<BangumiCommentRelatedType> onSelected,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final List<BangumiCommentRelatedType> selectableFilters = [
      BangumiCommentRelatedType.normal,
      BangumiCommentRelatedType.reversed,
      BangumiCommentRelatedType.author,
      BangumiCommentRelatedType.involved,
    ];

    return PopupMenuButton<BangumiCommentRelatedType>(
      tooltip: '评论筛选',
      initialValue: activeFilter,
      position: PopupMenuPosition.under,
      color: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: palette.border),
      ),
      itemBuilder: (_) {
        return selectableFilters.map((filter) {
          final bool isSelected = filter == activeFilter;
          return PopupMenuItem<BangumiCommentRelatedType>(
            value: filter,
            child: Row(
              spacing: 12,
              children: [
                Icon(
                  filter.icon,
                  size: 18,
                  color: isSelected ? readableTone : palette.textSecondary,
                ),
                ScalableText(
                  filter.typeName,
                  style: TextStyle(
                    fontSize: AppFontSize.s14,
                    fontWeight: isSelected ? FontWeight.bold : null,
                    color: isSelected ? readableTone : palette.textPrimary,
                  ),
                ),
              ],
            ),
          );
        }).toList();
      },
      onSelected: onSelected,
      child: Container(
        padding: PaddingH12V6,
        decoration: BoxDecoration(
          color: palette.postInset,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: palette.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            Icon(activeFilter.icon, size: 18, color: readableTone),
            ScalableText(
              activeFilter.typeName,
              style: TextStyle(
                fontSize: AppFontSize.s12,
                color: readableTone,
              ),
            ),
            Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: readableTone),
          ],
        ),
      ),
    );
  }
}

/// 桌面右侧栏上方卡片：楼主名片（复用 OP UserInformation，一键直达用户弹窗）。
class const GeneralContentAuthorCard({
  super.key,
  required final UserInformation? opUser,
  final Color? readableThemeColor,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    if (opUser == null) return const SizedBox.shrink();

    final palette = AppSurfacePalette.of(context);
    final Color readableTone = palette.resolveReadableTone(readableThemeColor);
    final String sign = opUser!.sign?.trim() ?? '';
    final String handle = opUser!.userName ?? '';
    final String metaLine =
      (handle.isNotEmpty && sign.isNotEmpty) ?
      '@$handle · $sign' :
      (handle.isNotEmpty ? '@$handle' : sign);

    return AppSurfaceCard(
      radius: 18,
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
                userInformation: opUser,
                borderColor: readableTone,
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
                            opUser!.nickName ?? opUser!.userName ?? '未知作者',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppFontSize.s15,
                              color: readableTone,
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
                          color: readableTone.withValues(alpha: 0.65),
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
                if (opUser!.userName == null) return;
                showUserInfomationDialog(context, opUser);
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
                    color: readableTone,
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

/// 桌面右侧栏下方卡片：评论筛选平铺列表 + 宽度对齐的扁平「回复本帖」按钮。
class const GeneralContentFilterRail({
  super.key,
  required final int repliedCount,
  required final ValueNotifier<BangumiCommentRelatedType> commentFilterTypeNotifier,
  required final ValueChanged<BangumiCommentRelatedType> onFilterSelected,
  required final VoidCallback onReplyTap,
  final String? opDisplayName,
  final Color? readableThemeColor,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final Color readableTone = palette.resolveReadableTone(readableThemeColor);
    final bool isLogined = context.watch<AccountModel>().isLogined();

    final List<BangumiCommentRelatedType> options = [
      BangumiCommentRelatedType.normal,
      BangumiCommentRelatedType.reversed,
      BangumiCommentRelatedType.author,
      BangumiCommentRelatedType.involved,
    ];

    return AppSurfaceCard(
      radius: 18,
      padding: Padding16,
      elevated: true,
      child: ValueListenableBuilder<BangumiCommentRelatedType>(
        valueListenable: commentFilterTypeNotifier,
        builder: (_, activeFilter, _) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ScalableText(
                    '评论筛选',
                    style: TextStyle(
                      fontSize: AppFontSize.s16,
                      color: palette.textPrimary,
                    ),
                  ),

                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: palette.subtle,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: ScalableText(
                      '$repliedCount 条回复',
                      style: TextStyle(
                        fontSize: AppFontSize.s12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),

              const SocialHubDivider(),

              Column(
                spacing: 6,
                children: [
                  for (final option in options)
                    GeneralContentFilterOptionTile(
                      option: option,
                      subtitle: resolveCommentFilterSubtitle(
                        option,
                        opDisplayName: opDisplayName,
                      ),
                      selected: activeFilter == option,
                      readableTone: readableTone,
                      onTap: () => onFilterSelected(option),
                    ),
                ],
              ),

              const SocialHubDivider(),

              SocialHubPrimaryButton(
                label: '回复本帖',
                icon: Icons.edit_outlined,
                expand: true,
                muted: !isLogined,
                onTap: onReplyTap,
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 桌面右侧栏单条筛选行（正序 / 倒序 / 只看楼主 / 与我相关）。
class const GeneralContentFilterOptionTile({
  super.key,
  required final BangumiCommentRelatedType option,
  required final String subtitle,
  required final bool selected,
  required final Color readableTone,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final Color activeBg = readableTone.withValues(alpha: palette.isDark ? 0.20 : 0.12);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: PaddingH12V6,
          decoration: BoxDecoration(
            color: selected ? activeBg : palette.postInset,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? readableTone : palette.border.withValues(alpha: 0.7),
            ),
          ),
          child: Row(
            spacing: 12,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: selected ? palette.cardSurface : palette.surface,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: selected ? readableTone : palette.border,
                  ),
                ),
                alignment: Alignment.center,
                child: Icon(
                  option.icon,
                  size: 18,
                  color: selected ? readableTone : palette.textSecondary,
                ),
              ),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    ScalableText(
                      option.typeName,
                      style: TextStyle(
                        fontSize: AppFontSize.s14,
                        fontWeight: selected ? FontWeight.bold : null,
                        color: selected ? readableTone : palette.textPrimary,
                      ),
                    ),
                    ScalableText(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppFontSize.s12,
                        color: palette.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),

              if (selected)
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: readableTone,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 帖子详情页桌面宽屏布局（拉宽窗口时左侧主阅读流保持与右侧栏及窗口边距并随窗口自适应变宽）。
class const GeneralContentLandscape({
  super.key,
  required final Widget mainScrollView,
  required final UserInformation? opUser,
  required final int repliedCount,
  required final ValueNotifier<BangumiCommentRelatedType> commentFilterTypeNotifier,
  required final ValueChanged<BangumiCommentRelatedType> onFilterSelected,
  required final VoidCallback onReplyTap,
  final Color? readableThemeColor,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 18,
        children: [
          Expanded(child: mainScrollView),

          SizedBox(
            width: kGeneralContentRailWidth,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(top: 18, bottom: 24),
              child: Column(
                spacing: 12,
                children: [
                  GeneralContentAuthorCard(
                    opUser: opUser,
                    readableThemeColor: readableThemeColor,
                  ),

                  GeneralContentFilterRail(
                    repliedCount: repliedCount,
                    commentFilterTypeNotifier: commentFilterTypeNotifier,
                    onFilterSelected: onFilterSelected,
                    onReplyTap: onReplyTap,
                    opDisplayName: opUser?.getName(),
                    readableThemeColor: readableThemeColor,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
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
