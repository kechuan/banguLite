import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/models/informations/subjects/group_details.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/fragments/cached_image_loader.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';

/// 选中具体小组时显示的方圆角 Home 返回按钮（一键回到全部小组动态）。
class const GroupBackHomeButton({
  super.key,
  required final VoidCallback onTap,
  final bool compact = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final double size = compact ? 30 : 36;

    return Semantics(
      button: true,
      label: '返回全部小组动态',
      child: Tooltip(
        message: '返回全部小组动态',
        child: Material(
          color: palette.seaSoft,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(kSocialHubRadiusSm),
            side: BorderSide(color: palette.accent.withValues(alpha: 0.45)),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            hoverColor: palette.accentSoft,
            onTap: onTap,
            child: SizedBox(
              width: size,
              height: size,
              child: Icon(
                Icons.home_rounded,
                size: compact ? 16 : 18,
                color: palette.seaFg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 选中小组后的圆形头像（仅在有效头像链接存在时渲染，与方圆角 Home 按钮形态区分）。
class const GroupCircularAvatar({
  super.key,
  required final String avatarUrl,
  required final double size,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: palette.border.withValues(alpha: 0.7)),
      ),
      child: ClipOval(
        child: CachedImageLoader(
          imageUrl: avatarUrl,
          borderDecoration: const BoxDecoration(shape: BoxShape.circle),
        ),
      ),
    );
  }
}

/// 桌面端右侧话题流顶部横幅：未选小组时展示全部小组引导，选定小组时展示小组信息与「在此发帖」。
class const GroupFeedHeaderLandscape({
  super.key,
  required final GroupInfo? selectedGroup,
  required final bool isLoggedIn,
  required final VoidCallback onCompose,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    if (selectedGroup == null) {
      return const GroupAllTopicsBanner();
    }

    return GroupSelectedBanner(
      selectedGroup: selectedGroup!,
      isLoggedIn: isLoggedIn,
      onCompose: onCompose,
    );
  }
}

class const GroupAllTopicsBanner({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      spacing: 12,
      children: [
        Expanded(
          child: Row(
            spacing: 12,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: palette.seaSoft,
                  borderRadius: BorderRadius.circular(kSocialHubRadiusMd),
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.grid_view_rounded,
                  size: 18,
                  color: palette.seaFg,
                ),
              ),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    ScalableText(
                      '全部小组最新话题',
                      style: TextStyle(
                        fontSize: AppFontSize.s16,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),

                    ScalableText(
                      '在左侧选择具体小组后即可筛选该小组话题并发表新帖',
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
            ],
          ),
        ),

        Container(
          padding: PaddingH12V6,
          decoration: BoxDecoration(
            color: palette.subtle,
            borderRadius: BorderRadius.circular(kSocialHubRadiusPill),
          ),
          child: ScalableText(
            '未选定小组',
            style: TextStyle(
              fontSize: AppFontSize.s12,
              fontWeight: FontWeight.w500,
              color: palette.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

class const GroupSelectedBanner({
  super.key,
  required final GroupInfo selectedGroup,
  required final bool isLoggedIn,
  required final VoidCallback onCompose,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final bool hasAvatar = selectedGroup.groupAvatar?.trim().isNotEmpty == true;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      spacing: 12,
      children: [
        Expanded(
          child: Row(
            spacing: 12,
            children: [
              if (hasAvatar)
                GroupCircularAvatar(
                  avatarUrl: selectedGroup.groupAvatar!,
                  size: 42,
                ),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 6,
                  children: [
                    Row(
                      spacing: 6,
                      children: [
                        Flexible(
                          child: ScalableText(
                            selectedGroup.groupTitle ?? 'Bangumi 小组',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppFontSize.s17,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                          ),
                        ),

                        const SocialHubTypeBadge(
                          timelineType: BangumiSurfTimelineType.group,
                        ),
                      ],
                    ),

                    if (selectedGroup.membersCount != null)
                      Row(
                        spacing: 6,
                        children: [
                          Icon(
                            Icons.people_outline_rounded,
                            size: 14,
                            color: palette.textSecondary,
                          ),

                          ScalableText(
                            '${selectedGroup.membersCount} 位成员',
                            style: TextStyle(
                              fontSize: AppFontSize.s12,
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),

        if (isLoggedIn)
          SocialHubPrimaryButton(
            label: '在此发帖',
            icon: Icons.edit_outlined,
            compact: true,
            onTap: onCompose,
          ),
      ],
    );
  }
}

/// 移动端顶部紧凑小组切换栏：选组时左侧展示 Home 键与圆形头像，右侧提供「在此发帖」与「切换/收起」。
class const GroupFeedHeaderPortrait({
  super.key,
  required final GroupInfo? selectedGroup,
  required final bool isLoggedIn,
  required final bool isPickerExpanded,
  required final VoidCallback onBackHome,
  required final VoidCallback onCompose,
  required final VoidCallback onTogglePicker,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final bool isAll = selectedGroup == null;
    final bool hasAvatar = selectedGroup?.groupAvatar?.trim().isNotEmpty == true;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      spacing: 6,
      children: [
        Expanded(
          child: Row(
            spacing: 6,
            children: [
              if (!isAll)
                GroupBackHomeButton(compact: true, onTap: onBackHome),

              if (isAll)
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: palette.seaSoft,
                    borderRadius: BorderRadius.circular(kSocialHubRadiusSm),
                  ),
                  alignment: Alignment.center,
                  child: Icon(Icons.grid_view_rounded, size: 16, color: palette.seaFg),
                )
              else if (hasAvatar)
                GroupCircularAvatar(
                  avatarUrl: selectedGroup!.groupAvatar!,
                  size: 30,
                ),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    ScalableText(
                      isAll ? '全部小组动态' : (selectedGroup!.groupTitle ?? 'Bangumi 小组'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppFontSize.s14,
                        fontWeight: FontWeight.w700,
                        color: isAll ? palette.seaFg : palette.textPrimary,
                      ),
                    ),

                    if (isAll || selectedGroup!.membersCount != null)
                      ScalableText(
                        isAll ?
                        '未选定小组 点击右侧切换' :
                        '${selectedGroup!.membersCount} 位成员',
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
            ],
          ),
        ),

        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            if (!isAll && isLoggedIn)
              SocialHubPrimaryButton(
                label: '在此发帖',
                icon: Icons.edit_outlined,
                compact: true,
                onTap: onCompose,
              ),

            Material(
              color: palette.subtle,
              borderRadius: BorderRadius.circular(kSocialHubRadiusPill),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTogglePicker,
                child: Padding(
                  padding: PaddingH12V6,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 2,
                    children: [
                      ScalableText(
                        isPickerExpanded ? '收起' : '切换',
                        style: TextStyle(
                          fontSize: AppFontSize.s12,
                          fontWeight: FontWeight.w500,
                          color: palette.textSecondary,
                        ),
                      ),

                      Icon(
                        isPickerExpanded ?
                        Icons.keyboard_arrow_up_rounded :
                        Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color: palette.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
