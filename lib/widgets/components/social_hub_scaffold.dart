import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/models/informations/surf/surf_timeline_details.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_timeline_tile.dart';
import 'package:bangu_lite/widgets/fragments/refresh_indicator.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// 广场页面切换宽屏双栏与窄屏单栏的响应式断点。
const double kSocialHubWideBreakpoint = 840;

/// 宽屏右侧筛选/聚合侧栏宽度（时间线 / 热点话题）。
const double kSocialHubSidebarWidth = 316;

/// 宽屏左侧小组目录侧栏宽度。
const double kSocialHubGroupsSidebarWidth = 340;

/// 广场扁平主操作按钮高度。
const double kSocialHubActionHeight = 42;

/// 广场页面顶部导航栏高度。
const double kSocialHubAppBarHeight = 54;

/// 广场界面通用圆角规范。
const double kSocialHubRadiusSm = 6;
const double kSocialHubRadiusMd = 12;
const double kSocialHubRadiusPill = 18;

/// 列表追加分页数据后轻推滚动位置，提示用户下方已有新内容。
void nudgeScrollAfterAppend(ScrollController scrollController) {
  if (!scrollController.hasClients) return;
  final double recordOffset = scrollController.offset;
  if (recordOffset == 0) return;

  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!scrollController.hasClients) return;
    scrollController.animateTo(
      recordOffset + 3 * kToolbarHeight,
      duration: const Duration(milliseconds: 300),
      curve: Curves.ease,
    );
  });
}

/// 热帖回复数高亮阈值。
const int kSocialHubHotReplyThreshold = 20;

/// 广场顶栏切换顺序：时间线排第一位，依次为小组、热点话题。
const List<BangumiSocialHubType> kSocialHubSwitchOrder = [
  BangumiSocialHubType.timeline,
  BangumiSocialHubType.group,
  BangumiSocialHubType.trend,
];

/// 返回各广场模块对应的柔色底与语义前景色。
({Color backgroundColor, Color foregroundColor}) resolveSocialHubColor(
  BangumiSocialHubType hubType,
  AppSurfacePalette palette,
) {
  switch (hubType) {
    case BangumiSocialHubType.timeline:
      return (backgroundColor: palette.machaSoft, foregroundColor: palette.machaFg);
    case BangumiSocialHubType.group:
      return (backgroundColor: palette.seaSoft, foregroundColor: palette.seaFg);
    case BangumiSocialHubType.trend:
      return (backgroundColor: palette.rubySoft, foregroundColor: palette.rubyFg);
  }
}

/// 返回帖子来源类型对应的语义色标与显示标签。
({String label, Color backgroundColor, Color foregroundColor}) resolveTimelineTypeColor(
  BangumiSurfTimelineType type,
  AppSurfacePalette palette,
) {
  switch (type) {
    case BangumiSurfTimelineType.group:
      return (label: type.typeName, backgroundColor: palette.seaSoft, foregroundColor: palette.seaFg);
    case BangumiSurfTimelineType.subject:
      return (label: type.typeName, backgroundColor: palette.amberSoft, foregroundColor: palette.amberFg);
    case BangumiSurfTimelineType.timeline:
      return (label: type.typeName, backgroundColor: palette.machaSoft, foregroundColor: palette.machaFg);
    case BangumiSurfTimelineType.all:
      return (label: type.typeName, backgroundColor: palette.machaSoft, foregroundColor: palette.machaFg);
  }
}

/// 广场公共顶栏：
/// - 左侧：返回圆钮 · 语义图标徽章 · 页面标题
/// - 中/右：统一 `[时间线 | 小组 | 热点话题]` 切换胶囊
/// - 宽屏最右：仅保留刷新圆钮（不放发帖按钮）
class const SocialHubAppBar({
  super.key,
  required final BangumiSocialHubType activeHub,
  required final String title,
  final VoidCallback? onRefresh,
}) extends StatelessWidget implements PreferredSizeWidget {
  @override
  Size get preferredSize => const Size.fromHeight(kSocialHubAppBarHeight);

  void switchHub(BuildContext context, BangumiSocialHubType targetHub) {
    if (targetHub == activeHub) return;

    final String targetRoute = switch (targetHub) {
      BangumiSocialHubType.timeline => Routes.timeline,
      BangumiSocialHubType.group => Routes.groups,
      BangumiSocialHubType.trend => Routes.trendTopic,
    };

    Navigator.pushReplacementNamed(context, targetRoute);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final double width = MediaQuery.sizeOf(context).width;
    final bool isWide = width >= kSocialHubWideBreakpoint;

    return Material(
      color: palette.surface,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: palette.border.withValues(alpha: 0.75)),
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: kSocialHubAppBarHeight,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isWide ? indexHorizontalPadding(width) : 12,
              ),
              child:
                isWide ?
                SocialHubAppBarLandscape(
                  activeHub: activeHub,
                  title: title,
                  onSwitchHub: (hub) => switchHub(context, hub),
                  onRefresh: onRefresh,
                ) :
                SocialHubAppBarPortrait(
                  activeHub: activeHub,
                  title: title,
                  onSwitchHub: (hub) => switchHub(context, hub),
                ),
            ),
          ),
        ),
      ),
    );
  }
}

class const SocialHubAppBarLandscape({
  super.key,
  required final BangumiSocialHubType activeHub,
  required final String title,
  required final ValueChanged<BangumiSocialHubType> onSwitchHub,
  final VoidCallback? onRefresh,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 12,
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: SocialHubAppBarTitle(
              activeHub: activeHub,
              title: title,
              compact: false,
            ),
          ),
        ),

        SocialHubModeSwitcher(
          activeHub: activeHub,
          compact: false,
          onSwitchHub: onSwitchHub,
        ),

        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child:
              onRefresh != null ?
              SocialHubCircleButton(
                tooltip: '刷新内容',
                icon: Icons.refresh_rounded,
                onTap: onRefresh!,
              ) :
              const SizedBox.shrink(),
          ),
        ),
      ],
    );
  }
}

class const SocialHubAppBarPortrait({
  super.key,
  required final BangumiSocialHubType activeHub,
  required final String title,
  required final ValueChanged<BangumiSocialHubType> onSwitchHub,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      spacing: 6,
      children: [
        Expanded(
          child: SocialHubAppBarTitle(
            activeHub: activeHub,
            title: title,
            compact: true,
          ),
        ),

        SocialHubModeSwitcher(
          activeHub: activeHub,
          compact: true,
          onSwitchHub: onSwitchHub,
        ),
      ],
    );
  }
}

class const SocialHubAppBarTitle({
  super.key,
  required final BangumiSocialHubType activeHub,
  required final String title,
  required final bool compact,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final hubColors = resolveSocialHubColor(activeHub, palette);

    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: compact ? 6 : 12,
      children: [
        SocialHubCircleButton(
          tooltip: '返回',
          icon: Icons.arrow_back_rounded,
          compact: compact,
          iconColor: palette.textPrimary,
          onTap: () => Navigator.of(context).maybePop(),
        ),

        Container(
          width: compact ? 30 : 36,
          height: compact ? 30 : 36,
          decoration: BoxDecoration(
            color: hubColors.backgroundColor,
            borderRadius: BorderRadius.circular(kSocialHubRadiusSm),
          ),
          alignment: Alignment.center,
          child: Icon(
            activeHub.iconData,
            size: 18,
            color: hubColors.foregroundColor,
          ),
        ),

        Flexible(
          child: ScalableText(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compact ? AppFontSize.s16 : AppFontSize.s18,
              color: palette.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class const SocialHubModeSwitcher({
  super.key,
  required final BangumiSocialHubType activeHub,
  required final bool compact,
  required final ValueChanged<BangumiSocialHubType> onSwitchHub,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: palette.subtle,
        borderRadius: BorderRadius.circular(kSocialHubRadiusPill),
        border: Border.all(color: palette.border.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: compact ? 2 : 6,
        children: kSocialHubSwitchOrder.map((hub) {
          final bool active = hub == activeHub;
          final hubColors = resolveSocialHubColor(hub, palette);

          return Semantics(
            button: true,
            selected: active,
            label: hub.typeName,
            child: Tooltip(
              message: hub.typeName,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(kSocialHubRadiusPill),
                  onTap: () => onSwitchHub(hub),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    padding: compact ? Padding6 : PaddingH12V6,
                    decoration: BoxDecoration(
                      color: active ? palette.surface : Colors.transparent,
                      borderRadius: BorderRadius.circular(kSocialHubRadiusPill),
                      boxShadow: active ? palette.buttonShadow : null,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 6,
                      children: [
                        Icon(
                          hub.iconData,
                          size: 18,
                          color: active ? hubColors.foregroundColor : palette.textSecondary,
                        ),

                        if (!compact)
                          ScalableText(
                            hub.typeName,
                            style: TextStyle(
                              fontSize: AppFontSize.s14,
                              fontWeight: active ? FontWeight.bold : null,
                              color: active ? hubColors.foregroundColor : palette.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// 广场圆形轻投影图标按钮（返回 / 刷新）。
class const SocialHubCircleButton({
  super.key,
  required final String tooltip,
  required final IconData icon,
  required final VoidCallback onTap,
  final bool compact = false,
  final Color? iconColor,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final double size = compact ? 30 : 36;

    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: palette.buttonShadow,
          ),
          child: Material(
            color: palette.surface,
            shape: CircleBorder(side: BorderSide(color: palette.border)),
            child: InkWell(
              customBorder: const CircleBorder(),
              hoverColor: palette.accentSoft.withValues(alpha: 0.55),
              onTap: onTap,
              child: SizedBox(
                width: size,
                height: size,
                child: Icon(
                  icon,
                  size: 18,
                  color: iconColor ?? palette.textSecondary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 广场外层统一区块容器内使用的淡分割线。
class const SocialHubDivider({
  super.key,
  final Color? color,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Divider(
      height: 1,
      thickness: 1,
      color: color ?? palette.border.withValues(alpha: 0.6),
    );
  }
}

/// 帖子类型语义胶囊（小组 / 条目 / 时间线，支持按需覆盖显示文案如动画/游戏/书籍）。
class const SocialHubTypeBadge({
  super.key,
  required final BangumiSurfTimelineType timelineType,
  final String? labelOverride,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final typeBadge = resolveTimelineTypeColor(timelineType, palette);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: typeBadge.backgroundColor,
        borderRadius: BorderRadius.circular(kSocialHubRadiusPill),
      ),
      child: ScalableText(
        labelOverride ?? typeBadge.label,
        style: TextStyle(
          fontSize: AppFontSize.s12,
          color: typeBadge.foregroundColor,
          height: 1.2,
        ),
      ),
    );
  }
}

/// 回复数胶囊：热帖（>= 20）自动使用 Ruby 语义色高亮。
class const SocialHubReplyPill({
  super.key,
  required final int replies,
  final bool compact = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final bool isHot = replies >= kSocialHubHotReplyThreshold;
    final Color foregroundColor = isHot ? palette.rubyFg : palette.textSecondary;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 12, vertical: 3),
      decoration: BoxDecoration(
        color: isHot ? palette.rubySoft : palette.subtle,
        borderRadius: BorderRadius.circular(kSocialHubRadiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Icon(
            Icons.chat_bubble_rounded,
            size: 12,
            color: foregroundColor,
          ),

          ScalableText(
            '$replies',
            style: TextStyle(
              fontSize: AppFontSize.s12,
              fontWeight: isHot ? FontWeight.bold : null,
              color: foregroundColor,
              height: 1.15,
            ),
          ),
        ],
      ),
    );
  }
}

/// 热点话题热度序标（Top 1 Ruby / Top 2 Amber / Top 3 Sea / 其余中性）。
class const SocialHubRankBadge({
  super.key,
  required final int rank,
  final bool compact = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final ({Color backgroundColor, Color foregroundColor}) rankColors = switch (rank) {
      1 => (backgroundColor: palette.rubySoft, foregroundColor: palette.rubyFg),
      2 => (backgroundColor: palette.amberSoft, foregroundColor: palette.amberFg),
      3 => (backgroundColor: palette.seaSoft, foregroundColor: palette.seaFg),
      _ => (backgroundColor: palette.subtle, foregroundColor: palette.textSecondary),
    };
    final double size = compact ? 24 : 30;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: rankColors.backgroundColor,
        borderRadius: BorderRadius.circular(kSocialHubRadiusSm),
      ),
      alignment: Alignment.center,
      child: ScalableText(
        '$rank',
        style: TextStyle(
          fontSize: AppFontSize.s12,
          fontWeight: FontWeight.bold,
          color: rankColors.foregroundColor,
          height: 1.1,
        ),
      ),
    );
  }
}

/// 广场扁平主按钮（如时间线右侧等宽「发帖」按钮、小组「在此发帖」按钮）。
class const SocialHubPrimaryButton({
  super.key,
  required final String label,
  required final IconData icon,
  required final VoidCallback onTap,
  final bool expand = false,
  final bool compact = false,
  final double? radius,
  final bool useDisabledStyle = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final double resolvedRadius = radius ?? (expand ? kSocialHubRadiusMd : kSocialHubRadiusPill);
    final Color backgroundColor = useDisabledStyle ? palette.subtle : palette.accent;
    final Color foregroundColor = useDisabledStyle ? palette.textTertiary : palette.onAccent;

    final Widget button = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(resolvedRadius),
        border: useDisabledStyle ? Border.all(color: palette.border) : null,
        boxShadow: useDisabledStyle ? null : palette.buttonShadow,
      ),
      child: Material(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(resolvedRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: compact ? 36 : kSocialHubActionHeight,
            child: Padding(
              padding: compact ? PaddingH12 : PaddingH16,
              child: Row(
                mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 6,
                children: [
                  Icon(icon, size: 18, color: foregroundColor),

                  ScalableText(
                    label,
                    style: TextStyle(
                      fontSize: AppFontSize.s14,
                      color: foregroundColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// 广场页面统一响应式主体骨架（替代时间线 / 小组 / 热点三页重复的横竖屏壳）。
class const SocialHubBodyLayout({
  super.key,
  required final double viewportWidth,
  required final Widget feed,
  required final Widget sidebar,
  final Widget? landscapeHeader,
  final Widget? portraitHeader,
  final bool sidebarOnLeft = false,
  final double sidebarWidth = kSocialHubSidebarWidth,
  final bool stretchCrossAxis = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final bool isWide = viewportWidth >= kSocialHubWideBreakpoint;

    if (!isWide) {
      return Padding(
        padding: Padding12,
        child: AppSurfaceCard(
          padding: Padding12,
          elevated: true,
          child: Column(
            spacing: 12,
            children: [
              if (portraitHeader != null) ...[
                portraitHeader!,
                const SocialHubDivider(),
              ],
              Expanded(child: feed),
            ],
          ),
        ),
      );
    }

    final double hPad = indexHorizontalPadding(viewportWidth);
    final Widget mainCard = Expanded(
      child: AppSurfaceCard(
        padding: Padding16,
        elevated: true,
        child:
          landscapeHeader != null ?
          Column(
            spacing: 12,
            children: [
              landscapeHeader!,
              const SocialHubDivider(),
              Expanded(child: feed),
            ],
          ) :
          feed,
      ),
    );

    final Widget sideBox = SizedBox(
      width: sidebarWidth,
      child: sidebar,
    );

    return Padding(
      padding: EdgeInsetsDirectional.symmetric(horizontal: hPad) + PaddingV16,
      child: Row(
        crossAxisAlignment:
          stretchCrossAxis ?
          CrossAxisAlignment.stretch :
          CrossAxisAlignment.start,
        spacing: 24,
        children:
          sidebarOnLeft ?
          [sideBox, mainCard] :
          [mainCard, sideBox],
      ),
    );
  }
}

/// 广场统一帖子流容器（统一 EasyRefresh、AlwaysScrollableScrollPhysics 与空态样式）。
class const SocialHubFeedList({
  super.key,
  required final EasyRefreshController refreshController,
  required final ScrollController scrollController,
  required final List<SurfTimelineDetails> items,
  required final Future<void> Function() onRefresh,
  required final Future<void> Function() onLoadMore,
  final BangumiTimelineTileUIConfig? Function(int index, SurfTimelineDetails item)? tileConfigBuilder,
  final bool refreshOnStart = false,
  final bool isRefreshing = false,
  final String? emptySubtitle,
  final Axis? triggerAxis,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return EasyRefresh(
      controller: refreshController,
      scrollController: scrollController,
      triggerAxis: triggerAxis,
      header: const TextHeader(),
      footer: const TextFooter(),
      callRefreshOverOffset: 15,
      callLoadOverOffset: 15,
      refreshOnStart: refreshOnStart,
      onRefresh: onRefresh,
      onLoad: onLoadMore,
      child: ListView.separated(
        controller: scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 12),
        itemCount: items.isEmpty ? 1 : items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 6),
        itemBuilder: (_, index) {
          if (items.isEmpty) {
            if (isRefreshing) {
              return const SizedBox(height: 120);
            }

            return Padding(
              padding: PaddingV24,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    ScalableText(
                      '¯\\_(ツ)_/¯',
                      style: TextStyle(
                        fontSize: AppFontSize.s16,
                        color: palette.textSecondary,
                      ),
                    ),
                    if (emptySubtitle != null)
                      ScalableText(
                        emptySubtitle!,
                        style: TextStyle(
                          fontSize: AppFontSize.s12,
                          color: palette.textTertiary,
                        ),
                      ),
                  ],
                ),
              ),
            );
          }

          final SurfTimelineDetails item = items[index];
          final BangumiTimelineTileUIConfig? tileConfig = tileConfigBuilder?.call(index, item);

          if (tileConfig == null) {
            return Provider<SurfTimelineDetails>.value(
              value: item,
              child: const BangumiTimelineTile(),
            );
          }

          return MultiProvider(
            providers: [
              Provider<SurfTimelineDetails>.value(value: item),
              Provider<BangumiTimelineTileUIConfig>.value(value: tileConfig),
            ],
            child: const BangumiTimelineTile(),
          );
        },
      ),
    );
  }
}
