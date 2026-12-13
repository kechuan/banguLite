import 'package:bangu_lite/catalogs/index/bangumi_calendar_page.dart';
import 'package:bangu_lite/catalogs/index/bangumi_sort_page.dart';
import 'package:bangu_lite/catalogs/index/bangumi_star_page.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/index_navigation.dart';
import 'package:flutter/material.dart';

/// 主页统一响应式外壳（横竖屏共用同一 IndexedStack，窗口缩放或旋转时不重置 3 个 Tab 状态）。
class const IndexShell({
  super.key,
  required final ValueNotifier<int> selectedPageIndexNotifier,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Scaffold(
      backgroundColor: palette.canvas,
      appBar: const IndexAppBar(),
      body: ValueListenableBuilder<int>(
        valueListenable: selectedPageIndexNotifier,
        builder: (_, currentPageIndex, _) {
          return Stack(
            children: [
              // 隔离内部 3 个 Tab 子页面的 Scaffold，仅由外层 Scaffold 承接全局 SnackBar，避免路由切换时多个 SnackBar Hero tag 冲突
              Positioned.fill(
                child: ScaffoldMessenger(
                  child: IndexedStack(
                    index: currentPageIndex,
                    children: const [
                      BangumiCalendarPage(),
                      BangumiSortPage(),
                      BangumiStarPage(),
                    ],
                  ),
                ),
              ),

              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: IndexFloatingDock(
                  selectedIndex: currentPageIndex,
                  onDestinationSelected: (newIndex) {
                    selectedPageIndexNotifier.value = newIndex;
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
