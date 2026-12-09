import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/custom_bbcode_tag.dart';
import 'package:bangu_lite/internal/event_bus.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/informations/subjects/group_details.dart';
import 'package:bangu_lite/models/informations/subjects/group_topic_info.dart';
import 'package:bangu_lite/models/informations/surf/surf_timeline_details.dart';
import 'package:bangu_lite/models/providers/groups_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/models/providers/timeline_flow_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/custom_bbcode_text.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_user_avatar.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// 宽屏与窄屏卡片布局切换阈值（按卡片自身可用宽度判定）。
const double kTileWideLayoutThreshold = 520;

class const BangumiTimelineTile({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final SurfTimelineDetails surfTimelineDetails = context.watch<SurfTimelineDetails>();
    final BangumiTimelineTileUIConfig? uiConfig = context.read<BangumiTimelineTileUIConfig?>();
    final bool isRecordMode = uiConfig?.isRecordMode == true;
    final bool Function()? onInterception = uiConfig?.onInterception;
    final bool hideSource = uiConfig?.hideSource == true;
    final int? rank = uiConfig?.rank;
    final bool useInsetSurface = uiConfig?.useInsetSurface ?? !isRecordMode;
    final void Function(SurfTimelineDetails details)? onSourceTap = uiConfig?.onSourceTap;

    final palette = AppSurfacePalette.of(context);
    final Color insetTileColor = Color.lerp(
      palette.surface,
      palette.canvas,
      palette.isDark ? 0.55 : 0.45,
    )!;

    final Widget content = LayoutBuilder(
      builder: (context, constraints) {
        final bool isWide = constraints.maxWidth >= kTileWideLayoutThreshold;
        final EdgeInsetsGeometry tilePadding =
          useInsetSurface ?
          (isWide ? PaddingH16V12 : Padding12) :
          PaddingH6V12;

        return Padding(
          padding: tilePadding,
          child:
            isWide ?
            TimelineTileLandscape(
              details: surfTimelineDetails,
              isRecordMode: isRecordMode,
              hideSource: hideSource,
              rank: rank,
              onSourceTap: onSourceTap,
            ) :
            TimelineTilePortrait(
              details: surfTimelineDetails,
              isRecordMode: isRecordMode,
              hideSource: hideSource,
              rank: rank,
              onSourceTap: onSourceTap,
            ),
        );
      },
    );

    return RepaintBoundary(
      child: Material(
        color: useInsetSurface ? insetTileColor : Colors.transparent,
        shape:
          useInsetSurface ?
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(kSocialHubRadiusMd),
            side: BorderSide(color: palette.border.withValues(alpha: 0.55)),
          ) :
          null,
        clipBehavior: useInsetSurface ? Clip.antiAlias : Clip.none,
        child: InkWell(
          borderRadius: useInsetSurface ? BorderRadius.circular(kSocialHubRadiusMd) : null,
          hoverColor: palette.accentSoft.withValues(alpha: 0.35),
          splashColor: palette.accentSoft.withValues(alpha: 0.55),
          onTap: () => handleTileTap(context, surfTimelineDetails, onInterception),
          child: content,
        ),
      ),
    );
  }

  void handleTileTap(
    BuildContext context,
    SurfTimelineDetails surfTimelineDetails,
    bool Function()? onInterception,
  ) {
    if (onInterception?.call() == false) return;

    debugPrint(
      "timeline DetailID:${surfTimelineDetails.detailID} timelineType:${surfTimelineDetails.bangumiSurfTimelineType}",
    );

    switch (surfTimelineDetails.bangumiSurfTimelineType) {
      case BangumiSurfTimelineType.subject:
        if (surfTimelineDetails.commentDetails?.userInformation?.userID == null) {
          Navigator.pushNamed(
            context,
            Routes.subjectDetail,
            arguments: {"subjectID": surfTimelineDetails.detailID},
          );
        } else if (surfTimelineDetails.sourceTitle?.contains("[日志]") == true) {
          bus.emitAppRoute(
            '${BangumiWebUrls.userBlog(surfTimelineDetails.detailID ?? 0)}'
            '?sourceID=${surfTimelineDetails.sourceID}'
            '${surfTimelineDetails.sourceTitle != null ? "&sourceTitle=${surfTimelineDetails.sourceTitle}" : ""}',
          );
        } else {
          bus.emitAppRoute(
            '${BangumiWebUrls.subjectTopic(surfTimelineDetails.detailID ?? 0)}'
            '?sourceID=${surfTimelineDetails.sourceID}'
            '&topicTitle=${surfTimelineDetails.title}'
            '${surfTimelineDetails.sourceTitle != null ? "&sourceTitle=${surfTimelineDetails.sourceTitle}" : ""}',
          );
        }

      case BangumiSurfTimelineType.group:
        if (surfTimelineDetails.detailID != null) {
          Navigator.pushNamed(
            context,
            Routes.groupTopic,
            arguments: {
              "groupsModel": GroupsModel(subjectID: surfTimelineDetails.sourceID?.toString()),
              "groupTopicInfo": GroupTopicInfo(id: surfTimelineDetails.detailID)
                ..contentTitle = surfTimelineDetails.title,
              'sourceTitle': surfTimelineDetails.sourceTitle,
              "themeColor": getCurrentThemeColor(context),
            },
          );
        }

      default:
        break;
    }
  }
}

/// 帖子卡片桌面/横屏布局：左（序标 + 头像） · 中（标题 / 评分 / 引用 / 类型与来源） · 右（回复数 + 作者ID与时间）
class const TimelineTileLandscape({
  super.key,
  required final SurfTimelineDetails details,
  required final bool isRecordMode,
  required final bool hideSource,
  final int? rank,
  final void Function(SurfTimelineDetails details)? onSourceTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final String authorName = details.commentDetails?.userInformation?.nickName ?? '';
    final String displayTime = isRecordMode ? '' : covertDisplayRecordTime(details.updatedAt);
    final bool hasSourceMeta = !hideSource && shouldShowTimelineSourceRow(details);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (rank != null)
            Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: PaddingV6,
                child: SocialHubRankBadge(rank: rank!),
              ),
            ),

          Align(
            alignment: Alignment.topCenter,
            child: TimelineTileAvatar(details: details, size: 36),
          ),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 6,
              children: [
                TimelineTileTitle(details: details, fontSize: AppFontSize.s15),

                if (hasTimelineRating(details))
                  TimelineTileRatingRow(details: details),

                if (hasTimelineQuote(details))
                  TimelineTileQuoteBox(details: details, compact: false),

                if (hasSourceMeta)
                  TimelineTileSourceRow(details: details, onSourceTap: onSourceTap),
              ],
            ),
          ),

          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 220),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              spacing: 6,
              children: [
                if (details.replies != null)
                  SocialHubReplyPill(replies: details.replies!)
                else
                  const SizedBox.shrink(),

                if (authorName.isNotEmpty || displayTime.isNotEmpty)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      if (authorName.isNotEmpty)
                        Flexible(
                          child: ScalableText(
                            authorName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppFontSize.s12,
                              fontWeight: FontWeight.w500,
                              color: palette.textSecondary,
                            ),
                          ),
                        ),

                      if (displayTime.isNotEmpty)
                        ScalableText(
                          displayTime,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: AppFontSize.s12,
                            color: palette.textTertiary,
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 帖子卡片移动/竖屏双层布局：上（序标 + 头像 + 标题 + 回复胶囊） · 中（可选引用块） · 下（左类型来源，右作者与时间）
class const TimelineTilePortrait({
  super.key,
  required final SurfTimelineDetails details,
  required final bool isRecordMode,
  required final bool hideSource,
  final int? rank,
  final void Function(SurfTimelineDetails details)? onSourceTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final String authorName = details.commentDetails?.userInformation?.nickName ?? '';
    final String displayTime = isRecordMode ? '' : covertDisplayRecordTime(details.updatedAt);
    final bool hasSourceMeta = !hideSource && shouldShowTimelineSourceRow(details);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          spacing: 6,
          children: [
            if (rank != null)
              Padding(
                padding: PaddingV6,
                child: SocialHubRankBadge(rank: rank!, compact: true),
              ),

            TimelineTileAvatar(details: details, size: 30),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  TimelineTileTitle(details: details, fontSize: AppFontSize.s14),

                  if (hasTimelineRating(details))
                    TimelineTileRatingRow(details: details),
                ],
              ),
            ),

            if (details.replies != null)
              SocialHubReplyPill(replies: details.replies!, compact: true),
          ],
        ),

        if (hasTimelineQuote(details))
          TimelineTileQuoteBox(details: details, compact: true),

        if (hasSourceMeta || authorName.isNotEmpty || displayTime.isNotEmpty)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            spacing: 6,
            children: [
              if (hasSourceMeta)
                Flexible(
                  child: TimelineTileSourceRow(details: details, onSourceTap: onSourceTap),
                )
              else if (authorName.isNotEmpty)
                Flexible(
                  child: ScalableText(
                    authorName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppFontSize.s12,
                      fontWeight: FontWeight.w500,
                      color: palette.textSecondary,
                    ),
                  ),
                ),

              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  if (hasSourceMeta && authorName.isNotEmpty)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 120),
                      child: ScalableText(
                        authorName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppFontSize.s12,
                          fontWeight: FontWeight.w500,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),

                  if (displayTime.isNotEmpty)
                    ScalableText(
                      displayTime,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: AppFontSize.s12,
                        color: palette.textTertiary,
                      ),
                    ),
                ],
              ),
            ],
          ),
      ],
    );
  }
}

class const TimelineTileAvatar({
  super.key,
  required final SurfTimelineDetails details,
  required final double size,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: palette.border.withValues(alpha: 0.7)),
      ),
      child: ClipOval(
        child: BangumiUserAvatar(
          size: size,
          userInformation: details.commentDetails?.userInformation,
        ),
      ),
    );
  }
}

class const TimelineTileTitle({
  super.key,
  required final SurfTimelineDetails details,
  required final double fontSize,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return AdapterBBCodeText(
      data: details.title ?? '',
      stylesheet: appDefaultBBStyleSheet(
        context,
        fontSize: fontSize,
        textColor: palette.textPrimary,
        fontWeight: FontWeight.w600,
      ),
      maxLine: 3,
    );
  }
}

class const TimelineTileRatingRow({
  super.key,
  required final SurfTimelineDetails details,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final int rate = details.commentDetails?.rate ?? 0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(5, (scoreIndex) {
            final IconData starIcon;
            if (rate >= (scoreIndex + 1) * 2) {
              starIcon = Icons.star_rounded;
            } else if (rate == (scoreIndex * 2) + 1) {
              starIcon = Icons.star_half_rounded;
            } else {
              starIcon = Icons.star_outline_rounded;
            }

            return Icon(starIcon, size: 16, color: palette.amberFg);
          }),
        ),

        Container(
          padding: PaddingH6,
          decoration: BoxDecoration(
            color: palette.amberSoft,
            borderRadius: BorderRadius.circular(kSocialHubRadiusPill),
          ),
          child: ScalableText(
            '${rate.toDouble().toStringAsFixed(1)} 分',
            style: TextStyle(
              fontSize: AppFontSize.s12,
              fontWeight: FontWeight.w700,
              color: palette.amberFg,
            ),
          ),
        ),
      ],
    );
  }
}

class const TimelineTileQuoteBox({
  super.key,
  required final SurfTimelineDetails details,
  required final bool compact,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final Color barColor =
      details.bangumiSurfTimelineType == BangumiSurfTimelineType.timeline ?
      palette.machaFg :
      palette.accent;

    return Container(
      width: double.infinity,
      padding: PaddingH12V6,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(kSocialHubRadiusSm),
        border: Border.all(color: palette.border.withValues(alpha: 0.55)),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Container(
              width: 3,
              decoration: BoxDecoration(
                color: barColor,
                borderRadius: BorderRadius.circular(kSocialHubRadiusPill),
              ),
            ),

            Expanded(
              child: AdapterBBCodeText(
                data: details.commentDetails?.comment ?? '',
                stylesheet: appDefaultBBStyleSheet(
                  context,
                  richless: true,
                  fontSize: compact ? AppFontSize.s12 : AppFontSize.s13,
                  textColor: palette.textSecondary,
                ),
                maxLine: 3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class const TimelineTileSourceRow({
  super.key,
  required final SurfTimelineDetails details,
  final void Function(SurfTimelineDetails details)? onSourceTap,
}) extends StatelessWidget {
  void navigateToSource(BuildContext context) {
    if (details.sourceID == null) return;

    switch (details.bangumiSurfTimelineType) {
      case BangumiSurfTimelineType.subject:
        Navigator.pushNamed(
          context,
          Routes.subjectDetail,
          arguments: {"subjectID": details.sourceID},
        );

      case BangumiSurfTimelineType.group:
        final String? groupName = details.sourceID?.toString();
        final GroupInfo? cachedGroup =
          groupName != null ?
          context.read<TimelineFlowModel?>()?.groupInfoCache[groupName] :
          null;
        Navigator.pushNamed(
          context,
          Routes.groups,
          arguments: {
            "selectedGroupInfo": cachedGroup ?? (
              GroupInfo()
                ..groupName = groupName
                ..groupTitle = details.sourceTitle
            ),
          },
        );

      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final BangumiSurfTimelineType? type = details.bangumiSurfTimelineType;
    final String sourceTitle = details.sourceTitle?.trim() ?? '';
    final bool showTypeBadge =
      type != null && sourceTitle != BangumiPrivateHubType.email.typeName;

    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        if (showTypeBadge)
          SocialHubTypeBadge(timelineType: type),

        if (sourceTitle.isNotEmpty)
          Flexible(
            child: Material(
              color: palette.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(kSocialHubRadiusSm),
                side: BorderSide(color: palette.border.withValues(alpha: 0.45)),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap:
                  details.sourceID != null ?
                  () {
                    if (onSourceTap != null) {
                      onSourceTap!(details);
                    } else {
                      navigateToSource(context);
                    }
                  } :
                  null,
                child: Padding(
                  padding: PaddingH6,
                  child: ScalableText(
                    sourceTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppFontSize.s12,
                      fontWeight: FontWeight.w500,
                      color: palette.textSecondary,
                      height: 1.5,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

bool hasTimelineRating(SurfTimelineDetails details) {
  final int? rate = details.commentDetails?.rate;
  return rate != null && rate != 0;
}

bool hasTimelineQuote(SurfTimelineDetails details) {
  final String? comment = details.commentDetails?.comment;
  return comment != null && comment.trim().isNotEmpty;
}

bool shouldShowTimelineSourceRow(SurfTimelineDetails details) {
  final bool hasType = details.bangumiSurfTimelineType != null &&
    details.sourceTitle != BangumiPrivateHubType.email.typeName;
  final bool hasSource = details.sourceTitle?.trim().isNotEmpty == true;
  return hasType || hasSource;
}

class BangumiTimelineTileUIConfig({
  var bool? isRecordMode,
  var bool Function()? onInterception,
  var bool? hideSource,
  var int? rank,
  var bool? useInsetSurface,
  var void Function(SurfTimelineDetails details)? onSourceTap,
});
