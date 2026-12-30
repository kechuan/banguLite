import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const MethodChannel iosPhotosChannel = MethodChannel('io.flutter.banguLite/ios_photos');

class const IosPhotoSaveResult({
  required final bool saved,
  final String? errorCode,
  final String? message,
}) {}

Future<IosPhotoSaveResult> saveImageToIosPhotos(
  Uint8List bytes, {
  required String fileName,
  MethodChannel channel = iosPhotosChannel,
}) async {
  try {
    final dynamic rawResult = await channel.invokeMethod<dynamic>(
      'saveImageToPhotos',
      <String, dynamic>{
        'bytes': bytes,
        'name': fileName,
      },
    );

    if (rawResult is Map) {
      return IosPhotoSaveResult(
        saved: rawResult['saved'] == true,
        errorCode: rawResult['errorCode']?.toString(),
        message: rawResult['message']?.toString(),
      );
    }

    return const IosPhotoSaveResult(
      saved: false,
      errorCode: 'unexpected_response',
      message: '相册保存返回异常',
    );
  } on PlatformException catch (e) {
    debugPrint('[IosPhotos] PlatformException: $e');
    return IosPhotoSaveResult(
      saved: false,
      errorCode: e.code,
      message: e.message ?? '保存图片到相册失败',
    );
  } on MissingPluginException catch (e) {
    debugPrint('[IosPhotos] MissingPluginException: $e');
    return const IosPhotoSaveResult(
      saved: false,
      errorCode: 'missing_plugin',
      message: '当前平台不支持 iOS 相册写入通道',
    );
  }
}

Future<bool> openIosAppSettings({
  MethodChannel channel = iosPhotosChannel,
}) async {
  if (!Platform.isIOS && channel == iosPhotosChannel) return false;

  try {
    final bool? opened = await channel.invokeMethod<bool>('openAppSettings');
    return opened == true;
  } catch (e) {
    debugPrint('[IosPhotos] openAppSettings error: $e');
    return false;
  }
}
