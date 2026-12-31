import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/lite_page_header.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/dialogs/new_update_dialog.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:ff_annotation_route_library/ff_annotation_route_library.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher_string.dart';

export 'package:bangu_lite/widgets/dialogs/new_update_dialog.dart' show showUpdateDialog;

/// 独立路由入口：关于 BanguLite 页面。
@FFRoute(name: 'about')
class const AboutPage({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final double viewportWidth = MediaQuery.sizeOf(context).width;
    final bool isLandscape = viewportWidth >= 860;
    final double horizontalPadding =
      isLandscape ? indexHorizontalPadding(viewportWidth) : 12;

    return Scaffold(
      backgroundColor: palette.canvas,
      body: Column(
        children: [
          LitePageHeaderBar(
            title: '关于 BanguLite',
            isLandscape: isLandscape,
          ),

          Expanded(
            child: EasyRefresh(
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  isLandscape ? 18 : 12,
                  horizontalPadding,
                  MediaQuery.paddingOf(context).bottom + 24,
                ),
                child: AboutContent(isLandscape: isLandscape),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 可嵌入桌面端设置右侧内容区或独立页的关于内容主体。
class const AboutContent({
  super.key,
  final bool isLandscape = false,
}) extends StatefulWidget {
  @override
  State<AboutContent> createState() => AboutContentState();
}

class AboutContentState extends State<AboutContent> {
  static const String issuesUrl =
    'https://github.com/${APPInformationRepository.author}/${APPInformationRepository.projectName}/issues';

  bool isCheckingUpdate = false;

  Future<void> checkForUpdate() async {
    if (isCheckingUpdate) return;
    isCheckingUpdate = true;

    final Color toasterColor = getCurrentThemeColor(context);
    fadeToaster(color: toasterColor, context: context, message: '检查中...');

    try {
      final latestRelease = await pullLatestRelease();
      if (!mounted) return;

      if (
        latestRelease == null ||
        latestRelease.hasErrors ||
        APPInformationRepository.version == latestRelease.tagName
      ) {
        fadeToaster(
          color: getCurrentThemeColor(context),
          context: context,
          message: '暂无更新',
        );
      } else {
        showUpdateDialog(context, latestRelease);
      }
    } finally {
      isCheckingUpdate = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final double sectionSpacing = widget.isLandscape ? 18 : 12;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: sectionSpacing,
      children: [
        AboutBrandCard(
          isLandscape: widget.isLandscape,
          onCheckUpdate: checkForUpdate,
        ),

        AppSurfaceCard(
          radius: 18,
          padding: Padding12,
          elevated: true,
          child: Column(
            children: [
              const AboutInfoTile(
                label: '作者',
                value: APPInformationRepository.author,
              ),

              const SocialHubDivider(),

              const AboutInfoTile(
                label: '版本号',
                value: 'v${APPInformationRepository.version}',
                highlightValue: true,
              ),

              const SocialHubDivider(),

              AboutActionTile(
                label: '检查更新',
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: palette.textTertiary,
                ),
                onTap: checkForUpdate,
              ),

              const SocialHubDivider(),

              AboutActionTile(
                label: '意见反馈',
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    ScalableText(
                      'GitHub Issues',
                      style: TextStyle(
                        fontSize: AppFontSize.s13,
                        color: palette.accent,
                      ),
                    ),
                    Icon(
                      Icons.open_in_new_rounded,
                      size: 18,
                      color: palette.accent,
                    ),
                  ],
                ),
                onTap: () => launchUrlString(issuesUrl),
              ),
            ],
          ),
        ),

        DecoratedBox(
          decoration: BoxDecoration(
            color: palette.postInset,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: palette.border),
          ),
          child: Padding(
            padding: widget.isLandscape ? const EdgeInsets.all(18) : Padding12,
            child: ScalableText(
              'BanguLite 是一款面向 Bangumi 番组计划的轻量跨平台客户端，支持放送表、筛选收藏、广场互动、代理与镜像站切换。',
              style: TextStyle(
                fontSize: AppFontSize.s12,
                color: palette.textSecondary,
                height: 1.5,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 品牌标识卡片（宽屏左右排布，窄屏居中纵向排布）。
class const AboutBrandCard({
  super.key,
  required final bool isLandscape,
  required final VoidCallback onCheckUpdate,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    final Widget appIcon = ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Image.asset(
        'assets/icons/icon.png',
        width: 72,
        height: 72,
        fit: BoxFit.cover,
      ),
    );

    final Widget versionBadge = DecoratedBox(
      decoration: BoxDecoration(
        color: palette.accentSoft,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: ScalableText(
          'v${APPInformationRepository.version}',
          style: TextStyle(
            fontSize: AppFontSize.s12,
            fontWeight: FontWeight.bold,
            color: palette.accent,
          ),
        ),
      ),
    );

    final Widget checkUpdateButton = Material(
      color: palette.accent,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onCheckUpdate,
        child: SizedBox(
          height: 42,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Center(
              child: ScalableText(
                '检查更新',
                style: TextStyle(
                  fontSize: AppFontSize.s14,
                  color: palette.onAccent,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return AppSurfaceCard(
      radius: 18,
      padding: isLandscape ? Padding24 : const EdgeInsets.all(18),
      elevated: true,
      child:
        isLandscape ?
        Row(
          spacing: 18,
          children: [
            appIcon,

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  Row(
                    spacing: 12,
                    children: [
                      ScalableText(
                        APPInformationRepository.projectName,
                        style: TextStyle(
                          fontSize: AppFontSize.s18,
                          color: palette.textPrimary,
                        ),
                      ),
                      versionBadge,
                    ],
                  ),

                  ScalableText(
                    'BanguLite, Lite to Surf Bangumi.',
                    style: TextStyle(
                      fontSize: AppFontSize.s13,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),

            checkUpdateButton,
          ],
        ) :
        Column(
          spacing: 12,
          children: [
            appIcon,

            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 6,
              children: [
                ScalableText(
                  APPInformationRepository.projectName,
                  style: TextStyle(
                    fontSize: AppFontSize.s18,
                    color: palette.textPrimary,
                  ),
                ),
                versionBadge,
              ],
            ),

            ScalableText(
              'BanguLite, Lite to Surf Bangumi.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: AppFontSize.s13,
                color: palette.textSecondary,
              ),
            ),

            SizedBox(
              width: double.infinity,
              child: checkUpdateButton,
            ),
          ],
        ),
    );
  }
}

class const AboutInfoTile({
  super.key,
  required final String label,
  required final String value,
  final bool highlightValue = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Padding(
      padding: Padding12,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: 12,
        children: [
          ScalableText(
            label,
            style: TextStyle(
              fontSize: AppFontSize.s15,
              color: palette.textPrimary,
            ),
          ),

          Flexible(
            child: ScalableText(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppFontSize.s14,
                fontWeight: highlightValue ? FontWeight.bold : null,
                color: highlightValue ? palette.accent : palette.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class const AboutActionTile({
  super.key,
  required final String label,
  required final Widget trailing,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: Padding12,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            spacing: 12,
            children: [
              ScalableText(
                label,
                style: TextStyle(
                  fontSize: AppFontSize.s15,
                  color: palette.textPrimary,
                ),
              ),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}
