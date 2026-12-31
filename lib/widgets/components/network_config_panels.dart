import 'package:bangu_lite/internal/bangumi_mirror.dart';
import 'package:bangu_lite/internal/services/network_latency_service.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void showMirrorSecurityDialog(BuildContext context) {
  final palette = AppSurfacePalette.of(context);

  showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        backgroundColor: palette.surface,
        icon: Icon(Icons.security_outlined, color: palette.accent),
        title: ScalableText(
          '安全提醒',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: palette.textPrimary,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              ScalableText(
                '只有官方域名才算安全: bangumi.tv、bgm.tv、chii.in。',
                style: TextStyle(color: palette.textPrimary),
              ),
              ScalableText(
                '其他第三方镜像域名，登不登录取决于你是否信任这个站。',
                style: TextStyle(color: palette.textSecondary),
              ),
              ScalableText(
                '镜像站可以获得你在该站的全部信息，包括账号和密码。',
                style: TextStyle(color: palette.textSecondary),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const ScalableText('我知道了'),
          ),
        ],
      );
    },
  );
}

/// 隔离 EasyRefresh 滚动干扰的输入框容器。
class const NetworkConfigScrollTextField({
  super.key,
  required final double height,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(
          physics: const ClampingScrollPhysics(),
        ),
        child: child,
      ),
    );
  }
}

/// 网络配置卡片统一标题行（图标块 + 主副标题 + 右侧控件）。
class const NetworkSectionHeader({
  super.key,
  required final IconData icon,
  required final String title,
  required final String subtitle,
  required final Widget trailing,
  final Color? iconBackgroundColor,
  final Color? iconColor,
  final Widget? titleAction,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Row(
      spacing: 12,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: iconBackgroundColor ?? palette.subtle,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: Icon(
            icon,
            size: 18,
            color: iconColor ?? palette.textSecondary,
          ),
        ),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: ScalableText(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppFontSize.s16,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),

                  if (titleAction != null) ...[
                    const SizedBox(width: 4),
                    titleAction!,
                  ],
                ],
              ),

              ScalableText(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppFontSize.s12,
                  color: palette.textTertiary,
                ),
              ),
            ],
          ),
        ),

        trailing,
      ],
    );
  }
}

InputDecoration buildNetworkInputDecoration(
  AppSurfacePalette palette, {
  required String hintText,
}) {
  return InputDecoration(
    isDense: true,
    filled: true,
    fillColor: palette.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    hintText: hintText,
    hintStyle: TextStyle(
      color: palette.textTertiary,
      fontSize: AppFontSize.s13,
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: palette.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: palette.accent, width: 1.5),
    ),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: palette.border),
    ),
  );
}

/// 代理开关与地址输入区块。
class const ProxyConfigSection({
  super.key,
  required final bool isProxyMode,
  required final bool isImgTagProxy,
  required final TextEditingController proxyAddressController,
  required final ValueChanged<bool> onToggleProxyMode,
  required final VoidCallback onSaveProxyAddress,
  required final ValueChanged<bool> onToggleImgTagProxy,
  final bool isLandscape = false,
}) extends StatelessWidget {
  static final List<TextInputFormatter> proxyInputFormatters = [
    FilteringTextInputFormatter.deny(RegExp(r'\\|\/|http|socks')),
  ];

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return AppSurfaceCard(
      radius: 18,
      padding: isLandscape ? const EdgeInsets.all(18) : Padding12,
      elevated: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          NetworkSectionHeader(
            icon: Icons.terminal,
            title: '代理设置',
            subtitle: '默认直连，保存后生效',
            iconBackgroundColor: isProxyMode ? palette.machaSoft : palette.subtle,
            iconColor: isProxyMode ? palette.machaFg : palette.textSecondary,
            trailing: Switch(
              value: isProxyMode,
              onChanged: onToggleProxyMode,
            ),
          ),

          IgnorePointer(
            ignoring: !isProxyMode,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 220),
              opacity: isProxyMode ? 1.0 : 0.52,
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: proxyAddressController,
                builder: (_, textContent, _) {
                  final bool hasAddress = textContent.text.trim().isNotEmpty;

                  return DecoratedBox(
                    decoration: BoxDecoration(
                      color: palette.postInset,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color:
                          isProxyMode ?
                          palette.accent.withValues(alpha: 0.30) :
                          palette.border,
                      ),
                    ),
                    child: Padding(
                      padding: Padding12,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 12,
                        children: [
                          Row(
                            spacing: 12,
                            children: [
                              Expanded(
                                child: NetworkConfigScrollTextField(
                                  height: 42,
                                  child: TextField(
                                    controller: proxyAddressController,
                                    style: TextStyle(
                                      fontSize: AppFontSize.s14,
                                      color: palette.textPrimary,
                                    ),
                                    decoration: buildNetworkInputDecoration(
                                      palette,
                                      hintText: '格式 [IP]:[(HTTP)Port]',
                                    ),
                                    inputFormatters: proxyInputFormatters,
                                    onSubmitted: (_) => onSaveProxyAddress(),
                                  ),
                                ),
                              ),

                              Material(
                                color: palette.accent,
                                borderRadius: BorderRadius.circular(12),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: onSaveProxyAddress,
                                  child: SizedBox(
                                    height: 42,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 18),
                                      child: Center(
                                        child: ScalableText(
                                          '保存',
                                          style: TextStyle(
                                            fontSize: AppFontSize.s14,
                                            color: palette.onAccent,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),

                          if (hasAddress)
                            Row(
                              spacing: 12,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: ScalableText(
                                    '使外链(img标签)图片加载也使用代理流量',
                                    style: TextStyle(
                                      fontSize: AppFontSize.s13,
                                      color: palette.textSecondary,
                                    ),
                                  ),
                                ),

                                Switch(
                                  value: isImgTagProxy,
                                  onChanged: onToggleImgTagProxy,
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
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

/// 镜像站设置区块（开关 + bangumi.wiki 可用列表 + 自定义域名 + Turnstile 提醒）。
class const MirrorConfigSection({
  super.key,
  required final bool isMirrorMode,
  required final String currentMirrorMode,
  required final String currentCustomDomain,
  required final ValueNotifier<List<BangumiMirrorOption>> wikiMirrorsNotifier,
  required final ValueNotifier<bool> isLoadingMirrorsNotifier,
  required final TextEditingController customMirrorController,
  required final ValueChanged<bool> onToggleMirrorMode,
  required final VoidCallback onRefreshMirrors,
  required final void Function(String mirrorMode, List<BangumiMirrorOption> availableMirrors) onSelectMirrorMode,
  required final ValueChanged<String> onCustomMirrorChanged,
  required final VoidCallback onApplyCustomMirror,
  final bool isLandscape = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return AppSurfaceCard(
      radius: 18,
      padding: isLandscape ? const EdgeInsets.all(18) : Padding12,
      elevated: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          NetworkSectionHeader(
            icon: Icons.dns_outlined,
            title: '镜像站设置',
            subtitle: '默认使用官方域名，开启后切换镜像站',
            iconBackgroundColor: isMirrorMode ? palette.accentSoft : palette.subtle,
            iconColor: isMirrorMode ? palette.accent : palette.textSecondary,
            titleAction: Tooltip(
              message: '安全提醒',
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: () => showMirrorSecurityDialog(context),
                  customBorder: const CircleBorder(),
                  child: SizedBox(
                    width: 30,
                    height: 30,
                    child: Icon(
                      Icons.help_outline,
                      size: 18,
                      color: palette.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
            trailing: Switch(
              value: isMirrorMode,
              onChanged: onToggleMirrorMode,
            ),
          ),

          IgnorePointer(
            ignoring: !isMirrorMode,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 220),
              opacity: isMirrorMode ? 1.0 : 0.52,
              child: ValueListenableBuilder<List<BangumiMirrorOption>>(
                valueListenable: wikiMirrorsNotifier,
                builder: (_, wikiMirrors, _) {
                  final displayMirrors = List<BangumiMirrorOption>.from(wikiMirrors);
                  final BangumiMirrorOption? defaultMirror =
                    BangumiHostConfig.selectDefaultMirror(displayMirrors);

                  final String selectedMirrorMode =
                    currentMirrorMode.isNotEmpty ?
                    currentMirrorMode :
                    (defaultMirror?.baseDomain ?? '');

                  final bool hasSavedInList = displayMirrors.any(
                    (item) => item.baseDomain == selectedMirrorMode,
                  );

                  if (
                    selectedMirrorMode.isNotEmpty &&
                    selectedMirrorMode != BangumiHostConfig.customMode &&
                    !hasSavedInList
                  ) {
                    displayMirrors.add(BangumiMirrorOption.fromDomain(selectedMirrorMode));
                  }

                  return DecoratedBox(
                    decoration: BoxDecoration(
                      color: palette.postInset,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: palette.border),
                    ),
                    child: Padding(
                      padding: Padding12,
                      child: ValueListenableBuilder<bool>(
                        valueListenable: isLoadingMirrorsNotifier,
                        builder: (_, isLoading, _) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 12,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                spacing: 12,
                                children: [
                                  Flexible(
                                    child: ScalableText(
                                      'bangumi.wiki 可用镜像',
                                      style: TextStyle(
                                        color: palette.textSecondary,
                                        fontSize: AppFontSize.s12,
                                      ),
                                    ),
                                  ),

                                  if (isLoading)
                                    SizedBox(
                                      height: 18,
                                      width: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: palette.accent,
                                      ),
                                    )
                                  else
                                    Material(
                                      color: palette.accentSoft,
                                      borderRadius: BorderRadius.circular(12),
                                      clipBehavior: Clip.antiAlias,
                                      child: InkWell(
                                        onTap: onRefreshMirrors,
                                        child: Padding(
                                          padding: PaddingH12V6,
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            spacing: 6,
                                            children: [
                                              Icon(
                                                Icons.refresh,
                                                size: 18,
                                                color: palette.accent,
                                              ),
                                              ScalableText(
                                                '刷新列表',
                                                style: TextStyle(
                                                  fontSize: AppFontSize.s12,
                                                  color: palette.accent,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),

                              if (displayMirrors.isEmpty)
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: palette.surface,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: palette.border),
                                  ),
                                  child: Padding(
                                    padding: Padding12,
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: ScalableText(
                                        isLoading ?
                                          '正在获取 bangumi.wiki 可用镜像列表...' :
                                          '暂未获取到可用镜像，可点击上方刷新或使用下方自定义镜像域名',
                                        style: TextStyle(
                                          color: palette.textSecondary,
                                          fontSize: AppFontSize.s12,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),

                              for (final mirror in displayMirrors)
                                MirrorOptionTile(
                                  mirror: mirror,
                                  selected: selectedMirrorMode == mirror.baseDomain,
                                  onSelect: () => onSelectMirrorMode(
                                    mirror.baseDomain,
                                    displayMirrors,
                                  ),
                                ),

                              CustomMirrorTile(
                                selected: selectedMirrorMode == BangumiHostConfig.customMode,
                                isMirrorMode: isMirrorMode,
                                currentCustomDomain: currentCustomDomain,
                                controller: customMirrorController,
                                onChanged: onCustomMirrorChanged,
                                onApply: onApplyCustomMirror,
                              ),

                              DecoratedBox(
                                decoration: BoxDecoration(
                                  color: palette.amberSoft,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: palette.amberFg.withValues(alpha: 0.25),
                                  ),
                                ),
                                child: Padding(
                                  padding: Padding12,
                                  child: Row(
                                    spacing: 6,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.only(top: 2),
                                        child: Icon(
                                          Icons.info_outline,
                                          size: 18,
                                          color: palette.amberFg,
                                        ),
                                      ),

                                      Expanded(
                                        child: ScalableText(
                                          '发帖 Turnstile 验证仍走官方 next.bgm.tv；部分开启 Anubis 的镜像站可能拦截 API 请求，如遇异常建议切换其他镜像或官方源。',
                                          style: TextStyle(
                                            color: palette.amberFg,
                                            fontSize: AppFontSize.s12,
                                            height: 1.4,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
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

class const MirrorBadgeChip({
  super.key,
  required final String label,
  required final Color backgroundColor,
  final Color? textColor,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        color: backgroundColor,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: ScalableText(
          label,
          style: TextStyle(
            color: textColor,
            fontSize: AppFontSize.s12,
          ),
        ),
      ),
    );
  }
}

class const MirrorOptionTile({
  super.key,
  required final BangumiMirrorOption mirror,
  required final bool selected,
  required final VoidCallback onSelect,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    if (mirror.isApiComplete) {
      return Material(
        color: selected ? palette.surface : palette.surface.withValues(alpha: 0.65),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? palette.accent : palette.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onSelect,
          child: Padding(
            padding: Padding12,
            child: Row(
              spacing: 12,
              children: [
                SizedBox(
                  width: 24,
                  height: 24,
                  child: Checkbox(
                    value: selected,
                    onChanged: (_) => onSelect(),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    activeColor: palette.accent,
                  ),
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
                              mirror.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: AppFontSize.s14,
                                fontWeight: selected ? FontWeight.bold : null,
                                color: selected ? palette.accent : palette.textPrimary,
                              ),
                            ),
                          ),

                          if (mirror.recommended)
                            MirrorBadgeChip(
                              label: '推荐',
                              backgroundColor: palette.accentSoft,
                              textColor: palette.accent,
                            ),
                        ],
                      ),

                      ScalableText(
                        '${mirror.mainHost} / ${mirror.apiHost} / ${mirror.nextHost}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.textTertiary,
                          fontSize: AppFontSize.s12,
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

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.subtle.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border),
      ),
      child: Padding(
        padding: Padding12,
        child: Row(
          spacing: 12,
          children: [
            const SizedBox(
              width: 24,
              height: 24,
              child: Checkbox(
                value: false,
                onChanged: null,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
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
                          mirror.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: AppFontSize.s14,
                            color: palette.textDisabled,
                          ),
                        ),
                      ),

                      MirrorBadgeChip(
                        label: 'api不完整',
                        backgroundColor: palette.rubySoft,
                        textColor: palette.rubyFg,
                      ),
                    ],
                  ),

                  ScalableText(
                    '非完整api镜像支持',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textDisabled,
                      fontSize: AppFontSize.s12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class const CustomMirrorTile({
  super.key,
  required final bool selected,
  required final bool isMirrorMode,
  required final String currentCustomDomain,
  required final TextEditingController controller,
  required final ValueChanged<String> onChanged,
  required final VoidCallback onApply,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Material(
      color: selected ? palette.surface : palette.surface.withValues(alpha: 0.65),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? palette.accent : palette.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onApply,
        child: Padding(
          padding: Padding12,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Row(
                spacing: 12,
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: Checkbox(
                      value: selected,
                      onChanged: (_) => onApply(),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      activeColor: palette.accent,
                    ),
                  ),

                  Expanded(
                    child: ScalableText(
                      '自定义镜像域名',
                      style: TextStyle(
                        fontSize: AppFontSize.s14,
                        fontWeight: selected ? FontWeight.bold : null,
                        color: selected ? palette.accent : palette.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),

              NetworkConfigScrollTextField(
                height: 42,
                child: TextField(
                  controller: controller,
                  onChanged: onChanged,
                  onSubmitted: (_) => onApply(),
                  style: TextStyle(
                    fontSize: AppFontSize.s14,
                    color: palette.textPrimary,
                  ),
                  decoration: buildNetworkInputDecoration(
                    palette,
                    hintText: '输入镜像根域名，如 agm.lat',
                  ),
                ),
              ),

              if (isMirrorMode && selected)
                ScalableText(
                  currentCustomDomain.isNotEmpty ?
                    '当前生效: $currentCustomDomain / api.$currentCustomDomain / next.$currentCustomDomain' :
                    '请输入镜像根域名（未填写时暂用官方源）',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: AppFontSize.s12,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 网页与 API 连通性检查区块（宽屏 2 列网格，窄屏单列列表）。
class const ConnectivityCheckSection({
  super.key,
  required final List<MapEntry<String, String>> testEntries,
  required final List<ValueNotifier<LatencyTestState>> latencyNotifiers,
  required final VoidCallback onTestAll,
  required final ValueChanged<int> onTestSingle,
  final bool isLandscape = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return AppSurfaceCard(
      radius: 18,
      padding: isLandscape ? const EdgeInsets.all(18) : Padding12,
      elevated: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          NetworkSectionHeader(
            icon: Icons.wifi,
            title: '网页与 API 连通性检查',
            subtitle: '点击对应项目可单独测试',
            iconBackgroundColor: palette.seaSoft,
            iconColor: palette.seaFg,
            trailing: Material(
              color: palette.accentSoft,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTestAll,
                child: Padding(
                  padding: PaddingH12V6,
                  child: ScalableText(
                    '全部测试',
                    style: TextStyle(
                      fontSize: AppFontSize.s13,
                      color: palette.accent,
                    ),
                  ),
                ),
              ),
            ),
          ),

          if (isLandscape)
            Column(
              spacing: 12,
              children: [
                for (int rowStart = 0; rowStart < testEntries.length; rowStart += 2)
                  Row(
                    spacing: 12,
                    children: [
                      Expanded(
                        child: ConnectivityEndpointTile(
                          title: testEntries[rowStart].key,
                          url: testEntries[rowStart].value,
                          latencyNotifier: latencyNotifiers[rowStart],
                          onTap: () => onTestSingle(rowStart),
                        ),
                      ),

                      if (rowStart + 1 < testEntries.length)
                        Expanded(
                          child: ConnectivityEndpointTile(
                            title: testEntries[rowStart + 1].key,
                            url: testEntries[rowStart + 1].value,
                            latencyNotifier: latencyNotifiers[rowStart + 1],
                            onTap: () => onTestSingle(rowStart + 1),
                          ),
                        )
                      else
                        const Expanded(child: SizedBox.shrink()),
                    ],
                  ),
              ],
            )
          else
            Column(
              spacing: 6,
              children: [
                for (int index = 0; index < testEntries.length; index++)
                  ConnectivityEndpointTile(
                    title: testEntries[index].key,
                    url: testEntries[index].value,
                    latencyNotifier: latencyNotifiers[index],
                    onTap: () => onTestSingle(index),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// 单个连通性测速条目卡片。
class const ConnectivityEndpointTile({
  super.key,
  required final String title,
  required final String url,
  required final ValueNotifier<LatencyTestState> latencyNotifier,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Material(
      color: palette.postInset,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: Padding12,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Row(
                spacing: 6,
                children: [
                  Expanded(
                    child: ScalableText(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppFontSize.s14,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),

                  ValueListenableBuilder<LatencyTestState>(
                    valueListenable: latencyNotifier,
                    builder: (_, state, _) => LatencyStatusIndicator(state: state),
                  ),
                ],
              ),

              ScalableText(
                url,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: palette.textTertiary,
                  fontSize: AppFontSize.s12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class const LatencyStatusIndicator({
  super.key,
  required final LatencyTestState state,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return switch (state) {
      LatencyIdle() => const SizedBox.shrink(),
      LatencyLoading() => SizedBox(
        height: 18,
        width: 18,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: palette.accent,
        ),
      ),
      LatencyTimeout() => DecoratedBox(
        decoration: BoxDecoration(
          color: palette.rubySoft,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: ScalableText(
            'TimeOut',
            style: TextStyle(
              color: palette.rubyFg,
              fontSize: AppFontSize.s12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
      LatencyResult(:final milliseconds) => DecoratedBox(
        decoration: BoxDecoration(
          color:
            milliseconds >= 2000 ?
            palette.rubySoft :
            (milliseconds > 500 ? palette.amberSoft : palette.machaSoft),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: ScalableText(
            '$milliseconds ms',
            style: TextStyle(
              color:
                milliseconds >= 2000 ?
                palette.rubyFg :
                (milliseconds > 500 ? palette.amberFg : palette.machaFg),
              fontSize: AppFontSize.s12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    };
  }
}
