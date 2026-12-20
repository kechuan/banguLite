import 'package:bangu_lite/internal/bangumi_mirror.dart';
import 'package:bangu_lite/internal/services/network_latency_service.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/internal/utils/judge.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

Color resolveNetworkSectionCardColor(BuildContext context, bool enabled) {
  return enabled ?
    getCurrentThemeColor(context).withValues(alpha: 0.3) :
    (judgeDarknessMode(context) ? Colors.grey.shade700 : Colors.grey.shade400);
}

void showMirrorSecurityDialog(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        icon: const Icon(Icons.security_outlined),
        title: const ScalableText(
          '安全提醒',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: const SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              ScalableText('只有官方域名才算安全: bangumi.tv、bgm.tv、chii.in。'),
              ScalableText('其他第三方镜像域名，登不登录取决于你是否信任这个站。'),
              ScalableText('镜像站可以获得你在该站的全部信息，包括账号和密码。'),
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

/// 代理开关与地址输入区块。
class const ProxyConfigSection({
  super.key,
  required final bool isProxyMode,
  required final bool isImgTagProxy,
  required final TextEditingController proxyAddressController,
  required final ValueChanged<bool> onToggleProxyMode,
  required final VoidCallback onSaveProxyAddress,
  required final ValueChanged<bool> onToggleImgTagProxy,
}) extends StatelessWidget {
  static final List<TextInputFormatter> proxyInputFormatters = [
    FilteringTextInputFormatter.deny(RegExp(r'\\|\/|http|socks')),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.terminal),
          title: const ScalableText('代理设置'),
          subtitle: ScalableText(
            '默认直连 保存后生效',
            style: TextStyle(color: Colors.grey, fontSize: AppFontSize.s14),
          ),
          trailing: SizedBox(
            width: 50,
            child: Switch(
              value: isProxyMode,
              onChanged: onToggleProxyMode,
            ),
          ),
        ),

        IgnorePointer(
          ignoring: !isProxyMode,
          child: ValueListenableBuilder<TextEditingValue>(
            valueListenable: proxyAddressController,
            builder: (_, textContent, _) {
              return AnimatedContainer(
                height: textContent.text.isEmpty ? 80 : 135,
                padding: Padding6,
                duration: const Duration(milliseconds: 300),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: resolveNetworkSectionCardColor(context, isProxyMode),
                ),
                child: Column(
                  spacing: 6,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(left: 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          spacing: 12,
                          children: [
                            Flexible(
                              child: NetworkConfigScrollTextField(
                                height: 50,
                                child: TextField(
                                  controller: proxyAddressController,
                                  decoration: const InputDecoration(
                                    hintText: '格式 [IP]:[(HTTP)Port]',
                                    hintStyle: TextStyle(color: Colors.grey),
                                    border: OutlineInputBorder(),
                                  ),
                                  inputFormatters: proxyInputFormatters,
                                ),
                              ),
                            ),

                            TextButton(
                              onPressed: onSaveProxyAddress,
                              child: const ScalableText('保存'),
                            ),
                          ],
                        ),
                      ),
                    ),

                    textContent.text.isEmpty ?
                      const SizedBox.shrink() :
                      Row(
                        spacing: 12,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          const Text("使外链(img标签)图片加载也使用代理流量"),
                          Switch(
                            value: isImgTagProxy,
                            onChanged: onToggleImgTagProxy,
                          ),
                        ],
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// 镜像站设置区块（开关 + bangumi.wiki 可用列表 + 自定义域名）。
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
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final Color subtitleHintColor =
      isMirrorMode ?
      Colors.grey :
      Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.65);

    final Color disabledTextColor =
      Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.45);

    return Padding(
      padding: const EdgeInsets.only(top: 25),
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.dns_outlined),
            title: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Flexible(
                  child: ScalableText(
                    '镜像站设置',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),

                const SizedBox(width: 4),

                IconButton(
                  tooltip: '安全提醒',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  icon: const Icon(Icons.help_outline, size: 20),
                  onPressed: () => showMirrorSecurityDialog(context),
                ),
              ],
            ),
            subtitle: ScalableText(
              '默认使用官方域名 开启后切换镜像站',
              style: TextStyle(color: Colors.grey, fontSize: AppFontSize.s14),
            ),
            trailing: SizedBox(
              width: 50,
              child: Switch(
                value: isMirrorMode,
                onChanged: onToggleMirrorMode,
              ),
            ),
          ),

          IgnorePointer(
            ignoring: !isMirrorMode,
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

                return Material(
                  borderRadius: BorderRadius.circular(12),
                  clipBehavior: Clip.antiAlias,
                  animationDuration: const Duration(milliseconds: 300),
                  color: resolveNetworkSectionCardColor(context, isMirrorMode),
                  child: Padding(
                    padding: PaddingV6,
                    child: ValueListenableBuilder<bool>(
                      valueListenable: isLoadingMirrorsNotifier,
                      builder: (_, isLoading, _) {
                        return Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(left: 16, right: 8),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  ScalableText(
                                    'bangumi.wiki 可用镜像',
                                    style: TextStyle(
                                      color: subtitleHintColor,
                                      fontSize: AppFontSize.s12,
                                    ),
                                  ),

                                  if (isLoading)
                                    const Padding(
                                      padding: EdgeInsets.all(8),
                                      child: SizedBox(
                                        height: 16,
                                        width: 16,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      ),
                                    )
                                  else
                                    TextButton.icon(
                                      onPressed: onRefreshMirrors,
                                      icon: const Icon(Icons.refresh, size: 16),
                                      label: const ScalableText('刷新列表'),
                                    ),
                                ],
                              ),
                            ),

                            if (displayMirrors.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: ScalableText(
                                    isLoading ?
                                      '正在获取 bangumi.wiki 可用镜像列表...' :
                                      '暂未获取到可用镜像，可点击上方刷新或使用下方自定义镜像域名',
                                    style: TextStyle(
                                      color: subtitleHintColor,
                                      fontSize: AppFontSize.s12,
                                    ),
                                  ),
                                ),
                              ),

                            for (final mirror in displayMirrors)
                              MirrorOptionTile(
                                mirror: mirror,
                                selected: selectedMirrorMode == mirror.baseDomain,
                                subtitleHintColor: subtitleHintColor,
                                disabledTextColor: disabledTextColor,
                                onSelect: () => onSelectMirrorMode(
                                  mirror.baseDomain,
                                  displayMirrors,
                                ),
                              ),

                            CustomMirrorTile(
                              selected: selectedMirrorMode == BangumiHostConfig.customMode,
                              isMirrorMode: isMirrorMode,
                              currentCustomDomain: currentCustomDomain,
                              subtitleHintColor: subtitleHintColor,
                              controller: customMirrorController,
                              onChanged: onCustomMirrorChanged,
                              onApply: onApplyCustomMirror,
                            ),

                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                              child: Row(
                                spacing: 6,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Icon(
                                      Icons.info_outline,
                                      size: 15,
                                      color: subtitleHintColor,
                                    ),
                                  ),

                                  Expanded(
                                    child: ScalableText(
                                      '注意：发帖/回帖的 Turnstile 验证受官方域名绑定限制仍走官方 next.bgm.tv；部分镜像站若对 API 子域开启人机验证（如 Anubis），可能导致接口返回网页而非 JSON，建议切换其他可用镜像或官方源。',
                                      style: TextStyle(
                                        color: subtitleHintColor,
                                        fontSize: AppFontSize.s12,
                                      ),
                                    ),
                                  ),
                                ],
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
  required final Color subtitleHintColor,
  required final Color disabledTextColor,
  required final VoidCallback onSelect,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    if (mirror.isApiComplete) {
      return CheckboxListTile(
        controlAffinity: ListTileControlAffinity.leading,
        value: selected,
        title: Row(
          spacing: 8,
          children: [
            Flexible(
              child: ScalableText(
                mirror.name,
                overflow: TextOverflow.ellipsis,
              ),
            ),

            if (mirror.recommended)
              MirrorBadgeChip(
                label: '推荐',
                backgroundColor: getCurrentThemeColor(context).withValues(alpha: 0.25),
              ),
          ],
        ),
        subtitle: ScalableText(
          '${mirror.mainHost} / ${mirror.apiHost} / ${mirror.nextHost}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: subtitleHintColor, fontSize: AppFontSize.s12),
        ),
        onChanged: (_) => onSelect(),
      );
    }

    return ListTile(
      enabled: false,
      leading: const Checkbox(
        value: false,
        onChanged: null,
      ),
      title: Row(
        spacing: 8,
        children: [
          Flexible(
            child: ScalableText(
              mirror.name,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: disabledTextColor),
            ),
          ),

          MirrorBadgeChip(
            label: 'api不完整',
            backgroundColor: Colors.red.withValues(alpha: 0.18),
            textColor: judgeDarknessMode(context) ? Colors.red.shade300 : Colors.red,
          ),
        ],
      ),
      subtitle: ScalableText(
        '非完整api镜像支持',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: disabledTextColor, fontSize: AppFontSize.s12),
      ),
    );
  }
}

class const CustomMirrorTile({
  super.key,
  required final bool selected,
  required final bool isMirrorMode,
  required final String currentCustomDomain,
  required final Color subtitleHintColor,
  required final TextEditingController controller,
  required final ValueChanged<String> onChanged,
  required final VoidCallback onApply,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return CheckboxListTile(
      controlAffinity: ListTileControlAffinity.leading,
      value: selected,
      title: const ScalableText('自定义镜像域名'),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            NetworkConfigScrollTextField(
              height: 44,
              child: TextField(
                controller: controller,
                onChanged: onChanged,
                onSubmitted: (_) => onApply(),
                decoration: const InputDecoration(
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  hintText: '输入镜像根域名，如 agm.lat',
                  hintStyle: TextStyle(color: Colors.grey),
                  border: OutlineInputBorder(),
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
                style: TextStyle(color: subtitleHintColor, fontSize: AppFontSize.s12),
              ),
          ],
        ),
      ),
      onChanged: (_) => onApply(),
    );
  }
}

/// 网页与 API 连通性检查区块。
class const ConnectivityCheckSection({
  super.key,
  required final List<MapEntry<String, String>> testEntries,
  required final List<ValueNotifier<LatencyTestState>> latencyNotifiers,
  required final VoidCallback onTestAll,
  required final ValueChanged<int> onTestSingle,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 25),
          child: ListTile(
            leading: const Icon(Icons.wifi),
            title: const ScalableText('网页与API连通性检查'),
            subtitle: ScalableText(
              '点击对应项目可以单独测试',
              style: TextStyle(color: Colors.grey, fontSize: AppFontSize.s14),
            ),
            trailing: TextButton(
              onPressed: onTestAll,
              child: const Text("全部测试"),
            ),
          ),
        ),

        Material(
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          color: getCurrentThemeColor(context).withValues(alpha: 0.15),
          child: Padding(
            padding: PaddingV6,
            child: ListView(
              physics: const NeverScrollableScrollPhysics(),
              itemExtent: kToolbarHeight,
              shrinkWrap: true,
              children: List.generate(testEntries.length, (index) {
                final MapEntry<String, String> entry = testEntries[index];

                return ListTile(
                  title: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      ScalableText(entry.key),
                      ValueListenableBuilder<LatencyTestState>(
                        valueListenable: latencyNotifiers[index],
                        builder: (_, state, _) => LatencyStatusIndicator(state: state),
                      ),
                    ],
                  ),
                  subtitle: ScalableText(
                    entry.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.grey, fontSize: AppFontSize.s12),
                  ),
                  onTap: () => onTestSingle(index),
                );
              }),
            ),
          ),
        ),
      ],
    );
  }
}

class const LatencyStatusIndicator({
  super.key,
  required final LatencyTestState state,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return switch (state) {
      LatencyIdle() => const SizedBox.shrink(),
      LatencyLoading() => const SizedBox(
        height: 25,
        width: 25,
        child: CircularProgressIndicator(strokeWidth: 3),
      ),
      LatencyTimeout() => ScalableText(
        "TimeOut",
        style: TextStyle(color: Colors.red, fontSize: AppFontSize.s12),
      ),
      LatencyResult(:final milliseconds) => ScalableText(
        "$milliseconds ms",
        style: TextStyle(
          color:
            milliseconds >= 2000 ?
            Colors.red :
            (milliseconds > 500 ? Colors.orange : Colors.green),
          fontSize: AppFontSize.s12,
        ),
      ),
    };
  }
}
