import 'dart:async';

import 'package:bangu_lite/internal/bangumi_mirror.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/services/network_latency_service.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/lite_page_header.dart';
import 'package:bangu_lite/widgets/components/network_config_panels.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:ff_annotation_route_library/ff_annotation_route_library.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

export 'package:bangu_lite/internal/services/network_latency_service.dart';

Map<String, String> buildConnectionTestUrlMap() => {
  '网页主站测试': BangumiWebUrls.baseUrl,
  'API v0 测试': BangumiAPIUrls.baseUrl,
  'API next 测试': BangumiAPIUrls.newUrl,
  'OAuth登录测试': BangumiWebUrls.oAuth,
  'turnstile回帖验证测试': BangumiWebUrls.turnstileAuth(),
  'bgm内置图片源测试': '${BangumiAPIUrls.baseResourceUrl}/img/smiles/blake/blake_01.gif',
};

/// 独立路由入口：网络配置与检测页面（窄屏作为二级页，宽屏亦可直接打开）。
@FFRoute(name: 'networkConfig')
class const NetworkConfigPage({
  super.key,
  final Future<List<BangumiMirrorOption>> Function()? fetchMirrors,
}) extends StatelessWidget {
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
            title: '网络配置与检测',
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
                child: NetworkConfigContent(
                  isLandscape: isLandscape,
                  fetchMirrors: fetchMirrors,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 可嵌入桌面端设置右侧内容区或独立页的网络配置主体。
class const NetworkConfigContent({
  super.key,
  final bool isLandscape = false,
  final Future<List<BangumiMirrorOption>> Function()? fetchMirrors,
}) extends StatefulWidget {
  @override
  State<NetworkConfigContent> createState() => NetworkConfigContentState();
}

class NetworkConfigContentState extends State<NetworkConfigContent> {
  final TextEditingController httpProxyAddressEditingController = TextEditingController();
  final TextEditingController customMirrorEditingController = TextEditingController();
  late final IndexModel indexModel = context.read<IndexModel>();

  final ValueNotifier<List<BangumiMirrorOption>> wikiMirrorsNotifier =
    ValueNotifier<List<BangumiMirrorOption>>(const []);

  final ValueNotifier<bool> isLoadingMirrorsNotifier = ValueNotifier<bool>(false);

  late final List<ValueNotifier<LatencyTestState>> latencyResultNotifierList = List.generate(
    buildConnectionTestUrlMap().length,
    (_) => ValueNotifier<LatencyTestState>(const LatencyIdle()),
    growable: false,
  );

  late final List<int> itemLatencyEpochs = List<int>.filled(
    buildConnectionTestUrlMap().length,
    0,
  );
  int globalLatencyEpoch = 0;

  String resolveSavedProxyAddress() {
    final String storedAddress = (indexModel.userConfig.currentProxyAddress ?? '').trim();

    return storedAddress.isNotEmpty ?
      storedAddress :
      HttpApiClient.currentProxyAddress.trim();
  }

  String? resolveActiveTestProxyAddress() {
    if (indexModel.userConfig.isProxyMode != true) return null;
    final String address = httpProxyAddressEditingController.text.trim();
    return address.isNotEmpty ? address : null;
  }

  void applyHttpProxyAddress(String proxyAddress) {
    HttpApiClient.currentProxyAddress = proxyAddress;
    HttpApiClient.client.httpClientAdapter = HttpApiClient.configHTTPProxySetting(proxyAddress);
  }

  @override
  void initState() {
    super.initState();
    httpProxyAddressEditingController.text = resolveSavedProxyAddress();
    customMirrorEditingController.text = indexModel.userConfig.customMirrorDomain ?? '';
    refreshWikiMirrors();
  }

  @override
  void dispose() {
    globalLatencyEpoch += 1;
    disposeLatencyTestClient();
    httpProxyAddressEditingController.dispose();
    customMirrorEditingController.dispose();
    wikiMirrorsNotifier.dispose();
    isLoadingMirrorsNotifier.dispose();

    for (final latencyNotifier in latencyResultNotifierList) {
      latencyNotifier.dispose();
    }

    super.dispose();
  }

  void clearLatencyResults() {
    globalLatencyEpoch += 1;
    for (int i = 0; i < latencyResultNotifierList.length; i++) {
      itemLatencyEpochs[i] += 1;
      latencyResultNotifierList[i].value = const LatencyIdle();
    }
  }

  Future<void> runLatencyCheckForIndex({
    required int index,
    required String targetUrl,
    required String? proxyAddress,
    required int expectedGlobalEpoch,
    required int expectedItemEpoch,
  }) async {
    final int value = await checkLatency(
      targetUrl: targetUrl,
      proxyAddress: proxyAddress,
    );

    debugPrint("[Network Latency] $targetUrl $value ms");

    if (
      !mounted ||
      globalLatencyEpoch != expectedGlobalEpoch ||
      itemLatencyEpochs[index] != expectedItemEpoch
    ) {
      return;
    }

    latencyResultNotifierList[index].value =
      value < 0 ? const LatencyTimeout() : LatencyResult(value);
  }

  void runAllLatencyChecks(List<MapEntry<String, String>> entries) {
    final String? proxyAddress = resolveActiveTestProxyAddress();
    final int batchGlobalEpoch = ++globalLatencyEpoch;
    final Map<String, List<int>> hostIndexGroups = {};

    for (int index = 0; index < entries.length; index++) {
      itemLatencyEpochs[index] += 1;
      latencyResultNotifierList[index].value = const LatencyLoading();

      final String targetUrl = entries[index].value;
      final String hostKey = Uri.tryParse(targetUrl)?.host ?? "$index";
      hostIndexGroups.putIfAbsent(hostKey, () => []).add(index);
    }

    unawaited(
      Future.wait(
        hostIndexGroups.values.map((indexGroup) async {
          for (final index in indexGroup) {
            if (!mounted || globalLatencyEpoch != batchGlobalEpoch) return;
            await runLatencyCheckForIndex(
              index: index,
              targetUrl: entries[index].value,
              proxyAddress: proxyAddress,
              expectedGlobalEpoch: batchGlobalEpoch,
              expectedItemEpoch: itemLatencyEpochs[index],
            );
          }
        }),
      ),
    );
  }

  void runSingleLatencyCheck(int index, String targetUrl) {
    final int expectedGlobalEpoch = globalLatencyEpoch;
    final int expectedItemEpoch = ++itemLatencyEpochs[index];
    latencyResultNotifierList[index].value = const LatencyLoading();

    unawaited(
      runLatencyCheckForIndex(
        index: index,
        targetUrl: targetUrl,
        proxyAddress: resolveActiveTestProxyAddress(),
        expectedGlobalEpoch: expectedGlobalEpoch,
        expectedItemEpoch: expectedItemEpoch,
      ),
    );
  }

  Future<void> refreshWikiMirrors() async {
    if (isLoadingMirrorsNotifier.value) return;

    isLoadingMirrorsNotifier.value = true;

    try {
      final fetchedMirrors =
        await (widget.fetchMirrors ?? BangumiMirrorOption.fetchWikiMirrors)();

      if (!mounted) return;

      wikiMirrorsNotifier.value = fetchedMirrors;

      final bool isMirrorEnabled = indexModel.userConfig.isMirrorMode ?? false;
      final String savedMode = (indexModel.userConfig.bangumiMirrorMode ?? '').trim();

      if (!isMirrorEnabled) return;

      if (savedMode.isEmpty) {
        final BangumiMirrorOption? defaultChoice =
          BangumiHostConfig.selectDefaultMirror(fetchedMirrors);
        if (defaultChoice != null) {
          indexModel.updateBangumiMirror(
            mirrorMode: defaultChoice.baseDomain,
            availableMirrors: fetchedMirrors,
          );
        }
      } else if (savedMode != BangumiHostConfig.customMode) {
        BangumiHostConfig.applyConfig(
          isMirrorMode: true,
          mirrorMode: savedMode,
          customDomain: indexModel.userConfig.customMirrorDomain,
          availableMirrors: fetchedMirrors,
        );
      }
    } catch (e) {
      debugPrint('[NetworkConfigContent] refreshWikiMirrors error: $e');
    } finally {
      if (mounted) {
        isLoadingMirrorsNotifier.value = false;
      }
    }
  }

  void toggleProxyMode(bool enabled) {
    final String savedProxyAddress = resolveSavedProxyAddress();
    httpProxyAddressEditingController.text = savedProxyAddress;
    clearLatencyResults();
    indexModel.updateProxyMode(enabled);
    applyHttpProxyAddress(enabled ? savedProxyAddress : '');
  }

  void saveProxyAddress() {
    final String savedProxyAddress = httpProxyAddressEditingController.text.trim();
    httpProxyAddressEditingController.text = savedProxyAddress;
    clearLatencyResults();
    applyHttpProxyAddress(savedProxyAddress);
    indexModel.updateCurrentProxyAddress(savedProxyAddress);
  }

  void toggleMirrorMode(bool enabled) {
    clearLatencyResults();

    indexModel.updateMirrorMode(
      enabled,
      availableMirrors: wikiMirrorsNotifier.value,
    );
  }

  void selectMirrorMode(
    String mirrorMode, {
    List<BangumiMirrorOption> availableMirrors = const [],
  }) {
    clearLatencyResults();

    indexModel.updateBangumiMirror(
      mirrorMode: mirrorMode,
      availableMirrors: availableMirrors,
    );
  }

  void applyCustomMirror() {
    final cleanedDomain = BangumiMirrorOption.cleanMirrorDomain(
      customMirrorEditingController.text,
    );

    customMirrorEditingController.text = cleanedDomain;

    clearLatencyResults();

    indexModel.updateBangumiMirror(
      mirrorMode: BangumiHostConfig.customMode,
      customDomain: cleanedDomain,
    );
  }

  @override
  Widget build(BuildContext context) {
    final double sectionSpacing = widget.isLandscape ? 18 : 12;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: sectionSpacing,
      children: [
        Selector<IndexModel, (bool, bool)>(
          selector: (_, model) => (
            model.userConfig.isProxyMode ?? false,
            model.userConfig.isImgTagProxy ?? true,
          ),
          builder: (_, proxyConfig, _) {
            final (isProxyMode, isImgTagProxy) = proxyConfig;

            return ProxyConfigSection(
              isProxyMode: isProxyMode,
              isImgTagProxy: isImgTagProxy,
              proxyAddressController: httpProxyAddressEditingController,
              onToggleProxyMode: toggleProxyMode,
              onSaveProxyAddress: saveProxyAddress,
              onToggleImgTagProxy: indexModel.updateImageTagProxyMode,
              isLandscape: widget.isLandscape,
            );
          },
        ),

        Selector<IndexModel, (bool, String, String)>(
          selector: (_, model) => (
            model.userConfig.isMirrorMode ?? false,
            model.userConfig.bangumiMirrorMode ?? '',
            model.userConfig.customMirrorDomain ?? '',
          ),
          builder: (_, mirrorConfig, _) {
            final (isMirrorMode, currentMirrorMode, currentCustomDomain) = mirrorConfig;
            final List<MapEntry<String, String>> testEntries =
              buildConnectionTestUrlMap().entries.toList(growable: false);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: sectionSpacing,
              children: [
                MirrorConfigSection(
                  isMirrorMode: isMirrorMode,
                  currentMirrorMode: currentMirrorMode,
                  currentCustomDomain: currentCustomDomain,
                  wikiMirrorsNotifier: wikiMirrorsNotifier,
                  isLoadingMirrorsNotifier: isLoadingMirrorsNotifier,
                  customMirrorController: customMirrorEditingController,
                  isLandscape: widget.isLandscape,
                  onToggleMirrorMode: (status) {
                    toggleMirrorMode(status);
                    showRequestSnackBar(
                      message: '切换后请重新启动app以完整生效',
                      requestStatus: true,
                      backgroundColor: getCurrentThemeColor(context),
                    );
                  },
                  onRefreshMirrors: refreshWikiMirrors,
                  onSelectMirrorMode: (mirrorMode, availableMirrors) =>
                    selectMirrorMode(
                      mirrorMode,
                      availableMirrors: availableMirrors,
                    ),
                  onCustomMirrorChanged: (value) {
                    if (
                      isMirrorMode &&
                      currentMirrorMode == BangumiHostConfig.customMode
                    ) {
                      clearLatencyResults();
                      indexModel.updateBangumiMirror(
                        mirrorMode: BangumiHostConfig.customMode,
                        customDomain: value,
                      );
                    }
                  },
                  onApplyCustomMirror: applyCustomMirror,
                ),

                ConnectivityCheckSection(
                  testEntries: testEntries,
                  latencyNotifiers: latencyResultNotifierList,
                  isLandscape: widget.isLandscape,
                  onTestAll: () => runAllLatencyChecks(testEntries),
                  onTestSingle: (index) => runSingleLatencyCheck(
                    index,
                    testEntries[index].value,
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
