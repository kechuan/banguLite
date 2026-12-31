import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:bangu_lite/internal/hive.dart';
import 'package:bangu_lite/internal/platforms/ios_photos.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:docman/docman.dart';
import 'package:flutter/material.dart';

final RegExp invalidFileNameCharRegExp = RegExp(r'[\\/:*?"<>|\r\n]+');

/// 清洗跨平台文件名，避免番剧标题中的非法路径字符导致写文件异常。
String sanitizeImageFileName(String? rawName, {DateTime? now}) {
  final DateTime timestamp = now ?? DateTime.now();
  final String fallbackName =
    "image-${convertDigitNumString(timestamp.year)}-${convertDigitNumString(timestamp.month)}-${convertDigitNumString(timestamp.day)} "
    "${convertDigitNumString(timestamp.hour)}-${convertDigitNumString(timestamp.minute)}-${convertDigitNumString(timestamp.second)}";

  if (rawName == null) return "$fallbackName.png";

  String cleaned = rawName
    .replaceAll(invalidFileNameCharRegExp, '_')
    .trim()
    .replaceAll(RegExp(r'\.+$'), '')
    .trim();

  if (cleaned.isEmpty) {
    cleaned = fallbackName;
  }

  return cleaned.toLowerCase().endsWith('.png') ? cleaned : "$cleaned.png";
}

/// 从 [ImageProvider] 提取单帧 PNG 字节，立即摘除监听并释放 [ImageInfo] 避免动图重复回调或 GPU 泄漏。
Future<Uint8List?> getImageBytesFromImageProvider(ImageProvider imageProvider) async {
  final ImageStream stream = imageProvider.resolve(ImageConfiguration.empty);
  final Completer<Uint8List?> completer = Completer<Uint8List?>();
  bool resolved = false;

  late ImageStreamListener listener;

  listener = ImageStreamListener(
    (ImageInfo imageInfo, bool synchronousCall) async {
      if (resolved) {
        imageInfo.dispose();
        return;
      }
      resolved = true;
      stream.removeListener(listener);

      try {
        final ui.Image image = imageInfo.image;
        final ByteData? byteData = await image.toByteData(format: ui.ImageByteFormat.png);
        if (!completer.isCompleted) {
          completer.complete(byteData?.buffer.asUint8List());
        }
      } catch (e) {
        debugPrint('Error encoding image bytes: $e');
        if (!completer.isCompleted) {
          completer.complete(null);
        }
      } finally {
        imageInfo.dispose();
      }
    },
    onError: (Object exception, StackTrace? stackTrace) {
      if (resolved) return;
      resolved = true;
      stream.removeListener(listener);
      debugPrint('Error loading image: $exception');
      if (!completer.isCompleted) {
        completer.complete(null);
      }
    },
  );

  stream.addListener(listener);
  return completer.future;
}

Future<String?> getStoragePath({Future<String?> Function()? fallbackAction}) async {
  if (Platform.isAndroid) {
    final permissionsList = await DocManPermissionManager().list();

    if (permissionsList.isEmpty) {
      return await fallbackAction?.call();
    }

    // 按时间从新到旧排序，并释放历史多余权限
    permissionsList.sort((pre, next) => next.time.compareTo(pre.time));

    for (int index = 1; index < permissionsList.length; index++) {
      unawaited(DocManPermissionManager().release(permissionsList[index].uri));
    }

    return permissionsList.first.uri;
  }

  return MyHive.downloadImageDir?.path;
}

Future<bool> saveImageFile({
  String? targetWriteInPath,
  Uint8List? selectedDocFileData,
  String? name,
}) async {
  if (selectedDocFileData == null) {
    return false;
  }

  final String resultName = sanitizeImageFileName(name);

  if (Platform.isIOS) {
    final IosPhotoSaveResult result = await saveImageToIosPhotos(
      selectedDocFileData,
      fileName: resultName,
    );
    return result.saved;
  }

  if (targetWriteInPath == null || targetWriteInPath.isEmpty) {
    return false;
  }

  try {
    if (Platform.isAndroid) {
      final targetWriteDocument = await DocumentFile.fromUri(targetWriteInPath);

      if ((targetWriteDocument?.isDirectory ?? false) && (targetWriteDocument?.canCreate ?? false)) {
        final createdFile = await targetWriteDocument!.createFile(
          name: resultName,
          bytes: selectedDocFileData,
        );
        if (createdFile != null) {
          debugPrint("image $resultName created!");
          return true;
        }
      }

      return false;
    }

    final Directory targetWriteDirectory = Directory(targetWriteInPath);
    await targetWriteDirectory.create(recursive: true);

    final File targetWriteFile = File(
      "${targetWriteDirectory.path}${Platform.pathSeparator}$resultName",
    );
    await targetWriteFile.writeAsBytes(selectedDocFileData);
    return true;
  } catch (e) {
    debugPrint('[ImageStorageService] saveImageFile error: $e');
    return false;
  }
}
