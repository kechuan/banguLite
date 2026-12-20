import 'package:bangu_lite/catalogs/subject/bangumi_detail_page.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/models/informations/subjects/bangumi_details.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/transition_container.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_tile.dart';
import 'package:bangu_lite/widgets/fragments/cached_image_loader.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// 番剧绿色等宽评分胶囊（供热番轮播、每日放送与筛选页共用）。
class const BangumiScoreBadge({
  super.key,
  required final double score,
  final double? fontSize,
  final bool showEmptyPlaceholder = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    if (score <= 0 && !showEmptyPlaceholder) {
      return const SizedBox.shrink();
    }

    final palette = AppSurfacePalette.of(context);

    return Container(
      padding: PaddingH6,
      decoration: BoxDecoration(
        color: palette.machaSoft,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        score > 0 ? convertDecimalDigitNumString(score) : '-.-',
        style: TextStyle(
          fontSize: fontSize ?? AppFontSize.s12,
          fontWeight: FontWeight.bold,
          color: palette.machaFg,
          fontFamilyFallback: convertSystemFontFamily(),
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// 视图切换单个图标胶囊（网格 / 列表）。
class const BangumiViewModeChip({
  super.key,
  required final IconData icon,
  required final String tooltip,
  required final bool active,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Semantics(
      button: true,
      selected: active,
      label: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: Padding6,
          decoration: BoxDecoration(
            color: active ? palette.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(
            icon,
            size: 18,
            color: active ? palette.accent : palette.textTertiary,
          ),
        ),
      ),
    );
  }
}

/// 网格 / 列表双态视图切换控件（供每日放送与筛选页共用）。
class const BangumiViewModeToggle({
  super.key,
  required final ValueNotifier<ViewType> viewTypeNotifier,
  final bool gridFirst = true,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return ValueListenableBuilder<ViewType>(
      valueListenable: viewTypeNotifier,
      builder: (_, currentView, _) {
        final Widget gridChip = BangumiViewModeChip(
          icon: Icons.grid_view_rounded,
          tooltip: '网格视图',
          active: currentView == ViewType.gridView,
          onTap: () => viewTypeNotifier.value = ViewType.gridView,
        );

        final Widget listChip = BangumiViewModeChip(
          icon: Icons.format_list_bulleted_rounded,
          tooltip: '列表视图',
          active: currentView == ViewType.listView,
          onTap: () => viewTypeNotifier.value = ViewType.listView,
        );

        return Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: palette.subtle,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 3,
            children: gridFirst ? [gridChip, listChip] : [listChip, gridChip],
          ),
        );
      },
    );
  }
}

/// 番剧封面网格卡片（未传 `onTap` 时自动包裹 `TransitionContainer` 跳转到条目详情页）。
class const BangumiSubjectGridCard({
  super.key,
  required final BangumiDetails item,
  final VoidCallback? onTap,
  final bool showAirDateFallback = true,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final double score = (item.ratingList['score'] as num?)?.toDouble() ?? 0.0;
    final int rank = (item.ratingList['rank'] as num?)?.toInt() ?? 0;
    final String airDate = item.informationList['air_date']?.toString() ?? '';
    final String metaLabel =
      rank > 0 ?
      '#$rank' :
      (showAirDateFallback ? airDate : '');

    Widget buildCardSurface(VoidCallback? tapAction) {
      return Material(
        color: palette.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: palette.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: tapAction,
          child: Padding(
            padding: Padding6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                Expanded(
                  child: SizedBox.expand(
                    child: CachedImageLoader(
                      imageUrl: item.coverUrl,
                      borderDecoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),

                ScalableText(
                  item.name ?? 'loading',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppFontSize.s14,
                    color: palette.textPrimary,
                  ),
                ),

                Row(
                  spacing: 6,
                  children: [
                    Expanded(
                      child: Text(
                        metaLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppFontSize.s12,
                          color: rank > 0 ? palette.accent : palette.textTertiary,
                          fontFamilyFallback: convertSystemFontFamily(),
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),

                    if (score > 0) BangumiScoreBadge(score: score),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        boxShadow: palette.cardShadow,
      ),
      child:
        onTap != null ?
        buildCardSurface(onTap) :
        TransitionContainer(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          next: BangumiDetailPage(
            subjectID: item.id ?? 0,
            injectBangumiInfoDetail: item,
          ),
          builder: (_, openAction) => buildCardSurface(() {
            if (item.name != null) openAction();
          }),
        ),
    );
  }
}

/// 番剧列表卡片公共壳（供筛选页与收藏页共用）。
class const BangumiSubjectListCard({
  super.key,
  required final BangumiDetails item,
  final Widget? trailing,
  final VoidCallback? onTap,
  final bool useTransitionContainer = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    Widget buildSurface(VoidCallback? tapAction) {
      return Material(
        color: palette.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: palette.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: MultiProvider(
          providers: [
            Provider<BangumiDetails?>.value(value: item),
            Provider<BangumiListTileConfig?>.value(
              value: BangumiListTileConfig(
                trailing: trailing,
                onTap: tapAction,
              ),
            ),
          ],
          child: const BangumiListTile(),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: palette.cardShadow,
      ),
      child:
        useTransitionContainer ?
        TransitionContainer(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          builder: (_, openAction) => buildSurface(openAction),
          next: BangumiDetailPage(
            subjectID: item.id ?? 0,
            injectBangumiInfoDetail: item,
          ),
        ) :
        buildSurface(onTap),
    );
  }
}
