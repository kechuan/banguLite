import 'dart:math';

import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/callback.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/informations/subjects/group_details.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/groups_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/fragments/cached_image_loader.dart';
import 'package:bangu_lite/widgets/fragments/refresh_indicator.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// 小组目录选择器：支持桌面端纵向列表模式与移动端紧凑双列网格模式。
class const GroupsSelectView({
  super.key,
  required final String? selectedGroupName,
  required final ValueChanged<GroupInfo> onGroupSelected,
  final bool isSidebarLayout = true,
}) extends StatefulWidget {
  @override
  State<GroupsSelectView> createState() => GroupsSelectViewState();
}

class GroupsSelectViewState extends State<GroupsSelectView> {
  static const List<BangumiSurfGroupType> groupTabs = [
    BangumiSurfGroupType.all,
    BangumiSurfGroupType.joined,
    BangumiSurfGroupType.created,
  ];

  final ScrollController listController = ScrollController();
  int selectedTabIndex = 0;

  @override
  void dispose() {
    listController.dispose();
    super.dispose();
  }

  bool isTabDisabled(int index, bool isLoggedIn) {
    return !isLoggedIn && groupTabs[index] != BangumiSurfGroupType.all;
  }

  void switchTab(int index) {
    final bool isLoggedIn = context.read<AccountModel>().isLogined();
    if (isTabDisabled(index, isLoggedIn)) return;
    if (selectedTabIndex == index) return;

    setState(() {
      selectedTabIndex = index;
    });

    final groupsModel = context.read<GroupsModel>();
    final BangumiSurfGroupType mode = groupTabs[index];
    if (groupsModel.groupsData[mode]?.isEmpty ?? true) {
      loadGroupsContent(context, index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final bool isLoggedIn = context.watch<AccountModel>().isLogined();
    final int activeTabIndex =
      isTabDisabled(selectedTabIndex, isLoggedIn) ?
      0 :
      selectedTabIndex;
    final BangumiSurfGroupType activeMode = groupTabs[activeTabIndex];

    final Widget groupListBody = Consumer<GroupsModel>(
      builder: (_, groupsModel, _) {
        final List<GroupInfo> groups = groupsModel.groupsData[activeMode] ?? const [];

        return EasyRefresh(
          footer: const TextFooter(),
          onLoad: () => loadGroupsContent(context, activeTabIndex, isAppend: true),
          triggerAxis: Axis.vertical,
          child:
            groups.isEmpty ?
            Center(
              child: Padding(
                padding: PaddingV24,
                child: ScalableText(
                  '¯\\_(ツ)_/¯',
                  style: TextStyle(
                    fontSize: AppFontSize.s14,
                    color: palette.textTertiary,
                  ),
                ),
              ),
            ) :
            (
              widget.isSidebarLayout ?
              GroupsDirectoryList(
                controller: listController,
                groups: groups,
                selectedGroupName: widget.selectedGroupName,
                onGroupSelected: widget.onGroupSelected,
              ) :
              GroupsDirectoryGrid(
                controller: listController,
                groups: groups,
                selectedGroupName: widget.selectedGroupName,
                onGroupSelected: widget.onGroupSelected,
              )
            ),
        );
      },
    );

    return Column(
      mainAxisSize: widget.isSidebarLayout ? MainAxisSize.max : MainAxisSize.min,
      spacing: 12,
      children: [
        GroupsSelectTabBar(
          tabs: groupTabs,
          activeTabIndex: activeTabIndex,
          isLoggedIn: isLoggedIn,
          onSelectTab: switchTab,
        ),

        if (widget.isSidebarLayout)
          Expanded(child: groupListBody)
        else
          SizedBox(height: 220, child: groupListBody),
      ],
    );
  }

  void loadGroupsContent(
    BuildContext context,
    int index, {
    bool? isAppend,
  }) {
    void invokeToaster({String? message}) => fadeToaster(
      color: getCurrentThemeColor(context),
      context: context,
      message: message ?? '没有更多内容了',
    );

    final groupsModel = context.read<GroupsModel>();
    final accountModel = context.read<AccountModel>();
    final BangumiSurfGroupType mode = groupTabs[index];
    final List<GroupInfo> selectedGroupData = groupsModel.groupsData[mode] ?? [];

    if (accountModel.isLogined() == false && mode != BangumiSurfGroupType.all) {
      invokeToaster(message: '登录以获取更多内容');
      return;
    }

    groupsModel.loadGroups(
      mode: mode,
      offset: isAppend == true ? selectedGroupData.length : 0,
      accessQuery:
        accountModel.isLogined() ?
        BangumiQuerys.bearerTokenAccessQuery(AccountModel.loginedUserInformations.accessToken) :
        null,
      fallbackAction: (message) {
        invokeToaster(message: message);
      },
    ).then((result) {
      if (!mounted) return;
      final List<GroupInfo> newSelectedGroupData = groupsModel.groupsData[mode] ?? [];
      final int receiveLength = max(0, newSelectedGroupData.length);

      animatedListAppendContentCallback(
        result,
        isAppend == true ? selectedGroupData.length : 0,
        receiveLength,
        fallbackAction: invokeToaster,
        animatedListController: listController,
      );

      groupsModel.notifyGroupDataChanged();
    });
  }
}

class const GroupsSelectTabBar({
  super.key,
  required final List<BangumiSurfGroupType> tabs,
  required final int activeTabIndex,
  required final bool isLoggedIn,
  required final ValueChanged<int> onSelectTab,
}) extends StatelessWidget {

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final Color disabledTextColor = palette.textTertiary.withValues(
      alpha: palette.isDark ? 0.42 : 0.52,
    );

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: palette.subtle,
        borderRadius: BorderRadius.circular(kSocialHubRadiusMd),
      ),
      child: Row(
        spacing: 6,
        children: List.generate(tabs.length, (index) {
          final bool disabled = !isLoggedIn && tabs[index] != BangumiSurfGroupType.all;
          final bool active = !disabled && index == activeTabIndex;
          final String label = tabs[index].groupsType;

          final Widget tabContent = AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            padding: PaddingV6,
            decoration: BoxDecoration(
              color: active ? palette.surface : Colors.transparent,
              borderRadius: BorderRadius.circular(kSocialHubRadiusSm),
              boxShadow: active ? palette.buttonShadow : null,
            ),
            alignment: Alignment.center,
            child: ScalableText(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppFontSize.s12,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color:
                  disabled ?
                  disabledTextColor :
                  (active ? palette.seaFg : palette.textSecondary),
              ),
            ),
          );

          final Widget interactiveTab = Semantics(
            button: true,
            enabled: !disabled,
            selected: active,
            label: label,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(kSocialHubRadiusSm),
                onTap: disabled ? null : () => onSelectTab(index),
                child: tabContent,
              ),
            ),
          );

          return Expanded(
            child:
              disabled ?
              Tooltip(
                message: '登录后可查看',
                child: interactiveTab,
              ) :
              interactiveTab,
          );
        }),
      ),
    );
  }
}

class const GroupsDirectoryList({
  super.key,
  required final ScrollController controller,
  required final List<GroupInfo> groups,
  required final String? selectedGroupName,
  required final ValueChanged<GroupInfo> onGroupSelected,
}) extends StatelessWidget {

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      controller: controller,
      itemCount: groups.length,
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (_, index) {
        final GroupInfo group = groups[index];
        final bool selected =
          selectedGroupName != null &&
          selectedGroupName == group.groupName;

        return GroupSelectItemCard(
          group: group,
          selected: selected,
          compact: false,
          onTap: () => onGroupSelected(group),
        );
      },
    );
  }
}

class const GroupsDirectoryGrid({
  super.key,
  required final ScrollController controller,
  required final List<GroupInfo> groups,
  required final String? selectedGroupName,
  required final ValueChanged<GroupInfo> onGroupSelected,
}) extends StatelessWidget {

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      controller: controller,
      primary: false,
      itemCount: groups.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 6,
        mainAxisSpacing: 6,
        mainAxisExtent: 54,
      ),
      itemBuilder: (_, index) {
        final GroupInfo group = groups[index];
        final bool selected =
          selectedGroupName != null &&
          selectedGroupName == group.groupName;

        return GroupSelectItemCard(
          group: group,
          selected: selected,
          compact: true,
          onTap: () => onGroupSelected(group),
        );
      },
    );
  }
}

class const GroupSelectItemCard({
  super.key,
  required final GroupInfo group,
  required final bool selected,
  required final bool compact,
  required final VoidCallback onTap,
}) extends StatelessWidget {

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final double avatarSize = compact ? 30 : 36;
    final bool hasAvatar = group.groupAvatar?.trim().isNotEmpty == true;

    return Material(
      color: selected ? palette.seaSoft : palette.canvas,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(kSocialHubRadiusMd),
        side: BorderSide(
          color:
            selected ?
            palette.accent.withValues(alpha: 0.6) :
            palette.border.withValues(alpha: 0.5),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        hoverColor: palette.seaSoft.withValues(alpha: 0.55),
        onTap: onTap,
        child: Padding(
          padding: compact ? Padding6 : PaddingH12V6,
          child: Row(
            spacing: compact ? 6 : 12,
            children: [
              if (hasAvatar)
                SizedBox(
                  width: avatarSize,
                  height: avatarSize,
                  child: CachedImageLoader(
                    imageUrl: group.groupAvatar,
                    borderDecoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(kSocialHubRadiusSm),
                    ),
                  ),
                ),

              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    ScalableText(
                      group.groupTitle ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? AppFontSize.s12 : AppFontSize.s14,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                        color: selected ? palette.seaFg : palette.textPrimary,
                      ),
                    ),

                    Row(
                      spacing: 6,
                      children: [
                        Icon(
                          Icons.people_outline_rounded,
                          size: 12,
                          color: selected ? palette.seaFg : palette.textTertiary,
                        ),

                        Flexible(
                          child: ScalableText(
                            compact ?
                            '${group.membersCount ?? 0} 人' :
                            '${group.membersCount ?? 0} 成员',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppFontSize.s12,
                              color: selected ? palette.seaFg : palette.textTertiary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              if (!compact && selected)
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: palette.accent,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
