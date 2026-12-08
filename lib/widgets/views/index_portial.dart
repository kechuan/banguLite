import 'package:bangu_lite/catalogs/index/bangumi_calendar_page.dart';
import 'package:bangu_lite/catalogs/index/bangumi_sort_page.dart';
import 'package:bangu_lite/catalogs/index/bangumi_star_page.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/index_navigation.dart';
import 'package:flutter/material.dart';

class const IndexPortial({
  super.key,
  required final ValueNotifier<int> selectedPageIndexNotifier,
}) extends StatefulWidget {
  @override
  State<IndexPortial> createState() => _IndexPortialState();
}

class _IndexPortialState extends State<IndexPortial> {
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: widget.selectedPageIndexNotifier.value);
    widget.selectedPageIndexNotifier.addListener(_onPageIndexChanged);
  }

  void _onPageIndexChanged() {
    if (!_pageController.hasClients) return;
    _pageController.animateToPage(
      widget.selectedPageIndexNotifier.value,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    widget.selectedPageIndexNotifier.removeListener(_onPageIndexChanged);
    _pageController.dispose();
    super.dispose();
  }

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
              // 隔离内部各 Tab 子页面的 Scaffold，避免与外层 Scaffold 同时注册到根 ScaffoldMessenger 引发 SnackBar Hero tag 冲突
              Positioned.fill(
                child: ScaffoldMessenger(
                  child: PageView(
                    controller: _pageController,
                    physics: const NeverScrollableScrollPhysics(),
                    children: const [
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
