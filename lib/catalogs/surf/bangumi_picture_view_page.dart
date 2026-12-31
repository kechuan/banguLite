import 'dart:io';

import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/platforms/ios_photos.dart';
import 'package:bangu_lite/internal/services/image_storage_service.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/widgets/dialogs/general_transition_dialog.dart';
import 'package:bangu_lite/widgets/dialogs/initial_image_storage_dialog.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:ff_annotation_route_library/ff_annotation_route_library.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:photo_view/photo_view.dart';

export 'package:bangu_lite/internal/services/image_storage_service.dart';

@FFRoute(name: '/photoView')
class const BangumiPictureViewPage({
  super.key,
  required final ImageProvider imageProvider,
  final String? name,
}) extends StatefulWidget {
  @override
  State<BangumiPictureViewPage> createState() => _BangumiPictureViewPageState();
}

class _BangumiPictureViewPageState extends State<BangumiPictureViewPage> {
  final PhotoViewController imageViewController = PhotoViewController();
  bool isSaving = false;

  @override
  void dispose() {
    imageViewController.dispose();
    super.dispose();
  }

  Future<void> handleSaveImage() async {
    if (isSaving) return;
    isSaving = true;

    try {
      if (Platform.isIOS) {
        final Uint8List? imageBytes = await getImageBytesFromImageProvider(
          widget.imageProvider,
        );
        if (!mounted) return;

        if (imageBytes == null) {
          fadeToaster(
            color: getCurrentThemeColor(context),
            context: context,
            message: "图片读取失败",
          );
          return;
        }

        final IosPhotoSaveResult result = await saveImageToIosPhotos(
          imageBytes,
          fileName: sanitizeImageFileName(widget.name),
        );
        if (!mounted) return;

        if (result.saved) {
          fadeToaster(
            color: getCurrentThemeColor(context),
            context: context,
            message: "已保存图片至系统相册",
          );
        } else if (result.errorCode == 'permission_denied') {
          showTransitionAlertDialog(
            context,
            title: "需要相册写入权限",
            content: "保存图片需要访问系统相册的写入权限，是否前往系统设置开启？",
            confirmText: "前往设置",
            confirmAction: openIosAppSettings,
          );
        } else {
          fadeToaster(
            color: getCurrentThemeColor(context),
            context: context,
            message: result.message ?? "保存失败",
          );
        }
        return;
      }

      final String? storagePath = await getStoragePath(
        fallbackAction: () async {
          if (!mounted) return null;
          return initialImageStorageDialog(context);
        },
      );
      final imageBytes = await getImageBytesFromImageProvider(widget.imageProvider);

      final bool saved = await saveImageFile(
        targetWriteInPath: storagePath,
        selectedDocFileData: imageBytes,
        name: widget.name,
      );

      if (!mounted) return;
      fadeToaster(
        color: getCurrentThemeColor(context),
        context: context,
        message: saved ? "已保存内容至目录中" : "保存失败",
      );
    } catch (e) {
      debugPrint('[BangumiPictureViewPage] save error: $e');
      if (!mounted) return;
      fadeToaster(
        color: getCurrentThemeColor(context),
        context: context,
        message: "保存失败",
      );
    } finally {
      isSaving = false;
    }
  }

  void handleMouseScrollZoom(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;

    final double? currentScale = imageViewController.value.scale;
    if (currentScale == null) return;

    final double delta = event.scrollDelta.dy > 0 ? -0.1 : 0.1;
    final double maxScale = (PhotoViewComputedScale.covered * 2).multiplier;

    imageViewController.value = PhotoViewControllerValue(
      position: imageViewController.value.position,
      scale: (currentScale + delta).clamp(0.1, maxScale),
      rotation: imageViewController.value.rotation,
      rotationFocusPoint: imageViewController.value.rotationFocusPoint,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: ScalableText(widget.name ?? "图片查看"),
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: handleSaveImage,
          ),
        ],
        backgroundColor: Colors.transparent,
        systemOverlayStyle:
          Theme.of(context).brightness == Brightness.dark ?
          const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
          ) :
          const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
          ),
      ),
      body: Listener(
        onPointerSignal: handleMouseScrollZoom,
        child: PhotoView(
          controller: imageViewController,
          minScale: 0.1,
          maxScale: PhotoViewComputedScale.covered * 2,
          imageProvider: widget.imageProvider,
        ),
      ),
    );
  }
}
