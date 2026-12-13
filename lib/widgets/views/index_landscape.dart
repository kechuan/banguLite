import 'package:bangu_lite/catalogs/index/bangumi_calendar_page.dart';
import 'package:bangu_lite/catalogs/index/bangumi_sort_page.dart';
import 'package:bangu_lite/catalogs/index/bangumi_star_page.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/index_navigation.dart';
import 'package:flutter/material.dart';

class IndexLandscape extends StatefulWidget {
  const IndexLandscape({
    super.key,
    required this.selectedPageIndexNotifier,
  });

  final ValueNotifier<int> selectedPageIndexNotifier;

  @override
  State<IndexLandscape> createState() => _IndexLandscapeState();
}

class _IndexLandscapeState extends State<IndexLandscape> {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return ValueListenableBuilder<int>(
      valueListenable: widget.selectedPageIndexNotifier,
      builder: (_, currentPageIndex, _) {
        return Scaffold(
          backgroundColor: palette.canvas,
          appBar: const IndexAppBar(),
          body: Stack(
            children: [
              // 隔离内部 3 个 Tab 子页面的 Scaffold，仅由外层 Scaffold 承接全局 SnackBar，避免路由切换时多个 SnackBar Hero tag 冲突
              Positioned.fill(
                child: ScaffoldMessenger(
                  child: IndexedStack(
                    index: currentPageIndex,
                    children: const[
                      BangumiCalendarPage(),
                      BangumiSortPage(),
                      BangumiStarPage(),
                    ],
                  ),
                ),
              ),

              IndexFloatingDock(
                selectedIndex: currentPageIndex,
                onDestinationSelected: (newIndex) {
                  widget.selectedPageIndexNotifier.value = newIndex;
                },
              ),

            ],
          ),
        );
      },
    );
  }
}
