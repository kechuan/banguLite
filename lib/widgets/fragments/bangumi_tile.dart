import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/internal/utils/judge.dart';
import 'package:bangu_lite/models/informations/subjects/bangumi_details.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/fragments/cached_image_loader.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class BangumiListTile extends StatelessWidget {
  const BangumiListTile({
    super.key,
    this.imageSize = const Size(100, 150),
  });

  final Size imageSize;

  @override
  Widget build(BuildContext context) {

    // 需要排序变更 必须使用watch监控变化位置
    final bangumiDetails = context.watch<BangumiDetails?>();
    final onTap = context.read<BangumiListTileConfig?>()?.onTap;
    final subtitle = context.read<BangumiListTileConfig?>()?.subtitle;
    final trailing = context.read<BangumiListTileConfig?>()?.trailing;

    if (bangumiDetails == null) return const SizedBox();

    final bool isDark = judgeDarknessMode(context);
    final Color themeColor = getCurrentThemeColor(context);
    final Color subtleBorder = isDark
        ? const Color(0xFF283247)
        : const Color(0xFFE2E8F2);
    final Color secondaryText = isDark
        ? const Color(0xFF9AA6BE)
        : const Color(0xFF627084);

    return ListTile(
      contentPadding: PaddingH12V6,
      title: Row(
        spacing: 12,
        children: [

          SizedBox(
            height: imageSize.height,
            width: imageSize.width, // size 1
            child: CachedImageLoader(
              imageUrl: bangumiDetails.coverUrl,
              borderDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
              ),
            )
          ),

          Expanded(
            child: Builder(
              builder: (_) {

                final currentBangumiTime = DateTime.tryParse(bangumiDetails.informationList["air_date"] ?? "");

                return Column(
                  spacing: 6,
                  mainAxisAlignment: MainAxisAlignment.start,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [

                    ScalableText(
                      bangumiDetails.name ?? "name",
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),

                    DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border.all(color: subtleBorder),
                        borderRadius: BorderRadius.circular(6),
                        color: themeColor.withValues(alpha: isDark ? 0.16 : 0.22)
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        child: Builder(
                          builder: (_) {

                            return ScalableText(
                              "${currentBangumiTime?.year ?? "-"} 年 ${currentBangumiTime?.month ?? "-"} 月",

                              style: TextStyle(fontSize: AppFontSize.s12),
                            );
                          }
                        ),
                      ),
                    ),

                    //获取了bgm信息的话。。说不定可以在收藏页面里面 获取到 自己看了多少集??
                    //唉 真是又一个饼啊。。

                    Builder(
                      builder: (_) {

                        int totalEps = bangumiDetails.informationList["eps"] ?? 0;
                        int airedEps = currentBangumiTime != null ? convertAiredEps(currentBangumiTime.toString()) : 0;

                        return ScalableText(
                          "共 $totalEps 话"
                          " · ${ airedEps != 0 ? airedEps >= totalEps ? "已完结" : "更新至第 $airedEps 话" : "暂未放送"}",
                          style: TextStyle(fontSize: AppFontSize.s12, color: secondaryText),
                        );
                      }
                    ),

                    Builder(
                      builder: (_) {

                        return ScalableText(
                          "评分 ${convertDecimalDigitNumString(bangumiDetails.ratingList["score"] ?? 0.0)}"
                          "${bangumiDetails.ratingList["rank"] == 0 ? "" : " #${bangumiDetails.ratingList["rank"]}"}"
                          ,
                          style: TextStyle(fontSize: AppFontSize.s12, color: secondaryText),
                        );
                      }
                    ),

                    Builder(
                      builder: (_) {

                        List resultTagList = bangumiDetails.tagsList.keys.toList();

                        if (resultTagList.length > 3) {
                          resultTagList = resultTagList.sublist(0, 3);
                        }

                        if (resultTagList.isEmpty) {
                          return const SizedBox.shrink();
                        }

                        return ScalableText(
                          resultTagList.join(" / "),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: AppFontSize.s12, color: secondaryText),
                        );
                      }
                    ),

                    subtitle ?? const SizedBox()

                  ]

                );
              }
            ),
          ),

          trailing ?? const SizedBox()

        ],
      ),
      onTap: onTap,

    );
  }
}

class const BangumiListTileConfig({
  final Widget? trailing,
  final Widget? subtitle,
  final void Function()? onTap,
});

class BangumiGridTile extends StatelessWidget {
  const BangumiGridTile({
    super.key,
  });

  @override
  Widget build(BuildContext context) {

    //需要排序变动 必须watch
    final BangumiDetails bangumiDetails = context.watch<BangumiDetails>();
    final void Function()? onTap = context.read<BangumiGridTileConfig>().onTap;

    return GridTile(
      footer: Padding(
        padding: Padding6,
        child: Center(
          child: ScalableText(
            bangumiDetails.name ?? "loading",
            maxLines: 2,
            style: TextStyle(color: Colors.white,fontFamilyFallback: convertSystemFontFamily()),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),

      child: Stack(
        children: [

          Positioned.fill(
            child: CachedImageLoader(imageUrl: bangumiDetails.coverUrl),
          ),

          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: const LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment(0, 0.2),

                  colors: [Color.fromARGB(255, 35, 35, 35), Colors.transparent]
                ),
              ),
            )
          ),

          Positioned.fill(
            child: InkResponse(
              containedInkWell: true,
              hoverColor: Colors.transparent,
              highlightColor: Colors.transparent,
              onTap: onTap,
            )
          )

        ],
      ),

    );
  }
}

class const BangumiGridTileConfig({
  final void Function()? onTap,
  final String? imageUrl,
  final String? bangumiTitle,
});
