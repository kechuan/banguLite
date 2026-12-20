import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/widgets/dialogs/general_transition_dialog.dart';
import 'package:docman/docman.dart';
import 'package:flutter/material.dart';

Future<String?> initialImageStorageDialog(BuildContext context) async {
  void showSafeToaster(String message) {
    if (!context.mounted) return;
    fadeToaster(
      color: getCurrentThemeColor(context),
      context: context,
      message: message,
    );
  }

  final dynamic result = await showTransitionAlertDialog(
    context,
    title: "初始化公共目录存储",
    content: "BanguLite 需求在公共目录下创建一个文件夹以存放用户保存的图片",
    cancelAction: () {
      return null;
    },
    confirmAction: () async {
      showSafeToaster("正在唤起系统目录选择器");

      final selectedDir = await DocManPicker().directory(
        initDir: "content://com.android.externalstorage.documents/tree/primary%3ADownload",
      );

      debugPrint("selectedDir: $selectedDir");

      if (selectedDir == null) {
        showSafeToaster("已取消目录选择");
        return null;
      }

      return selectedDir.uri;
    },
  );

  return result is String ? result : null;
}
