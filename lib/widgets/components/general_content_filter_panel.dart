import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// 帖子详情页可选的评论筛选选项（宽屏侧栏与窄屏下拉共用）。
const List<BangumiCommentRelatedType> kSelectableCommentFilters = [
  BangumiCommentRelatedType.normal,
  BangumiCommentRelatedType.reversed,
  BangumiCommentRelatedType.author,
  BangumiCommentRelatedType.involved,
];

/// 评论筛选选项的短描述（桌面右侧栏展示）。
String resolveCommentFilterSubtitle(
  BangumiCommentRelatedType type, {
  String? authorDisplayName,
}) {
  switch (type) {
    case BangumiCommentRelatedType.normal:
      return '按楼层从早到晚';
    case BangumiCommentRelatedType.reversed:
      return '最新回复优先';
    case BangumiCommentRelatedType.author:
      return (authorDisplayName != null && authorDisplayName.isNotEmpty) ?
        '仅显示 $authorDisplayName 的楼层' :
        '仅显示楼主的楼层';
    case BangumiCommentRelatedType.involved:
      return '包含我回复或被提及的楼层';
    case BangumiCommentRelatedType.id:
      return '精准定位楼层';
  }
}

/// 回复区顶栏：左侧「回复 + 数量胶囊」，右侧桌面显示当前筛选徽章，移动端提供下拉筛选胶囊。
class const GeneralContentRepliesHeader({
  super.key,
  required final int repliedCount,
  required final ValueNotifier<BangumiCommentRelatedType> commentFilterTypeNotifier,
  required final bool isLandscape,
  required final ValueChanged<BangumiCommentRelatedType> onFilterSelected,
  final Color? readableThemeColor,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final Color readableColor = palette.resolveReadableColor(readableThemeColor);

    return ValueListenableBuilder<BangumiCommentRelatedType>(
      valueListenable: commentFilterTypeNotifier,
      builder: (_, activeFilter, _) {
        return Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isLandscape ? 18 : 12,
            vertical: 12,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                spacing: 6,
                children: [
                  ScalableText(
                    '回复',
                    style: TextStyle(
                      fontSize: AppFontSize.s16,
                      color: palette.textPrimary,
                    ),
                  ),

                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: palette.subtle,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: ScalableText(
                      '$repliedCount',
                      style: TextStyle(
                        fontSize: AppFontSize.s12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),

              if (isLandscape)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: readableColor.withValues(alpha: palette.isDark ? 0.22 : 0.14),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: ScalableText(
                    '当前：${activeFilter.typeName}',
                    style: TextStyle(
                      fontSize: AppFontSize.s12,
                      color: readableColor,
                    ),
                  ),
                )
              else
                GeneralContentFilterPopupPill(
                  activeFilter: activeFilter,
                  readableColor: readableColor,
                  onSelected: onFilterSelected,
                ),
            ],
          ),
        );
      },
    );
  }
}

/// 移动端回复区下拉筛选胶囊。
class const GeneralContentFilterPopupPill({
  super.key,
  required final BangumiCommentRelatedType activeFilter,
  required final Color readableColor,
  required final ValueChanged<BangumiCommentRelatedType> onSelected,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return PopupMenuButton<BangumiCommentRelatedType>(
      tooltip: '评论筛选',
      initialValue: activeFilter,
      position: PopupMenuPosition.under,
      color: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: palette.border),
      ),
      itemBuilder: (_) {
        return kSelectableCommentFilters.map((filter) {
          final bool isSelected = filter == activeFilter;
          return PopupMenuItem<BangumiCommentRelatedType>(
            value: filter,
            child: Row(
              spacing: 12,
              children: [
                Icon(
                  filter.icon,
                  size: 18,
                  color: isSelected ? readableColor : palette.textSecondary,
                ),
                ScalableText(
                  filter.typeName,
                  style: TextStyle(
                    fontSize: AppFontSize.s14,
                    fontWeight: isSelected ? FontWeight.bold : null,
                    color: isSelected ? readableColor : palette.textPrimary,
                  ),
                ),
              ],
            ),
          );
        }).toList();
      },
      onSelected: onSelected,
      child: Container(
        padding: PaddingH12V6,
        decoration: BoxDecoration(
          color: palette.postInset,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            Icon(activeFilter.icon, size: 18, color: readableColor),
            ScalableText(
              activeFilter.typeName,
              style: TextStyle(
                fontSize: AppFontSize.s12,
                color: readableColor,
              ),
            ),
            Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: readableColor),
          ],
        ),
      ),
    );
  }
}

/// 桌面右侧栏下方卡片：评论筛选平铺列表 + 宽度对齐的扁平「回复本帖」按钮。
class const GeneralContentFilterPanel({
  super.key,
  required final int repliedCount,
  required final ValueNotifier<BangumiCommentRelatedType> commentFilterTypeNotifier,
  required final ValueChanged<BangumiCommentRelatedType> onFilterSelected,
  required final VoidCallback onReplyTap,
  final String? authorDisplayName,
  final Color? readableThemeColor,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final Color readableColor = palette.resolveReadableColor(readableThemeColor);
    final bool isLogined = context.watch<AccountModel>().isLogined();

    return AppSurfaceCard(
      radius: 16,
      padding: Padding16,
      elevated: true,
      child: ValueListenableBuilder<BangumiCommentRelatedType>(
        valueListenable: commentFilterTypeNotifier,
        builder: (_, activeFilter, _) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ScalableText(
                    '评论筛选',
                    style: TextStyle(
                      fontSize: AppFontSize.s16,
                      color: palette.textPrimary,
                    ),
                  ),

                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: palette.subtle,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: ScalableText(
                      '$repliedCount 条回复',
                      style: TextStyle(
                        fontSize: AppFontSize.s12,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),

              const SocialHubDivider(),

              Column(
                spacing: 6,
                children: [
                  for (final option in kSelectableCommentFilters)
                    GeneralContentFilterOptionTile(
                      option: option,
                      subtitle: resolveCommentFilterSubtitle(
                        option,
                        authorDisplayName: authorDisplayName,
                      ),
                      selected: activeFilter == option,
                      readableColor: readableColor,
                      onTap: () => onFilterSelected(option),
                    ),
                ],
              ),

              const SocialHubDivider(),

              SocialHubPrimaryButton(
                label: '回复本帖',
                icon: Icons.edit_outlined,
                expand: true,
                useDisabledStyle: !isLogined,
                onTap: onReplyTap,
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 桌面右侧栏单条筛选行（正序 / 倒序 / 只看楼主 / 与我相关）。
class const GeneralContentFilterOptionTile({
  super.key,
  required final BangumiCommentRelatedType option,
  required final String subtitle,
  required final bool selected,
  required final Color readableColor,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final Color activeBackgroundColor = readableColor.withValues(alpha: palette.isDark ? 0.20 : 0.12);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: PaddingH12V6,
          decoration: BoxDecoration(
            color: selected ? activeBackgroundColor : palette.postInset,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? readableColor : palette.border.withValues(alpha: 0.7),
            ),
          ),
          child: Row(
            spacing: 12,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: selected ? palette.cardSurface : palette.surface,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: selected ? readableColor : palette.border,
                  ),
                ),
                alignment: Alignment.center,
                child: Icon(
                  option.icon,
                  size: 18,
                  color: selected ? readableColor : palette.textSecondary,
                ),
              ),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    ScalableText(
                      option.typeName,
                      style: TextStyle(
                        fontSize: AppFontSize.s14,
                        fontWeight: selected ? FontWeight.bold : null,
                        color: selected ? readableColor : palette.textPrimary,
                      ),
                    ),
                    ScalableText(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppFontSize.s12,
                        color: palette.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),

              if (selected)
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: readableColor,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
