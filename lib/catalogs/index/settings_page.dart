import 'dart:io';

import 'package:bangu_lite/catalogs/about_page.dart';
import 'package:bangu_lite/catalogs/network_config_page.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/general_content_header.dart';
import 'package:bangu_lite/widgets/components/lite_page_header.dart';
import 'package:bangu_lite/widgets/components/settings_tiles.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:ff_annotation_route_library/ff_annotation_route_library.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

export 'package:bangu_lite/widgets/components/settings_tiles.dart';

@FFRoute(name: 'settings')
class const SettingsPage({super.key}) extends StatefulWidget {
  @override
  State<SettingsPage> createState() => SettingsPageState();
}

class SettingsPageState extends State<SettingsPage> {
  SettingsSectionTab activeSection = SettingsSectionTab.general;

  void showResetConfigDialog() {
    final indexModel = context.read<IndexModel>();
    final palette = AppSurfacePalette.of(context);

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: palette.surface,
          title: ScalableText(
            '重置配置确认',
            style: TextStyle(color: palette.textPrimary),
          ),
          content: ScalableText(
            '要恢复默认配置吗',
            style: TextStyle(color: palette.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const ScalableText('取消'),
            ),
            TextButton(
              onPressed: () {
                indexModel.resetConfig();
                Navigator.of(dialogContext).pop();
              },
              child: const ScalableText('确认'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final double viewportWidth = MediaQuery.sizeOf(context).width;
    final bool isLandscape = viewportWidth >= kSettingsLandscapeBreakpoint;

    return Scaffold(
      backgroundColor: palette.canvas,
      body: Column(
        children: [
          LitePageHeaderBar(
            title: '设置',
            isLandscape: isLandscape,
            trailing: SettingsResetActionButton(
              isLandscape: isLandscape,
              onTap: showResetConfigDialog,
            ),
          ),

          Expanded(
            child:
              isLandscape ?
              SettingsLandscapeView(
                viewportWidth: viewportWidth,
                activeSection: activeSection,
                onSelectSection: (section) {
                  if (activeSection == section) return;
                  setState(() => activeSection = section);
                },
              ) :
              const SettingsPortraitView(),
          ),
        ],
      ),
    );
  }
}

/// 顶部栏右侧「恢复默认」操作按钮（桌面端图标+文案，移动端无边框图标按钮）。
class const SettingsResetActionButton({
  super.key,
  required final bool isLandscape,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    if (!isLandscape) {
      return GeneralContentHeaderIconButton(
        tooltip: '恢复默认',
        icon: Icons.refresh,
        onTap: onTap,
      );
    }

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        hoverColor: palette.subtle.withValues(alpha: 0.75),
        child: Padding(
          padding: PaddingH12V6,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Icon(Icons.refresh, size: 18, color: palette.textSecondary),
              ScalableText(
                '恢复默认',
                style: TextStyle(
                  fontSize: AppFontSize.s13,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 常规设置主体区块（外观 + 功能与存储，桌面与移动端复用）。
class const SettingsGeneralContent({
  super.key,
  required final bool isLandscape,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final double sectionSpacing = isLandscape ? 18 : 12;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: sectionSpacing,
      children: [
        SettingsSectionCard(
          icon: Icons.color_lens,
          title: '外观',
          isLandscape: isLandscape,
          children: [
            FontSizeTile(isLandscape: isLandscape),
            ColorThemeTile(isLandscape: isLandscape),
            ThemeModeTile(isLandscape: isLandscape),
          ],
        ),

        SettingsSectionCard(
          icon: Icons.settings,
          title: '功能与存储',
          isLandscape: isLandscape,
          children: [
            CommentImageLoadModeTile(isLandscape: isLandscape),
            if (!Platform.isIOS) const ImageStorageManageTile(),
            ClearCacheTile(isLandscape: isLandscape),
            UpdateAlertToggleTile(isLandscape: isLandscape),
            if (kDebugMode) const TestTile(),
          ],
        ),
      ],
    );
  }
}

/// 桌面端设置中心主视图：左侧导航与状态摘要 + 右侧主内容区原地切换。
class const SettingsLandscapeView({
  super.key,
  required final double viewportWidth,
  required final SettingsSectionTab activeSection,
  required final ValueChanged<SettingsSectionTab> onSelectSection,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final double horizontalPadding = indexHorizontalPadding(viewportWidth);
    final double bottomPadding = MediaQuery.paddingOf(context).bottom + 24;

    final Widget rightContent = switch (activeSection) {
      SettingsSectionTab.general => const SettingsGeneralContent(isLandscape: true),
      SettingsSectionTab.network => const NetworkConfigContent(isLandscape: true),
      SettingsSectionTab.about => const AboutContent(isLandscape: true),
    };

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 18,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 18, bottom: 24),
            child: SizedBox(
              width: kSettingsSidebarWidth,
              child: SettingsLeftNavigation(
                activeTab: activeSection,
                onSelectTab: onSelectSection,
              ),
            ),
          ),

          Expanded(
            child: EasyRefresh(
              child: SingleChildScrollView(
                key: ValueKey(activeSection),
                physics: const ClampingScrollPhysics(),
                padding: EdgeInsets.only(top: 18, bottom: bottomPadding),
                child: rightContent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 移动端设置中心主视图：外观 + 功能与存储 + 独立的网络入口卡与关于入口卡。
class const SettingsPortraitView({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final double bottomPadding = MediaQuery.paddingOf(context).bottom + 24;

    return EasyRefresh(
      child: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(12, 12, 12, bottomPadding),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            SettingsGeneralContent(isLandscape: false),

            AppSurfaceCard(
              radius: 18,
              padding: EdgeInsets.zero,
              elevated: true,
              child: NetworkConfigTile(),
            ),

            AppSurfaceCard(
              radius: 18,
              padding: EdgeInsets.zero,
              elevated: true,
              child: AboutTile(),
            ),
          ],
        ),
      ),
    );
  }
}
