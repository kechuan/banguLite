import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/bangumi_define/content_status_const.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';

enum TrendSortMode(final String label) {
  hot('默认热度'),
  replies('按回复数'),
  recent('最新发布');
}

class AggregatedSubject({
  required final int subjectID,
  required final String title,
  final SubjectType? subjectType,
}) {
  int topicCount = 0;
  int totalReplies = 0;
}

/// 热点话题主栏顶部的标题与排序切换条（自动区分桌面/移动端样式）。
class const TrendTopicHeaderBar({
  super.key,
  required final TrendSortMode sortMode,
  required final ValueChanged<TrendSortMode> onSelectSortMode,
  required final bool compact,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return
      compact ?
      TrendTopicHeaderPortrait(
        sortMode: sortMode,
        onSelectSortMode: onSelectSortMode,
      ) :
      TrendTopicHeaderLandscape(
        sortMode: sortMode,
        onSelectSortMode: onSelectSortMode,
      );
  }
}

class const TrendTopicHeaderLandscape({
  super.key,
  required final TrendSortMode sortMode,
  required final ValueChanged<TrendSortMode> onSelectSortMode,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      spacing: 12,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: palette.rubySoft,
                borderRadius: BorderRadius.circular(kSocialHubRadiusSm),
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.local_fire_department_rounded,
                size: 16,
                color: palette.rubyFg,
              ),
            ),

            ScalableText(
              '全站实时热议',
              style: TextStyle(
                fontSize: AppFontSize.s16,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),

            ScalableText(
              '按近期讨论活跃度排序',
              style: TextStyle(
                fontSize: AppFontSize.s12,
                color: palette.textTertiary,
              ),
            ),
          ],
        ),

        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: TrendSortMode.values.map((mode) {
            return TrendSortPill(
              mode: mode,
              active: mode == sortMode,
              compact: false,
              onTap: () => onSelectSortMode(mode),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class const TrendTopicHeaderPortrait({
  super.key,
  required final TrendSortMode sortMode,
  required final ValueChanged<TrendSortMode> onSelectSortMode,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      spacing: 6,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: TrendSortMode.values.map((mode) {
            return TrendSortPill(
              mode: mode,
              active: mode == sortMode,
              compact: true,
              onTap: () => onSelectSortMode(mode),
            );
          }).toList(),
        ),

        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 2,
          children: [
            Icon(Icons.local_fire_department_rounded, size: 16, color: palette.rubyFg),

            ScalableText(
              '热议',
              style: TextStyle(
                fontSize: AppFontSize.s12,
                fontWeight: FontWeight.w600,
                color: palette.rubyFg,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class const TrendSortPill({
  super.key,
  required final TrendSortMode mode,
  required final bool active,
  required final bool compact,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Material(
      color: active ? palette.rubySoft : Colors.transparent,
      borderRadius: BorderRadius.circular(kSocialHubRadiusPill),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: compact ? PaddingH6 : PaddingH12V6,
          child: Padding(
            padding: compact ? PaddingV6 : EdgeInsets.zero,
            child: ScalableText(
              mode.label,
              style: TextStyle(
                fontSize: compact ? AppFontSize.s12 : AppFontSize.s13,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color: active ? palette.rubyFg : palette.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 热点话题右侧独有组件：热议番剧聚合（仅保留达到阈值帖数的条目，轻触直达条目详情页）。
class const TrendHotSubjectsPanel({
  super.key,
  required final List<AggregatedSubject> hotSubjects,
  required final bool hasTrendData,
  required final int minTopicCount,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final Map<(String, SubjectType?), int> labelCollisions = {};
    for (final entry in hotSubjects) {
      final key = (entry.title, entry.subjectType);
      labelCollisions[key] = (labelCollisions[key] ?? 0) + 1;
    }

    return AppSurfaceCard(
      padding: Padding16,
      elevated: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Row(
                spacing: 6,
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: palette.amberSoft,
                      borderRadius: BorderRadius.circular(kSocialHubRadiusSm),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.live_tv_rounded,
                      size: 14,
                      color: palette.amberFg,
                    ),
                  ),

                  ScalableText(
                    '热议番剧聚合',
                    style: TextStyle(
                      fontSize: AppFontSize.s16,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                ],
              ),

              ScalableText(
                '聚合 $minTopicCount 帖以上的热议条目，轻触直达详情',
                style: TextStyle(
                  fontSize: AppFontSize.s12,
                  color: palette.textTertiary,
                ),
              ),
            ],
          ),

          const SocialHubDivider(),

          if (hotSubjects.isEmpty)
            Padding(
              padding: PaddingV12,
              child: Center(
                child: ScalableText(
                  hasTrendData ?
                  '当前暂无 $minTopicCount 帖以上的热议条目' :
                  '加载热点话题后自动聚合条目',
                  style: TextStyle(
                    fontSize: AppFontSize.s12,
                    color: palette.textTertiary,
                  ),
                ),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 520),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: hotSubjects.length,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
                itemBuilder: (_, index) {
                  final entry = hotSubjects[index];
                  final bool disambiguate =
                    (labelCollisions[(entry.title, entry.subjectType)] ?? 0) > 1;
                  return TrendHotSubjectRow(
                    entry: entry,
                    disambiguate: disambiguate,
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class const TrendHotSubjectRow({
  super.key,
  required final AggregatedSubject entry,
  required final bool disambiguate,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final String displayTitle =
      disambiguate ?
      '${entry.title} #${entry.subjectID}' :
      entry.title;

    return Material(
      color: palette.canvas,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kSocialHubRadiusMd),
        side: BorderSide(color: palette.border.withValues(alpha: 0.55)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        hoverColor: palette.amberSoft.withValues(alpha: 0.45),
        onTap: () {
          Navigator.pushNamed(
            context,
            Routes.subjectDetail,
            arguments: {'subjectID': entry.subjectID},
          );
        },
        child: Padding(
          padding: PaddingH12V6,
          child: Row(
            spacing: 6,
            children: [
              SocialHubTypeBadge(
                timelineType: BangumiSurfTimelineType.subject,
                labelOverride: entry.subjectType?.subjectName,
              ),

              Expanded(
                child: ScalableText(
                  displayTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppFontSize.s13,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
              ),

              Container(
                padding: PaddingH6,
                decoration: BoxDecoration(
                  color: palette.rubySoft,
                  borderRadius: BorderRadius.circular(kSocialHubRadiusPill),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: ScalableText(
                    '${entry.topicCount} 帖',
                    style: TextStyle(
                      fontSize: AppFontSize.s12,
                      fontWeight: FontWeight.w600,
                      color: palette.rubyFg,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
