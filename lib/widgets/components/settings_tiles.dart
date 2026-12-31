import 'dart:io';

import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/catalogs/test_page.dart';
import 'package:bangu_lite/hive/config_model.dart';
import 'package:bangu_lite/internal/bangumi_mirror.dart';
import 'package:bangu_lite/internal/event_bus.dart';
import 'package:bangu_lite/internal/hive.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/color_palette.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/components/transition_container.dart';
import 'package:bangu_lite/widgets/dialogs/initial_image_storage_dialog.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:bangu_lite/widgets/fragments/unvisible_response.dart';
import 'package:docman/docman.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher_string.dart';

/// 设置页切换宽屏左导航右内容布局的断点宽度。
const double kSettingsLandscapeBreakpoint = 860;

/// 桌面端设置中心左侧导航栏固定宽度。
const double kSettingsSidebarWidth = 264;

/// 桌面端设置中心左侧导航分栏枚举。
enum SettingsSectionTab(
  final String label,
  final String? subtitle,
  final IconData icon,
) {
  general('常规设置', '外观、缓存与行为', Icons.settings),
  network('网络与镜像', '代理、镜像与测速', Icons.wifi),
  about('关于 BanguLite', null, Icons.info_outline);
}

/// 移动端网络入口状态徽章类型。
enum SettingsNetworkBadge(
  final String label,
) {
  proxy('代理'),
  mirror('镜像'),
  direct('直连');
}

/// 根据当前配置解析移动端「代理配置与连通性测试」入口尾部展示的状态徽章列表。
List<SettingsNetworkBadge> resolveSettingsNetworkBadges(AppConfig config) {
  final List<SettingsNetworkBadge> badges = [];

  if (config.isProxyMode == true) {
    badges.add(SettingsNetworkBadge.proxy);
  }

  if (config.isMirrorMode == true) {
    badges.add(SettingsNetworkBadge.mirror);
  }

  if (badges.isEmpty) {
    badges.add(SettingsNetworkBadge.direct);
  }

  return badges;
}

/// 解析桌面端侧栏底部摘要展示的当前镜像站状态文本。
String resolveMirrorStatusText(AppConfig config) {
  if (config.isMirrorMode != true) return '官方源';

  final String mode = (config.bangumiMirrorMode ?? '').trim();
  if (mode == BangumiHostConfig.customMode) {
    final String custom = (config.customMirrorDomain ?? '').trim();
    return custom.isNotEmpty ? custom : '自定义镜像';
  }

  if (mode.isNotEmpty) return mode;
  return BangumiHostConfig.activeMirror?.baseDomain ?? '已开启';
}

/// 解析桌面端侧栏底部摘要展示的当前代理状态文本。
String resolveProxyStatusText(AppConfig config) {
  if (config.isProxyMode != true) return '未开启';

  final String stored = (config.currentProxyAddress ?? '').trim();
  final String active =
    stored.isNotEmpty ? stored : HttpApiClient.currentProxyAddress.trim();

  return active.isNotEmpty ? active : '已开启';
}

bool resolveSettingsLandscape(BuildContext context, bool? override) {
  return override ?? (MediaQuery.sizeOf(context).width >= kSettingsLandscapeBreakpoint);
}

/// 设置页圆角分组卡片，统一头部标题行与内部分割线。
class const SettingsSectionCard({
  super.key,
  required final IconData icon,
  required final String title,
  required final List<Widget> children,
  final bool? isLandscape,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final bool wide = resolveSettingsLandscape(context, isLandscape);

    return AppSurfaceCard(
      radius: 18,
      padding: wide ? const EdgeInsets.all(18) : Padding12,
      elevated: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              spacing: 6,
              children: [
                Icon(icon, size: 18, color: palette.accent),
                ScalableText(
                  title,
                  style: TextStyle(
                    fontSize: AppFontSize.s14,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),

          const SocialHubDivider(),

          for (int index = 0; index < children.length; index++) ...[
            if (index > 0) const SocialHubDivider(),
            children[index],
          ],
        ],
      ),
    );
  }
}

/// 设置页统一分段胶囊选择器（用于文字大小与明亮模式切换）。
class const SettingsSegmentedControl({
  super.key,
  required final int selectedIndex,
  required final List<String> labels,
  required final ValueChanged<int> onSelected,
  final bool expand = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    Widget buildSegment(int index) {
      final bool active = index == selectedIndex;

      final Widget segment = Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => onSelected(index),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            height: 36,
            padding: expand ? EdgeInsets.zero : PaddingH12,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? palette.surface : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              boxShadow: active ? palette.buttonShadow : null,
            ),
            child: ScalableText(
              labels[index],
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppFontSize.s13,
                fontWeight: active ? FontWeight.bold : null,
                color: active ? palette.accent : palette.textSecondary,
              ),
            ),
          ),
        ),
      );

      return expand ? Expanded(child: segment) : segment;
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: palette.subtle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border.withValues(alpha: 0.65)),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        spacing: 2,
        children: List.generate(labels.length, buildSegment),
      ),
    );
  }
}

/// 桌面端设置中心左侧导航面板（含 3 个分类项 + 底部代理/镜像双行状态摘要）。
class const SettingsLeftNavigation({
  super.key,
  required final SettingsSectionTab activeTab,
  required final ValueChanged<SettingsSectionTab> onSelectTab,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return AppSurfaceCard(
      radius: 18,
      padding: Padding12,
      elevated: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          for (final tab in SettingsSectionTab.values)
            SettingsLeftNavigationItem(
              tab: tab,
              selected: tab == activeTab,
              onTap: () => onSelectTab(tab),
            ),

          const Padding(
            padding: PaddingV6,
            child: SocialHubDivider(),
          ),

          const SettingsNetworkStatusSummary(),
        ],
      ),
    );
  }
}

/// 桌面端左侧导航单项（关于页不显示副标题，网络与镜像不显示尾部胶囊）。
class const SettingsLeftNavigationItem({
  super.key,
  required final SettingsSectionTab tab,
  required final bool selected,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Material(
      color: selected ? palette.accentSoft : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: palette.subtle.withValues(alpha: 0.65),
        child: Padding(
          padding: Padding12,
          child: Row(
            spacing: 12,
            children: [
              Icon(
                tab.icon,
                size: 18,
                color: selected ? palette.accent : palette.textSecondary,
              ),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    ScalableText(
                      tab.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppFontSize.s14,
                        fontWeight: selected ? FontWeight.bold : null,
                        color: selected ? palette.accent : palette.textPrimary,
                      ),
                    ),

                    if (tab.subtitle != null)
                      ScalableText(
                        tab.subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppFontSize.s12,
                          color:
                            selected ? palette.textSecondary : palette.textTertiary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 桌面端侧栏底部网络状态摘要卡（仅展示代理状态与镜像站状态 2 行）。
class const SettingsNetworkStatusSummary({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Selector<IndexModel, (bool, String, bool, String, String)>(
      selector: (_, model) => (
        model.userConfig.isProxyMode ?? false,
        model.userConfig.currentProxyAddress ?? '',
        model.userConfig.isMirrorMode ?? false,
        model.userConfig.bangumiMirrorMode ?? '',
        model.userConfig.customMirrorDomain ?? '',
      ),
      builder: (context, _, _) {
        final config = context.read<IndexModel>().userConfig;
        final bool proxyEnabled = config.isProxyMode == true;
        final bool mirrorEnabled = config.isMirrorMode == true;
        final String proxyLabel = resolveProxyStatusText(config);
        final String mirrorLabel = resolveMirrorStatusText(config);

        return DecoratedBox(
          decoration: BoxDecoration(
            color: palette.postInset,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: palette.border),
          ),
          child: Padding(
            padding: Padding12,
            child: Column(
              spacing: 6,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  spacing: 6,
                  children: [
                    ScalableText(
                      '代理状态',
                      style: TextStyle(
                        fontSize: AppFontSize.s12,
                        color: palette.textTertiary,
                      ),
                    ),
                    Flexible(
                      child: ScalableText(
                        proxyLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppFontSize.s12,
                          color: proxyEnabled ? palette.machaFg : palette.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  spacing: 6,
                  children: [
                    ScalableText(
                      '镜像站状态',
                      style: TextStyle(
                        fontSize: AppFontSize.s12,
                        color: palette.textTertiary,
                      ),
                    ),
                    Flexible(
                      child: ScalableText(
                        mirrorLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppFontSize.s12,
                          color:
                            mirrorEnabled ? palette.accent : palette.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 布尔开关设置行。
class const SettingsSwitchTile({
  super.key,
  required final IconData icon,
  required final String title,
  required final bool? Function(IndexModel model) selector,
  required final void Function(IndexModel model, bool value) onChanged,
  final String? subtitle,
  final bool defaultValue = true,
  final bool? isLandscape,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final indexModel = context.read<IndexModel>();
    final bool wide = resolveSettingsLandscape(context, isLandscape);

    return Padding(
      padding: PaddingV12,
      child: Selector<IndexModel, bool?>(
        selector: (_, model) => selector(model),
        builder: (_, enabled, _) {
          return Row(
            spacing: 12,
            children: [
              Icon(icon, size: 18, color: palette.textSecondary),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    ScalableText(
                      title,
                      style: TextStyle(
                        fontSize: AppFontSize.s15,
                        color: palette.textPrimary,
                      ),
                    ),

                    if (wide && subtitle != null)
                      ScalableText(
                        subtitle!,
                        style: TextStyle(
                          fontSize: AppFontSize.s12,
                          color: palette.textTertiary,
                        ),
                      ),
                  ],
                ),
              ),

              Switch(
                value: enabled ?? defaultValue,
                onChanged: (value) => onChanged(indexModel, value),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 页面跳转设置行（用于移动端进入网络配置或关于二级页）。
class const SettingsNavigationTile({
  super.key,
  required final IconData icon,
  required final String title,
  required final VoidCallback onTap,
  final Widget? trailing,
  final EdgeInsetsGeometry padding = PaddingV12,
  final double? minHeight,
  final double borderRadius = 12,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    Widget content = Padding(
      padding: padding,
      child: Row(
        spacing: 12,
        children: [
          Icon(icon, size: 18, color: palette.textSecondary),

          Expanded(
            child: ScalableText(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppFontSize.s15,
                color: palette.textPrimary,
              ),
            ),
          ),

          ?trailing,

          Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: palette.textTertiary,
          ),
        ],
      ),
    );

    if (minHeight != null) {
      content = ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight!),
        child: content,
      );
    }

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(borderRadius),
        child: content,
      ),
    );
  }
}

/// 文字大小设置项（宽屏同行右置分段，窄屏上标题+百分比下撑满分段）。
class const FontSizeTile({
  super.key,
  final bool? isLandscape,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final indexModel = context.read<IndexModel>();
    final bool wide = resolveSettingsLandscape(context, isLandscape);
    final List<String> labels =
      ScaleType.values.map((scale) => scale.sacleName).toList(growable: false);

    return Padding(
      padding: PaddingV12,
      child: Selector<IndexModel, ScaleType>(
        selector: (_, model) => model.userConfig.fontScale ?? ScaleType.medium,
        builder: (_, fontScale, _) {
          if (wide) {
            return Row(
              spacing: 12,
              children: [
                Icon(Icons.text_fields, size: 18, color: palette.textSecondary),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      ScalableText(
                        '文字大小',
                        style: TextStyle(
                          fontSize: AppFontSize.s15,
                          color: palette.textPrimary,
                        ),
                      ),
                      ScalableText(
                        '调节全局文字缩放比例 (${(fontScale.fontScale * 100).round()}%)',
                        style: TextStyle(
                          fontSize: AppFontSize.s12,
                          color: palette.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),

                SettingsSegmentedControl(
                  selectedIndex: fontScale.index,
                  labels: labels,
                  onSelected: (index) =>
                    indexModel.updateFontSize(ScaleType.values[index]),
                ),
              ],
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Row(
                spacing: 6,
                children: [
                  Icon(Icons.text_fields, size: 18, color: palette.textSecondary),
                  Expanded(
                    child: ScalableText(
                      '文字大小',
                      style: TextStyle(
                        fontSize: AppFontSize.s15,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                  ScalableText(
                    '${fontScale.sacleName} (${(fontScale.fontScale * 100).round()}%)',
                    style: TextStyle(
                      fontSize: AppFontSize.s12,
                      color: palette.accent,
                    ),
                  ),
                ],
              ),

              SettingsSegmentedControl(
                selectedIndex: fontScale.index,
                labels: labels,
                expand: true,
                onSelected: (index) =>
                  indexModel.updateFontSize(ScaleType.values[index]),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 主题色设置项（桌面与移动端均同行右对齐 5 色圆点，不展示色名胶囊，下方内嵌跟随开关）。
class const ColorThemeTile({
  super.key,
  final bool? isLandscape,
}) extends StatelessWidget {
  Future<void> openCustomColorPicker(
    BuildContext context,
    IndexModel indexModel,
  ) async {
    final Color? newColor = await showModalBottomSheet<Color>(
      isScrollControlled: true,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * 5 / 6,
        maxHeight: 450,
      ),
      context: context,
      builder: (_) {
        final Color fallbackColor =
          (indexModel.userConfig.currentThemeColor ?? AppThemeColor.ruby).color;
        final Color initialColor =
          indexModel.userConfig.customColor ?? fallbackColor;
        return HSLColorPicker(selectedColor: initialColor);
      },
    );

    if (newColor != null) {
      indexModel.updateCustomColor(newColor);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final indexModel = context.read<IndexModel>();
    final bool wide = resolveSettingsLandscape(context, isLandscape);

    return Padding(
      padding: PaddingV12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Selector<IndexModel, (AppThemeColor?, bool, Color?)>(
            selector: (_, model) => (
              model.userConfig.currentThemeColor,
              model.userConfig.isSelectedCustomColor == true,
              model.userConfig.customColor,
            ),
            builder: (context, themeSnapshot, _) {
              final (currentThemeColor, isCustomColor, customColor) = themeSnapshot;

              return Row(
                spacing: wide ? 12 : 6,
                children: [
                  Icon(Icons.border_color, size: 18, color: palette.textSecondary),

                  Expanded(
                    child: ScalableText(
                      '主题色设置',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppFontSize.s15,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),

                  Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.end,
                    spacing: wide ? 12 : 6,
                    children: [
                      for (final preset in AppThemeColor.values)
                        ThemeColorSwatchCircle(
                          swatchColor: Color.lerp(
                            preset.color,
                            AppSurfacePalette.resolvePresetColors(
                              preset,
                              isDark: false,
                            ).foregroundColor,
                            0.42,
                          )!,
                          borderColor: AppSurfacePalette.resolvePresetColors(
                            preset,
                            isDark: palette.isDark,
                          ).foregroundColor,
                          selected: !isCustomColor && currentThemeColor == preset,
                          onTap: () => indexModel.updateThemeColor(preset),
                        ),

                      ThemeCustomColorCircle(
                        selected: isCustomColor,
                        customColor: customColor,
                        onTap: () => openCustomColorPicker(context, indexModel),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),

          Selector<IndexModel, bool?>(
            selector: (_, model) => model.userConfig.isFollowThemeColor,
            builder: (_, followStatus, _) {
              return DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.postInset,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: palette.border),
                ),
                child: Padding(
                  padding: PaddingH12V6,
                  child: Row(
                    spacing: 12,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 2,
                          children: [
                            ScalableText(
                              '番剧详细页跟随主题色',
                              style: TextStyle(
                                fontSize: AppFontSize.s14,
                                color: palette.textPrimary,
                              ),
                            ),
                            if (wide)
                              ScalableText(
                                '关闭时条目详情页沿用封面提取色',
                                style: TextStyle(
                                  fontSize: AppFontSize.s12,
                                  color: palette.textTertiary,
                                ),
                              ),
                          ],
                        ),
                      ),

                      Switch(
                        value: followStatus ?? false,
                        onChanged: indexModel.updateFollowThemeColor,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// 预设主题色圆点按钮。
class const ThemeColorSwatchCircle({
  super.key,
  required final Color swatchColor,
  required final Color borderColor,
  required final bool selected,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final Color checkColor =
      swatchColor.computeLuminance() > 0.55 ? palette.textPrimary : Colors.white;

    return UnVisibleResponse(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: swatchColor,
          border: Border.all(
            color: selected ? borderColor : palette.border,
            width: selected ? 2 : 1,
          ),
        ),
        alignment: Alignment.center,
        child:
          selected ?
          Icon(Icons.done, size: 18, color: checkColor) :
          null,
      ),
    );
  }
}

/// 自定义主题色选择圆点按钮。
class const ThemeCustomColorCircle({
  super.key,
  required final bool selected,
  required final Color? customColor,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final Color? activeFill = selected ? customColor : null;
    final Color checkColor =
      (activeFill != null && activeFill.computeLuminance() > 0.55) ?
      palette.textPrimary :
      Colors.white;

    return UnVisibleResponse(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: activeFill,
          gradient:
            activeFill == null ?
            LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              stops: const [0.2, 0.45, 0.7, 1],
              colors: [
                Colors.red.withValues(alpha: 0.65),
                Colors.green.withValues(alpha: 0.65),
                Colors.blue.withValues(alpha: 0.65),
                Colors.amber.withValues(alpha: 0.70),
              ],
            ) :
            null,
          border: Border.all(
            color: selected ? palette.accent : palette.border,
            width: selected ? 2 : 1,
          ),
        ),
        alignment: Alignment.center,
        child:
          selected ?
          Icon(Icons.done, size: 18, color: checkColor) :
          null,
      ),
    );
  }
}

/// 明亮模式设置项（深色模式下平滑展开 OLED 纯黑开关）。
class const ThemeModeTile({
  super.key,
  final bool? isLandscape,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final indexModel = context.read<IndexModel>();
    final bool wide = resolveSettingsLandscape(context, isLandscape);
    final bool isDarkBrightness = Theme.brightnessOf(context) == Brightness.dark;

    return Padding(
      padding: PaddingV12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Selector<IndexModel, ThemeMode>(
            selector: (_, model) => model.userConfig.themeMode ?? ThemeMode.system,
            builder: (_, themeMode, _) {
              if (wide) {
                return Row(
                  spacing: 12,
                  children: [
                    Icon(Icons.brightness_4, size: 18, color: palette.textSecondary),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          ScalableText(
                            '明亮模式',
                            style: TextStyle(
                              fontSize: AppFontSize.s15,
                              color: palette.textPrimary,
                            ),
                          ),
                          ScalableText(
                            '切换浅色、深色或跟随系统外观',
                            style: TextStyle(
                              fontSize: AppFontSize.s12,
                              color: palette.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),

                    SettingsSegmentedControl(
                      selectedIndex: themeMode.index,
                      labels: const ['系统', '明亮', '黑暗'],
                      onSelected: (index) => indexModel.updateThemeMode(
                        ThemeMode.values[index],
                        config: true,
                      ),
                    ),
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  Row(
                    spacing: 6,
                    children: [
                      Icon(Icons.brightness_4, size: 18, color: palette.textSecondary),
                      ScalableText(
                        '明亮模式',
                        style: TextStyle(
                          fontSize: AppFontSize.s15,
                          color: palette.textPrimary,
                        ),
                      ),
                    ],
                  ),

                  SettingsSegmentedControl(
                    selectedIndex: themeMode.index,
                    labels: const ['系统', '明亮', '黑暗'],
                    expand: true,
                    onSelected: (index) => indexModel.updateThemeMode(
                      ThemeMode.values[index],
                      config: true,
                    ),
                  ),
                ],
              );
            },
          ),

          AnimatedCrossFade(
            sizeCurve: Curves.easeOut,
            duration: const Duration(milliseconds: 260),
            crossFadeState:
              isDarkBrightness ?
              CrossFadeState.showFirst :
              CrossFadeState.showSecond,
            firstChild: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.postInset,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: palette.border),
                ),
                child: Padding(
                  padding: PaddingH12V6,
                  child: Row(
                    spacing: 12,
                    children: [
                      Expanded(
                        child: ScalableText(
                          '纯黑深色模式背景 (OLED 屏幕省电)',
                          style: TextStyle(
                            fontSize: AppFontSize.s14,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),

                      Selector<IndexModel, bool>(
                        selector: (_, model) => model.userConfig.isPureDarkMode ?? true,
                        builder: (_, isPureDark, _) {
                          return Switch(
                            value: isPureDark,
                            onChanged: indexModel.updatePureDarkMode,
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
            secondChild: const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class const CommentImageLoadModeTile({
  super.key,
  final bool? isLandscape,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SettingsSwitchTile(
      icon: Icons.radio_button_checked,
      title: '评论区手动加载图片',
      subtitle: '仅在手动点击后加载评论区外链图片',
      isLandscape: isLandscape,
      selector: (model) => model.userConfig.isManuallyImageLoad,
      onChanged: (model, value) => model.updateCommentImageLoadMode(value),
    );
  }
}

class const UpdateAlertToggleTile({
  super.key,
  final bool? isLandscape,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SettingsSwitchTile(
      icon: Icons.upload,
      title: '启动时检查更新',
      subtitle: '启动应用时检查 GitHub 最新版本',
      isLandscape: isLandscape,
      selector: (model) => model.userConfig.isUpdateAlert,
      onChanged: (model, value) => model.updateUpdateAlertMode(value),
    );
  }
}

class const ClearCacheTile({
  super.key,
  final bool? isLandscape,
}) extends StatefulWidget {
  @override
  State<ClearCacheTile> createState() => ClearCacheTileState();
}

class ClearCacheTileState extends State<ClearCacheTile> {
  final ValueNotifier<bool> computingStatusNotifier = ValueNotifier<bool>(false);

  @override
  void dispose() {
    computingStatusNotifier.dispose();
    super.dispose();
  }

  Future<void> runCacheTask(Future<void> Function() task) async {
    if (computingStatusNotifier.value) return;

    computingStatusNotifier.value = true;
    try {
      await task();
    } catch (e) {
      debugPrint('[ClearCacheTile] cache operation error: $e');
    } finally {
      if (mounted) computingStatusNotifier.value = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final indexModel = context.read<IndexModel>();
    final bool wide = resolveSettingsLandscape(context, widget.isLandscape);

    return Selector<IndexModel, int>(
      selector: (_, model) => model.cachedImageSize,
      builder: (_, cachedImageSize, _) {
        return Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: () => runCacheTask(indexModel.updateCachedSize),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: PaddingV12,
              child: Row(
                spacing: 12,
                children: [
                  Icon(Icons.image_not_supported, size: 18, color: palette.textSecondary),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        ScalableText(
                          '清除图像缓存',
                          style: TextStyle(
                            fontSize: AppFontSize.s15,
                            color: palette.textPrimary,
                          ),
                        ),
                        if (wide)
                          ScalableText(
                            '点击行刷新统计，或点击右侧按钮立即清理',
                            style: TextStyle(
                              fontSize: AppFontSize.s12,
                              color: palette.textTertiary,
                            ),
                          ),
                      ],
                    ),
                  ),

                  ValueListenableBuilder<bool>(
                    valueListenable: computingStatusNotifier,
                    builder: (_, computingStatus, _) {
                      return ScalableText(
                        computingStatus ? '计算中...' : convertTypeSize(cachedImageSize),
                        style: TextStyle(
                          fontSize: AppFontSize.s14,
                          fontWeight: FontWeight.bold,
                          color: palette.accent,
                        ),
                      );
                    },
                  ),

                  Material(
                    color: palette.rubySoft,
                    borderRadius: BorderRadius.circular(12),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => runCacheTask(() async {
                        if (MyHive.cachedImageDir.existsSync()) {
                          await MyHive.cachedImageDir.delete(recursive: true);
                        }
                        await indexModel.updateCachedSize();
                      }),
                      child: Padding(
                        padding: PaddingH12V6,
                        child: ScalableText(
                          '清理',
                          style: TextStyle(
                            fontSize: AppFontSize.s13,
                            color: palette.rubyFg,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class const AboutTile({
  super.key,
  final EdgeInsetsGeometry padding = Padding12,
  final double minHeight = 48,
  final double borderRadius = 18,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return SettingsNavigationTile(
      icon: Icons.info_outline,
      title: '关于 BanguLite',
      padding: padding,
      minHeight: minHeight,
      borderRadius: borderRadius,
      trailing: ScalableText(
        'v${APPInformationRepository.version}',
        style: TextStyle(
          fontSize: AppFontSize.s12,
          color: palette.textTertiary,
        ),
      ),
      onTap: () async {
        await precacheImage(
          const AssetImage('assets/icons/icon.png'),
          context,
        );
        if (!context.mounted) return;
        Navigator.pushNamed(context, Routes.about);
      },
    );
  }
}

class const NetworkConfigTile({
  super.key,
  final EdgeInsetsGeometry padding = const EdgeInsets.symmetric(
    horizontal: 12,
    vertical: 18,
  ),
  final double minHeight = 60,
  final double borderRadius = 18,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Selector<IndexModel, (bool, bool)>(
      selector: (_, model) => (
        model.userConfig.isProxyMode ?? false,
        model.userConfig.isMirrorMode ?? false,
      ),
      builder: (context, _, _) {
        final List<SettingsNetworkBadge> badges = resolveSettingsNetworkBadges(
          context.read<IndexModel>().userConfig,
        );

        return SettingsNavigationTile(
          icon: Icons.wifi,
          title: '代理配置与连通性测试',
          padding: padding,
          minHeight: minHeight,
          borderRadius: borderRadius,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: badges.map((badge) {
              final ({Color backgroundColor, Color foregroundColor}) colors =
                switch (badge) {
                  SettingsNetworkBadge.proxy => (
                    backgroundColor: palette.machaSoft,
                    foregroundColor: palette.machaFg,
                  ),
                  SettingsNetworkBadge.mirror => (
                    backgroundColor: palette.accentSoft,
                    foregroundColor: palette.accent,
                  ),
                  SettingsNetworkBadge.direct => (
                    backgroundColor: palette.subtle,
                    foregroundColor: palette.textTertiary,
                  ),
                };

              return DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.backgroundColor,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: ScalableText(
                    badge.label,
                    style: TextStyle(
                      fontSize: AppFontSize.s12,
                      color: colors.foregroundColor,
                    ),
                  ),
                ),
              );
            }).toList(growable: false),
          ),
          onTap: () => Navigator.pushNamed(context, Routes.networkConfig),
        );
      },
    );
  }
}

class const ImageStorageManageTile({super.key}) extends StatefulWidget {
  @override
  State<ImageStorageManageTile> createState() => ImageStorageManageTileState();
}

class ImageStorageManageTileState extends State<ImageStorageManageTile> {
  late final ValueNotifier<Future<String>> storagePathFutureNotifier =
    ValueNotifier<Future<String>>(getImageStoragePath());

  @override
  void dispose() {
    storagePathFutureNotifier.dispose();
    super.dispose();
  }

  Future<String> getImageStoragePath() async {
    if (Platform.isAndroid) {
      final androidPermissionsList = await DocMan.perms.list();
      if (androidPermissionsList.isEmpty) return '未设置';

      androidPermissionsList.sort((a, b) => b.time.compareTo(a.time));
      return androidPermissionsList.first.uri;
    }

    return MyHive.downloadImageDir?.path ?? '未设置';
  }

  Future<void> handleConfigureStorage() async {
    if (Platform.isAndroid) {
      try {
        final String? result = await initialImageStorageDialog(context);
        if (result != null && mounted) {
          storagePathFutureNotifier.value = getImageStoragePath();
        }
      } catch (e) {
        debugPrint('[ImageStorageManageTile] initialImageStorageDialog error: $e');
      }
      return;
    }

    final String? dirPath = MyHive.downloadImageDir?.path;
    if (dirPath != null) {
      await launchUrlString(
        dirPath,
        mode: LaunchMode.externalApplication,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Padding(
      padding: PaddingV12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            spacing: 12,
            children: [
              Icon(Icons.folder, size: 18, color: palette.textSecondary),

              Expanded(
                child: ScalableText(
                  '手动保存的图片位置',
                  style: TextStyle(
                    fontSize: AppFontSize.s15,
                    color: palette.textPrimary,
                  ),
                ),
              ),

              Material(
                color: palette.accentSoft,
                borderRadius: BorderRadius.circular(12),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: handleConfigureStorage,
                  child: Padding(
                    padding: PaddingH12V6,
                    child: ScalableText(
                      Platform.isAndroid ? '设置' : '打开目录',
                      style: TextStyle(
                        fontSize: AppFontSize.s13,
                        color: palette.accent,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),

          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: palette.postInset,
              border: Border.all(color: palette.border),
            ),
            child: Padding(
              padding: PaddingH12V6,
              child: ValueListenableBuilder<Future<String>>(
                valueListenable: storagePathFutureNotifier,
                builder: (_, pathFuture, _) {
                  return FutureBuilder<String>(
                    future: pathFuture,
                    builder: (_, snapshot) {
                      final String resultText = switch (snapshot.connectionState) {
                        ConnectionState.waiting => '正在检查...',
                        ConnectionState.done =>
                          snapshot.hasError ?
                          '读取失败: ${snapshot.error}' :
                          (snapshot.data ?? '未设置'),
                        _ => '',
                      };

                      return ScalableText(
                        '存储目录：$resultText',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppFontSize.s12,
                          color: palette.textSecondary,
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class const TestTile({super.key}) extends StatefulWidget {
  @override
  State<TestTile> createState() => TestTileState();
}

class TestTileState extends State<TestTile> {
  final TextEditingController urlController = TextEditingController();

  @override
  void dispose() {
    urlController.dispose();
    super.dispose();
  }

  Future<void> handleJumpRoute() async {
    final String targetUrl = urlController.text.trim();
    if (targetUrl.isEmpty) return;

    final bool launchable = await canLaunchUrlString(targetUrl);
    if (!mounted || !launchable) return;

    bus.emitAppRoute(targetUrl);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return TransitionContainer(
      builder: (_, openAction) {
        return Material(
          type: MaterialType.transparency,
          child: InkWell(
            onLongPress: openAction,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: PaddingV12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Row(
                    spacing: 12,
                    children: [
                      Icon(Icons.developer_board, size: 18, color: palette.textSecondary),
                      Expanded(
                        child: ScalableText(
                          '(Debug)测试触发工具 - 长按进入实验场',
                          style: TextStyle(
                            fontSize: AppFontSize.s14,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),

                  Row(
                    spacing: 12,
                    children: [
                      ScalableText(
                        'AppRoute:',
                        style: TextStyle(
                          fontSize: AppFontSize.s12,
                          color: palette.textSecondary,
                        ),
                      ),

                      Expanded(
                        child: SizedBox(
                          height: 42,
                          child: TextField(
                            controller: urlController,
                            style: TextStyle(
                              fontSize: AppFontSize.s13,
                              color: palette.textPrimary,
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              filled: true,
                              fillColor: palette.postInset,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                              hintText: '请输入URL',
                              hintStyle: TextStyle(
                                color: palette.textTertiary,
                                fontSize: AppFontSize.s12,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: palette.border),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: palette.accent),
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: palette.border),
                              ),
                            ),
                          ),
                        ),
                      ),

                      Material(
                        color: palette.accentSoft,
                        borderRadius: BorderRadius.circular(12),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: handleJumpRoute,
                          child: Padding(
                            padding: PaddingH12V6,
                            child: ScalableText(
                              '跳转',
                              style: TextStyle(
                                fontSize: AppFontSize.s13,
                                color: palette.accent,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
      next: const TestPage(),
    );
  }
}
