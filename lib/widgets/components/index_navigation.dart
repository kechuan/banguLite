import 'dart:ui';

import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/delegates/search_delegates.dart';
import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/judge.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/dialogs/user_information_dialog.dart';
import 'package:bangu_lite/widgets/fragments/cached_image_loader.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// 主页通用顶栏：
/// - 左侧：柔色 TV 徽标 + `BanguLite` 胶囊按钮（直接进入设置页）
/// - 右侧：宽屏内联搜索胶囊 / 窄屏纯搜索图标 · 深浅色切换 · 头像（右上角未读小点 + 下拉菜单）
class IndexAppBar extends StatefulWidget implements PreferredSizeWidget {
  const IndexAppBar({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  State<IndexAppBar> createState() => _IndexAppBarState();
}

class _IndexAppBarState extends State<IndexAppBar> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openSearch([String initialQuery = '']) {
    FocusScope.of(context).unfocus();
    showSearch(
      context: context,
      delegate: CustomSearchDelegate(),
      query: initialQuery,
    );
  }

  void _toggleThemeMode() {
    final indexModel = context.read<IndexModel>();
    if (indexModel.userConfig.themeMode == ThemeMode.dark || judgeDarknessMode(context)) {
      indexModel.updateThemeMode(ThemeMode.light);
    } else {
      indexModel.updateThemeMode(ThemeMode.dark);
    }
  }

  void _openSettings() {
    context.read<IndexModel>().updateCachedSize();
    Navigator.pushNamed(context, Routes.settings);
  }

  Future<void> _openLoginPage() async {
    await Future.wait([
      precacheImage(const AssetImage('assets/icons/icon.png'), context),
      precacheImage(const AssetImage('assets/icons/bangumi_logo.png'), context),
    ]);

    if (!mounted) return;
    Navigator.pushNamed(
      context,
      Routes.loginAuth,
      arguments: {'key': const Key('loginAuth')},
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final double width = MediaQuery.sizeOf(context).width;
    final bool useInlineSearch = width >= 600;

    return Material(
      color: palette.surface,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: palette.border)),
        ),
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: 56,
            child: Padding(
              padding: width >= 600 ? PaddingH16 : PaddingH12,
              child: Row(
                children: [
                  // 左侧品牌 & 设置入口
                  Semantics(
                    button: true,
                    label: '设置',
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: palette.buttonShadow,
                      ),
                      child: Material(
                        color: palette.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: palette.border),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          hoverColor: palette.accentSoft.withValues(alpha: 0.55),
                          splashColor: palette.accentSoft,
                          onTap: _openSettings,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: 6,
                              children: [
                                Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: palette.accentSoft,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  alignment: Alignment.center,
                                  child: Icon(
                                    Icons.live_tv_rounded,
                                    size: 18,
                                    color: palette.accent,
                                  ),
                                ),

                                Transform.translate(
                                  offset: const Offset(0, -1.5),
                                  child: ScalableText(
                                    'BanguLite',
                                    style: TextStyle(
                                      fontSize: AppFontSize.s15,
                                      fontWeight: FontWeight.w700,
                                      color: palette.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  const Spacer(),

                  // 右侧轻量化操作组：搜索 · 深浅色 · 头像菜单
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      if (useInlineSearch)
                        _buildInlineSearchPill(palette)
                      else
                        _IndexCircleIconButton(
                          tooltip: '搜索条目',
                          icon: Icons.search_rounded,
                          palette: palette,
                          onTap: _openSearch,
                        ),

                      _IndexCircleIconButton(
                        tooltip: palette.isDark ? '切换浅色模式' : '切换深色模式',
                        icon: palette.isDark
                          ? Icons.wb_sunny_outlined
                          : Icons.dark_mode_outlined,
                        palette: palette,
                        onTap: _toggleThemeMode,
                      ),

                      _IndexAvatarMenuButton(
                        palette: palette,
                        onOpenLogin: _openLoginPage,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInlineSearchPill(AppSurfacePalette palette) {
    return Container(
      width: 240,
      height: 36,
      padding: const EdgeInsets.only(left: 12, right: 6),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.border),
        boxShadow: palette.buttonShadow,
      ),
      child: Row(
        spacing: 6,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () => _openSearch(_searchController.text.trim()),
            child: Icon(
              Icons.search_rounded,
              size: 16,
              color: palette.textTertiary,
            ),
          ),

          Expanded(
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onSubmitted: (value) => _openSearch(value.trim()),
              style: TextStyle(
                fontSize: AppFontSize.s12,
                color: palette.textPrimary,
                fontFamilyFallback: convertSystemFontFamily(),
              ),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: PaddingV6,
                hintText: '搜索番剧，回车或点 →',
                hintStyle: TextStyle(
                  fontSize: AppFontSize.s12,
                  color: palette.textTertiary,
                  fontFamilyFallback: convertSystemFontFamily(),
                ),
              ),
            ),
          ),

          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _searchController,
            builder: (_, value, _) {
              if (value.text.isEmpty) {
                return const SizedBox.shrink();
              }

              return Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => _searchController.clear(),
                    child: Icon(
                      Icons.close_rounded,
                      size: 16,
                      color: palette.textTertiary,
                    ),
                  ),

                  Material(
                    color: palette.accent,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => _openSearch(value.text.trim()),
                      child: const SizedBox(
                        width: 24,
                        height: 24,
                        child: Icon(
                          Icons.arrow_forward_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _IndexCircleIconButton extends StatelessWidget {
  const _IndexCircleIconButton({
    required this.tooltip,
    required this.icon,
    required this.palette,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final AppSurfacePalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: palette.buttonShadow,
        ),
        child: Material(
          color: palette.surface,
          shape: CircleBorder(side: BorderSide(color: palette.border)),
          child: InkWell(
            customBorder: const CircleBorder(),
            hoverColor: palette.accentSoft.withValues(alpha: 0.55),
            onTap: onTap,
            child: SizedBox(
              width: 36,
              height: 36,
              child: Icon(icon, size: 18, color: palette.textSecondary),
            ),
          ),
        ),
      ),
    );
  }
}

enum _AvatarMenuAction {
  profile,
  notifications,
  logout,
}

class _IndexAvatarMenuButton extends StatelessWidget {
  const _IndexAvatarMenuButton({
    required this.palette,
    required this.onOpenLogin,
  });

  final AppSurfacePalette palette;
  final VoidCallback onOpenLogin;

  @override
  Widget build(BuildContext context) {
    return Selector<AccountModel, (LoginStatus, int)>(
      selector: (_, model) => (model.accountLoginStatus, model.unreadNotifications),
      builder: (context, accountRecord, _) {
        final LoginStatus loginStatus = accountRecord.$1;
        final int unreadCount = accountRecord.$2;
        final bool isLoggedIn = loginStatus == LoginStatus.logined;
        final userInfo = AccountModel.loginedUserInformations.userInformation;
        final String? avatarUrl = userInfo?.avatarUrl;
        final String nickname = userInfo?.nickName?.trim() ?? '';

        final Widget avatarCircle = Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isLoggedIn ? palette.accentSoft : palette.surface,
                border: Border.all(color: palette.border),
                boxShadow: palette.buttonShadow,
              ),
              alignment: Alignment.center,
              child: isLoggedIn && avatarUrl != null && avatarUrl.isNotEmpty
                ? ClipOval(
                    child: SizedBox(
                      width: 34,
                      height: 34,
                      child: CachedImageLoader(
                        imageUrl: avatarUrl,
                        borderDecoration: const BoxDecoration(shape: BoxShape.circle),
                      ),
                    ),
                  )
                : isLoggedIn && nickname.isNotEmpty
                  ? Text(
                      nickname.characters.first.toUpperCase(),
                      style: TextStyle(
                        fontSize: AppFontSize.s14,
                        fontWeight: FontWeight.w700,
                        color: palette.accent,
                      ),
                    )
                  : Icon(
                      Icons.account_circle_outlined,
                      size: 20,
                      color: isLoggedIn ? palette.accent : palette.textSecondary,
                    ),
            ),

            if (isLoggedIn && unreadCount > 0)
              Positioned(
                top: -1,
                right: -1,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: palette.accent,
                    border: Border.all(color: palette.surface, width: 2),
                  ),
                ),
              ),
          ],
        );

        if (!isLoggedIn) {
          return Semantics(
            button: true,
            label: '登录 Bangumi 账号',
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onOpenLogin,
              child: avatarCircle,
            ),
          );
        }

        return Semantics(
          button: true,
          label: '账户菜单',
          child: PopupMenuButton<_AvatarMenuAction>(
            tooltip: '',
            offset: const Offset(0, 42),
            color: palette.surface,
            elevation: 8,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: palette.border),
            ),
            onSelected: (action) {
              switch (action) {
                case _AvatarMenuAction.profile:
                  showUserInfomationDialog(
                    context,
                    AccountModel.loginedUserInformations.userInformation,
                  );
                case _AvatarMenuAction.notifications:
                  Navigator.pushNamed(context, Routes.notificationsPage);
                case _AvatarMenuAction.logout:
                  context.read<AccountModel>().logout();
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem<_AvatarMenuAction>(
                value: _AvatarMenuAction.profile,
                height: 42,
                child: Row(
                  spacing: 12,
                  children: [
                    Icon(
                      BangumiPrivateHubType.trend.iconData,
                      size: 18,
                      color: palette.textSecondary,
                    ),

                    ScalableText(
                      '个人动态',
                      style: TextStyle(fontSize: AppFontSize.s14, color: palette.textPrimary),
                    ),
                  ],
                ),
              ),

              PopupMenuItem<_AvatarMenuAction>(
                value: _AvatarMenuAction.notifications,
                height: 42,
                child: Row(
                  spacing: 12,
                  children: [
                    Icon(
                      Icons.notifications_none_rounded,
                      size: 18,
                      color: palette.textSecondary,
                    ),

                    Expanded(
                      child: ScalableText(
                        '消息通知',
                        style: TextStyle(fontSize: AppFontSize.s14, color: palette.textPrimary),
                      ),
                    ),

                    if (unreadCount > 0)
                      Container(
                        padding: PaddingH6,
                        decoration: BoxDecoration(
                          color: palette.accent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          unreadCount > 99 ? '99+' : '$unreadCount',
                          style: TextStyle(
                            fontSize: AppFontSize.s12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            height: 1.2,
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              PopupMenuDivider(height: 6, color: palette.border),

              PopupMenuItem<_AvatarMenuAction>(
                value: _AvatarMenuAction.logout,
                height: 42,
                child: Row(
                  spacing: 12,
                  children: [
                    Icon(
                      Icons.logout_rounded,
                      size: 18,
                      color: palette.danger,
                    ),

                    ScalableText(
                      '登出',
                      style: TextStyle(
                        fontSize: AppFontSize.s14,
                        fontWeight: FontWeight.w600,
                        color: palette.danger,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            child: avatarCircle,
          ),
        );
      },
    );
  }
}

/// 底部悬浮磨砂胶囊导航栏，并自带底部柔渐变保护区。
class IndexFloatingDock extends StatelessWidget {
  const IndexFloatingDock({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  static const _destinations = [
    (
      label: '番剧',
      icon: Icons.local_fire_department_outlined,
      selectedIcon: Icons.local_fire_department_rounded,
    ),
    (
      label: '筛选',
      icon: Icons.filter_alt_outlined,
      selectedIcon: Icons.filter_alt_rounded,
    ),
    (
      label: '收藏',
      icon: Icons.star_border_rounded,
      selectedIcon: Icons.star_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final double bottomInset = MediaQuery.paddingOf(context).bottom;

    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          // 柔光底部渐变，避免滚动卡片硬切在胶囊后方
          IgnorePointer(
            child: Container(
              height: 84 + bottomInset,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  stops: const [0.0, 0.42, 1.0],
                  colors: [
                    palette.canvas.withValues(alpha: 0.94),
                    palette.canvas.withValues(alpha: 0.56),
                    palette.canvas.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),

          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: palette.dockShadow,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                    child: Container(
                      padding: Padding6,
                      decoration: BoxDecoration(
                        color: palette.dockBg,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: palette.dockBorder),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 6,
                        children: List.generate(_destinations.length, (index) {
                          final item = _destinations[index];
                          final bool active = index == selectedIndex;

                          return Semantics(
                            button: true,
                            selected: active,
                            label: item.label,
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(999),
                                onTap: () {
                                  FocusScope.of(context).unfocus();
                                  onDestinationSelected(index);
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOutCubic,
                                  padding: active ? PaddingH16V6 : PaddingH12V6,
                                  decoration: BoxDecoration(
                                    color: active ? palette.accentSoft : Colors.transparent,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        active ? item.selectedIcon : item.icon,
                                        size: 20,
                                        color: active ? palette.accent : palette.textSecondary,
                                      ),

                                      AnimatedSize(
                                        duration: const Duration(milliseconds: 220),
                                        curve: Curves.easeOutCubic,
                                        child: active
                                          ? Padding(
                                              padding: const EdgeInsets.only(left: 6),
                                              child: ScalableText(
                                                item.label,
                                                style: TextStyle(
                                                  fontSize: AppFontSize.s14,
                                                  fontWeight: FontWeight.w700,
                                                  color: palette.accent,
                                                ),
                                              ),
                                            )
                                          : const SizedBox.shrink(),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
