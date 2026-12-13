import 'package:bangu_lite/internal/bangumi_define/content_status_const.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/bangumi_define/timeline_const.dart';
import 'package:bangu_lite/internal/custom_bbcode_tag.dart';
import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/mdi_extendsion_icons.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/informations/surf/timeline_details.dart';
import 'package:bangu_lite/models/informations/surf/user_details.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/custom_bbcode_text.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/dialogs/general_transition_dialog.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_user_avatar.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher_string.dart';

/// 从 [convertTimelineDescription] 生成的描述串中拆分出前置动作标签与剩余 BBCode 内容。
({String? actionLabel, String bodyBBCode}) splitTimelineActionAndBody(
  TimelineDetails timeline, {
  VoidCallback? onTimelineCommentParsed,
}) {
  final String fullDescription = convertTimelineDescription(
    timeline,
    onTimelineCommentParsed: onTimelineCommentParsed,
  ).trim();

  if (fullDescription.isEmpty) {
    return (actionLabel: null, bodyBBCode: '');
  }

  final int firstSpace = fullDescription.indexOf(' ');
  if (firstSpace > 0) {
    final String candidateAction = fullDescription.substring(0, firstSpace).trim();
    final String remainingBody = fullDescription.substring(firstSpace + 1).trim();
    if (
      candidateAction.isNotEmpty &&
      !candidateAction.contains('[') &&
      remainingBody.isNotEmpty
    ) {
      return (actionLabel: candidateAction, bodyBBCode: remainingBody);
    }
  }

  return (actionLabel: null, bodyBBCode: fullDescription);
}

/// 根据时间线结构化类别（优先 `catType`/`catAction`）解析用户动态微徽章配色。
({Color backgroundColor, Color foregroundColor}) resolveActivityBadgeColor(
  TimelineDetails timeline,
  AppSurfacePalette palette, {
  String? actionLabel,
}) {
  final int? catType = timeline.catType;
  final int? catAction = timeline.catAction;

  if (actionLabel != null && actionLabel.contains('撤销')) {
    return (backgroundColor: palette.rubySoft, foregroundColor: palette.rubyFg);
  }

  if (catType == TimelineCat.Daily.value) {
    return (backgroundColor: palette.machaSoft, foregroundColor: palette.machaFg);
  }

  if (catType == TimelineCat.Subject.value) {
    if (catAction == TimelineCatSubjectSingle.Dropped.value) {
      return (backgroundColor: palette.rubySoft, foregroundColor: palette.rubyFg);
    }
    if (
      catAction == TimelineCatSubjectSingle.WantToRead.value ||
      catAction == TimelineCatSubjectSingle.WantToWatch.value ||
      catAction == TimelineCatSubjectSingle.WantToListen.value ||
      catAction == TimelineCatSubjectSingle.WantToPlay.value ||
      catAction == TimelineCatSubjectSingle.Reading.value ||
      catAction == TimelineCatSubjectSingle.Watching.value ||
      catAction == TimelineCatSubjectSingle.Listening.value ||
      catAction == TimelineCatSubjectSingle.Playing.value ||
      catAction == TimelineCatSubjectSingle.OnHold.value
    ) {
      return (backgroundColor: palette.amberSoft, foregroundColor: palette.amberFg);
    }
    return (backgroundColor: palette.accentSoft, foregroundColor: palette.accent);
  }

  if (catType == TimelineCat.Progress.value) {
    if (catAction == TimelineCatProgress.Dropped.value) {
      return (backgroundColor: palette.rubySoft, foregroundColor: palette.rubyFg);
    }
    if (catAction == TimelineCatProgress.Completed.value) {
      return (backgroundColor: palette.machaSoft, foregroundColor: palette.machaFg);
    }
    if (catAction == TimelineCatProgress.WantToWatch.value) {
      return (backgroundColor: palette.amberSoft, foregroundColor: palette.amberFg);
    }
  }

  return (backgroundColor: palette.accentSoft, foregroundColor: palette.accent);
}

/// 用户弹窗头部：左侧圆形头像、中间共享手势的昵称/@ID、右上角纯文字「TA的主页」胶囊（无关闭按钮）。
class const UserDialogHeader({
  super.key,
  required final UserInformation? userInformation,
  required final bool isLandscape,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final String displayNick =
      userInformation?.nickName?.trim().isNotEmpty == true ?
      userInformation!.nickName!.trim() :
      (userInformation?.userName ?? 'no data');
    final String handleId = userInformation?.userName?.trim() ?? '';

    return Row(
      spacing: 12,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        BangumiUserAvatar(
          size: isLandscape ? 54 : 48,
          userInformation: userInformation,
          borderColor: palette.accent,
          enabledTap: false,
        ),

        Expanded(
          child: Tooltip(
            message: '轻点复制昵称，长按复制 ID',
            child: InkWell(
              onTap: () {
                Clipboard.setData(ClipboardData(text: displayNick));
                fadeToaster(
                  color: getCurrentThemeColor(context),
                  context: context,
                  message: '已复制用户昵称',
                );
              },
              onLongPress: () {
                if (handleId.isEmpty) return;
                Clipboard.setData(ClipboardData(text: handleId));
                fadeToaster(
                  color: getCurrentThemeColor(context),
                  context: context,
                  message: '已复制用户ID',
                );
              },
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    ScalableText(
                      displayNick,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: isLandscape ? AppFontSize.s18 : AppFontSize.s17,
                        color: palette.accent,
                      ),
                    ),

                    if (handleId.isNotEmpty)
                      ScalableText(
                        '@$handleId',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: isLandscape ? AppFontSize.s13 : AppFontSize.s12,
                          color: palette.accent.withValues(alpha: 0.65),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),

        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              if (handleId.isEmpty) return;
              launchUrlString(BangumiWebUrls.userTimeline(handleId));
            },
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: PaddingH12V6,
              decoration: BoxDecoration(
                color: palette.accentSoft,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: palette.accent),
              ),
              child: ScalableText(
                'TA的主页',
                style: TextStyle(
                  fontSize: AppFontSize.s13,
                  color: palette.accent,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 用户弹窗活跃时间行与等宽三项关系操作条（加好友 / 私信 / 拉黑）。
class const UserDialogRelationBar({
  super.key,
  required final UserInformation? userInformation,
  required final bool isLandscape,
  required final bool disabledActions,
  final int? latestTimelineCreatedAt,
}) extends StatelessWidget {
  static String formatJoinedText(int? joinedAtSec) {
    if (joinedAtSec == null || joinedAtSec <= 0) return '';
    final DateTime joinTime = DateTime.fromMillisecondsSinceEpoch(joinedAtSec * 1000);
    return '加入于 ${joinTime.year}-${convertDigitNumString(joinTime.month)}-${convertDigitNumString(joinTime.day)}';
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final accountModel = context.read<AccountModel>();
    final Color metaColor = Color.lerp(palette.textPrimary, palette.accent, 0.45)!;

    final String activeText =
      latestTimelineCreatedAt != null && latestTimelineCreatedAt! > 0 ?
      '${covertDisplayRecordTime(latestTimelineCreatedAt)} 来过' :
      '';

    final String joinedText = formatJoinedText(userInformation?.joinedAtTimeStamp);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        if (activeText.isNotEmpty || joinedText.isNotEmpty)
          Row(
            mainAxisAlignment:
              isLandscape ?
              MainAxisAlignment.start :
              MainAxisAlignment.spaceBetween,
            spacing: isLandscape ? 18 : 6,
            children: [
              if (activeText.isNotEmpty)
                ScalableText(
                  activeText,
                  style: TextStyle(
                    fontSize: AppFontSize.s13,
                    color: metaColor,
                  ),
                ),

              if (joinedText.isNotEmpty)
                ScalableText(
                  joinedText,
                  style: TextStyle(
                    fontSize: AppFontSize.s13,
                    color: metaColor,
                  ),
                ),
            ],
          ),

        Row(
          spacing: 6,
          children: [
            Expanded(
              child: UserDialogActionPill(
                label: '加好友',
                icon: MdiExtendsionIcons.accountPlusOutline,
                fill: palette.accentSoft,
                foreground: palette.accent,
                borderColor: palette.accent,
                disabled: disabledActions,
                onTap: () {
                  showTransitionAlertDialog(
                    context,
                    title: '发送好友请求',
                    content: '确定对用户 ${userInformation?.getName()} 发送好友请求吗?',
                    confirmAction: () async {
                      final Color snackColor = getCurrentThemeColor(context);
                      void invokeAsyncSnacker(String message) => showRequestSnackBar(
                        message: message,
                        backgroundColor: snackColor,
                      );

                      final bool status = await accountModel.userRelationAction(
                        userInformation?.userName,
                        fallbackAction: invokeAsyncSnacker,
                      );
                      if (status) invokeAsyncSnacker('已发送好友请求');
                    },
                  );
                },
              ),
            ),

            Expanded(
              child: UserDialogActionPill(
                label: '私信',
                icon: Icons.email_outlined,
                fill: palette.postInset,
                foreground: palette.textSecondary,
                borderColor: palette.border,
                disabled: disabledActions,
                onTap: () {
                  fadeToaster(
                    color: getCurrentThemeColor(context),
                    context: context,
                    message: '暂未开放',
                  );
                },
              ),
            ),

            Expanded(
              child: UserDialogActionPill(
                label: '拉黑',
                icon: Icons.no_accounts_outlined,
                fill: palette.rubySoft,
                foreground: palette.rubyFg,
                borderColor: palette.rubyFg.withValues(alpha: palette.isDark ? 0.35 : 0.25),
                disabled: disabledActions,
                onTap: () {
                  showTransitionAlertDialog(
                    context,
                    title: '拉黑用户',
                    content: '确定拉入用户 ${userInformation?.getName()} 进黑名单吗?',
                    confirmAction: () async {
                      final Color toastColor = getCurrentThemeColor(context);
                      void invokeAsyncToaster(String message) {
                        if (!context.mounted) return;
                        fadeToaster(
                          color: toastColor,
                          context: context,
                          message: message,
                        );
                      }

                      final bool result = await accountModel.userRelationAction(
                        userInformation?.userName,
                        relationType: UserRelationsActionType.block,
                        fallbackAction: invokeAsyncToaster,
                      );
                      if (result) invokeAsyncToaster('拉黑成功');
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// 用户弹窗关系操作胶囊按钮（支持未登录/本人灰态禁用）。
class const UserDialogActionPill({
  super.key,
  required final String label,
  required final IconData icon,
  required final Color fill,
  required final Color foreground,
  required final Color borderColor,
  required final bool disabled,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final Color foregroundColor =
      disabled ?
      palette.textTertiary.withValues(alpha: 0.65) :
      foreground;

    final Widget pillBody = Container(
      padding: Padding6,
      decoration: BoxDecoration(
        color: disabled ? palette.subtle : fill,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: disabled ? palette.border.withValues(alpha: 0.6) : borderColor,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 6,
        children: [
          Icon(icon, size: 18, color: foregroundColor),
          Flexible(
            child: ScalableText(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppFontSize.s13,
                color: foregroundColor,
              ),
            ),
          ),
        ],
      ),
    );

    if (disabled) {
      return Tooltip(
        message: '登录并查看他人主页时可用',
        child: pillBody,
      );
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: pillBody,
      ),
    );
  }
}

/// 5 列收藏统计条（想看 / 看过 / 在看 / 搁置 / 抛弃）。
class const UserDialogStatsBar({
  super.key,
  required final List<int> statCounts,
  required final bool isLandscape,
}) extends StatelessWidget {
  static Color resolveStatColor(AppSurfacePalette palette, StarType starType, int count) {
    if (count <= 0) return palette.textTertiary;
    switch (starType) {
      case StarType.want:
        return palette.amberFg;
      case StarType.watched:
        return palette.accent;
      case StarType.watching:
        return palette.machaFg;
      case StarType.delay:
        return palette.textSecondary;
      case StarType.deprecated:
        return palette.rubyFg;
      case StarType.none:
        return palette.textTertiary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final int starTypeCount = StarType.values.length - 1;

    return Container(
      width: double.infinity,
      padding: PaddingH6V12,
      decoration: BoxDecoration(
        color: palette.postInset,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border.withValues(alpha: 0.75)),
      ),
      child: Row(
        children: [
          for (int index = 0; index < starTypeCount; index++)
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 2,
                children: [
                  ScalableText(
                    '${index < statCounts.length ? statCounts[index] : 0}',
                    style: TextStyle(
                      fontSize: isLandscape ? AppFontSize.s17 : AppFontSize.s16,
                      fontWeight: FontWeight.bold,
                      color: resolveStatColor(
                        palette,
                        StarType.values[index],
                        index < statCounts.length ? statCounts[index] : 0,
                      ),
                    ),
                  ),

                  ScalableText(
                    StarType.values[index].starTypeName,
                    style: TextStyle(
                      fontSize: AppFontSize.s12,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 最近动态内嵌滚动流（纯左侧标题「最近动态」，无右侧数量角标）。
class const UserDialogActivityList({
  super.key,
  required final List<TimelineDetails> timelineActions,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final Color timeTextColor = Color.lerp(palette.textSecondary, palette.accent, 0.55)!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        ScalableText(
          '最近动态',
          style: TextStyle(
            fontSize: AppFontSize.s16,
            color: palette.textPrimary,
          ),
        ),

        Expanded(
          child: Container(
            width: double.infinity,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: palette.postInset,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: palette.border.withValues(alpha: 0.75)),
            ),
            child:
              timelineActions.isEmpty ?
              Center(
                child: ScalableText(
                  '暂无公开动态',
                  style: TextStyle(
                    fontSize: AppFontSize.s13,
                    color: palette.textTertiary,
                  ),
                ),
              ) :
              ListView.separated(
                padding: EdgeInsets.zero,
                itemCount: timelineActions.length,
                separatorBuilder: (_, _) => const SocialHubDivider(),
                itemBuilder: (_, index) {
                  final TimelineDetails timeline = timelineActions[index];
                  final parsed = splitTimelineActionAndBody(timeline);

                  final ({Color backgroundColor, Color foregroundColor})? badgeColors =
                    parsed.actionLabel != null ?
                    resolveActivityBadgeColor(
                      timeline,
                      palette,
                      actionLabel: parsed.actionLabel,
                    ) :
                    null;

                  return Padding(
                    padding: Padding12,
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 6,
                          children: [
                            ScalableText(
                              covertDisplayRecordTime(timeline.timelineCreatedAt),
                              style: TextStyle(
                                fontSize: AppFontSize.s12,
                                color: timeTextColor,
                              ),
                            ),

                            if (parsed.actionLabel != null && badgeColors != null)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                decoration: BoxDecoration(
                                  color: badgeColors.backgroundColor,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: ScalableText(
                                  parsed.actionLabel!,
                                  style: TextStyle(
                                    fontSize: AppFontSize.s12,
                                    color: badgeColors.foregroundColor,
                                  ),
                                ),
                              ),
                          ],
                        ),

                        AdapterBBCodeText(
                          data: parsed.bodyBBCode,
                          stylesheet: appDefaultBBStyleSheet(
                            context,
                            fontSize: AppFontSize.s13,
                            textColor: palette.textPrimary,
                            underlineLinks: false,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
          ),
        ),
      ],
    );
  }
}
