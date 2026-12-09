import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/internal/bangumi_mirror.dart';
import 'package:bangu_lite/internal/proxy_cache.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/judge.dart';
import 'package:bangu_lite/widgets/fragments/image_not_available.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

class const CachedImageLoader({
  super.key,
  final String? imageUrl,
  final bool? photoViewStatus,
  final BoxDecoration? borderDecoration,
  final BoxFit? boxFit,
}) extends StatelessWidget {

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: borderDecoration ?? BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(width: 1)
        ),
      child: Builder(
        builder: (_) {

          if (imageUrl != null) {

            DateTime loadStartTime = DateTime.now();

            return CachedNetworkImage(
              httpHeaders: HttpApiClient.browserHeader,
              cacheManager: ProxyCacheManager.resolve(
                useProxy: judgeIsProxyMode(context),
                proxyAddress: HttpApiClient.currentProxyAddress,
              ),
              imageUrl: BangumiHostConfig.rewriteResourceUrl(imageUrl!),
              imageBuilder: (_, imageProvider) {
                final BoxShape shape = borderDecoration?.shape ?? BoxShape.rectangle;
                return DecoratedBox(
                  decoration: BoxDecoration(
                    shape: shape,
                    image: DecorationImage(
                      image: imageProvider,
                      fit: boxFit ?? BoxFit.cover,
                    ),
                    borderRadius:
                      shape == BoxShape.circle ?
                      null :
                      (borderDecoration?.borderRadius ?? BorderRadius.circular(24)),
                  ),
                );
              },

              errorWidget: (_, url, error) => ImageNotAvailable(reason: error.toString()),

              progressIndicatorBuilder: (_, url, progress) {

                bool showProgressIndicator = false;

                if (DateTime.now().millisecondsSinceEpoch - loadStartTime.millisecondsSinceEpoch > 5000) {
                  showProgressIndicator = true;
                }

                final colorScheme = Theme.of(context).colorScheme;
                final BoxShape shape = borderDecoration?.shape ?? BoxShape.rectangle;
                return DecoratedBox(
                  decoration: BoxDecoration(
                    shape: shape,
                    borderRadius: shape == BoxShape.circle
                        ? null
                        : (borderDecoration?.borderRadius ?? BorderRadius.circular(16)),
                    color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
                  ),
                  child: Center(
                    child: ScalableText(
                      "loading... ${showProgressIndicator ? "${((progress.progress ?? 0.0) * 100).toStringAsFixed(2)}%" : ""}",
                      style: TextStyle(
                        fontSize: 12,
                        color: colorScheme.onSurfaceVariant.withValues(alpha: 0.72),
                      ),
                    ),
                  ),
                );

              },
            );
          }

          else {
            return const ImageNotAvailable(reason: "empty Url"); //null 
          }
        }
      )
    );
  }

  void photoView(BuildContext context, ImageProvider imageProvider) {
    Navigator.pushNamed(
      context,
      Routes.photoView,
      arguments: {"imageProvider":imageProvider},
    );
  }
}


