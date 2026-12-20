import 'dart:math';

import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/internal/proxy_cache.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/judge.dart';
import 'package:bangu_lite/models/providers/bangumi_model.dart';
import 'package:bangu_lite/widgets/fragments/image_not_available.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:bangu_lite/widgets/fragments/unvisible_response.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class const BuildDetailImages({
  super.key,
  final int? imageID,
  final String? imageName,
  final String? detailImageUrl,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {

    final bangumiModel = context.read<BangumiModel>();

    final imageConstraint = BoxConstraints(
      minHeight: MediaQuery.orientationOf(context) == Orientation.landscape ? 300 : 200,
      minWidth: MediaQuery.orientationOf(context) == Orientation.landscape ? 200 : 133,
    );

    final bool darkMode = judgeDarknessMode(context);
    final String? resolvedImageUrl = detailImageUrl;

    return resolvedImageUrl != null ?

    CachedNetworkImage(
      imageUrl: resolvedImageUrl,
      httpHeaders: HttpApiClient.browserHeader,
      cacheManager: ProxyCacheManager.resolve(
        useProxy: judgeIsProxyMode(context),
        proxyAddress: HttpApiClient.currentProxyAddress,
      ),
      imageBuilder: (_, imageProvider) {
        if (bangumiModel.imageColor == null && !bangumiModel.isExtractingColor) {
          bangumiModel.isExtractingColor = true;
          ColorScheme.fromImageProvider(provider: imageProvider).then((coverScheme) {
            debugPrint("parse Picture:${coverScheme.primary}");
            bangumiModel.getThemeColor(coverScheme.primary, darkMode: darkMode);
          }).catchError((Object error) {
            debugPrint("[BuildDetailImages] extract color failed: $error");
          }).whenComplete(() {
            bangumiModel.isExtractingColor = false;
          });
        }

        return UnVisibleResponse(
          onTap: () {
            Navigator.pushNamed(
              context,
              Routes.photoView,
              arguments: {
                "imageProvider":imageProvider,
                "name": imageName
              },
            );

          },
          child: Container(
            constraints: imageConstraint,
            decoration: BoxDecoration(
              image: DecorationImage(
                image: imageProvider,
                fit: BoxFit.cover,
              ),
              borderRadius: BorderRadius.circular(16)
            ),
          ),
        );
      },
      errorWidget: (context, url, error) {
        return Container(
          constraints: imageConstraint,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            color: Colors.grey.withValues(alpha: 0.5),
          ),
          child: const Center(child: ImageNotAvailable())
        );
      },

      progressIndicatorBuilder: (_, _, progress) {

        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: Colors.grey,
          ),

          constraints: imageConstraint,

          child: const Center(
            child: ScalableText("loading..."),
          ),
        );

      },
    )
      :  

      Image.asset(
        'assets/icons/icon.png',
        width: max(MediaQuery.sizeOf(context).height * 1 / 4, MediaQuery.sizeOf(context).width * 1 / 6),
        height: max(MediaQuery.sizeOf(context).height * 1 / 4, MediaQuery.sizeOf(context).width * 1 / 6),
      );

  }
}
