import 'package:bangu_lite/hive/config_model.dart';
import 'package:bangu_lite/internal/bangumi_mirror.dart';
import 'package:bangu_lite/widgets/dialogs/general_transition_dialog.dart';
import 'package:flutter/material.dart';

/// 判断当前是否处于「既未启用有效代理，也未启用镜像站」的初始直连状态
bool shouldGuideNetworkSetup(AppConfig config) {
  final bool hasProxyEnabled =
    (config.isProxyMode ?? false) &&
    (config.currentProxyAddress ?? '').trim().isNotEmpty;

  final bool hasMirrorEnabled =
    (config.isMirrorMode ?? false) || BangumiHostConfig.isUsingMirror;

  return !hasProxyEnabled && !hasMirrorEnabled;
}

/// 初始无代理且无镜像站加载超时时，弹出引导前往网络配置页的弹窗
Future<bool?> showNetworkSetupGuideDialog(BuildContext context) async {
  final dynamic result = await showTransitionAlertDialog(
    context,
    title: '网络连接超时',
    content:
      '未能连接到 Bangumi 官方接口（已超时 5 秒），且当前未启用代理或镜像站。\n\n'
      '建议前往「网络配置与检测」开启镜像站或配置网络代理，以正常加载番剧数据。',
    cancelText: '稍后再说',
    confirmText: '前往网络设置',
    cancelAction: () => false,
    confirmAction: () => true,
  );

  return result is bool ? result : false;
}
