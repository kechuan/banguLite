import 'dart:math';

import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/catalogs/index/bangumi_star_page.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_drawer.dart';
import 'package:bangu_lite/widgets/fragments/app_user_avatar.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:bangu_lite/widgets/fragments/toggle_theme_mode_button.dart';
import 'package:flutter/material.dart';
import 'package:bangu_lite/catalogs/index/bangumi_calendar_page.dart';
import 'package:bangu_lite/catalogs/index/bangumi_sort_page.dart';
import 'package:bangu_lite/delegates/search_delegates.dart';
import 'package:provider/provider.dart';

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
  final ValueNotifier<bool> expandedMenuNotifier = ValueNotifier(false);

  @override
  void dispose() {
    expandedMenuNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {

    final indexModel = context.read<IndexModel>();
    
    return ValueListenableBuilder(
      valueListenable: widget.selectedPageIndexNotifier,
      builder: (_,currentPageIndex,railLeading) {

        expandedMenuNotifier.value = false;

        return Scaffold(
          body: Row(
            children: [
        
            Column(
        
              children: [
        
                Expanded(
                  child: SizedBox(
                    width: 80,
                    child: NavigationRail(
                      groupAlignment: -1.0,
                      labelType: NavigationRailLabelType.all,
                      selectedIndex: currentPageIndex,
                      leading: railLeading!,
                      //因为是trailing 本质的约束是无限的。。 可是 占据有效高度的在 onDestinationSelected 与 leading 中
                      //在widget上无法获取它们的高度 以作为调整
                    
                      destinations: const [
                            
                        NavigationRailDestination(
                          icon: Icon(Icons.local_fire_department_outlined),
                          selectedIcon: Icon(Icons.local_fire_department_rounded),
                          label: ScalableText('番剧')
                        ),
                            
                        NavigationRailDestination(
                          icon: Icon(Icons.filter_alt_outlined),
                          selectedIcon: Icon(Icons.filter_alt),
                          label: ScalableText('筛选')
                        ),
                    
                        NavigationRailDestination(
                          icon: Icon(Icons.star_border),
                          selectedIcon: Icon(Icons.star),
                          label: ScalableText('收藏')
                        ),
                    
                    
                      ],
                      onDestinationSelected: (newIndex){
                        FocusScope.of(context).unfocus();
                        widget.selectedPageIndexNotifier.value = newIndex;
                      }
                    ),
                  ),
                ),
        
        
                Material(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: SizedBox(
                      width: 80,
                      child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          spacing: 32,
                          children: [    
                            const SizedBox(
                              height: 30,
                              width: 30,
                              child: AppUserAvatar()
                            ),
                                      
                            const ToggleThemeModeButton(),
                        
                            InkResponse(
                              onTap: () {
                                indexModel.updateCachedSize();
                                Navigator.pushNamed(context,Routes.settings);
                              },
                              child: Icon(Icons.settings,size: min(30,MediaQuery.sizeOf(context).width/15)),
                            ),
                        
                        
                          ],
                      ),
                    ),
                  ),
                )
                      
        
              ],
            ),
        
            const VerticalDivider(width: 1),
        
            Expanded(
              child: Stack(
                children: [

                  // 隔离内部 3 个 Tab 子页面的 Scaffold，仅由外层 Scaffold 承接全局 SnackBar，避免路由切换时多个 SnackBar Hero tag 冲突
                  ScaffoldMessenger(
                    child: IndexedStack(
                      index: currentPageIndex,
                      children: const [
                        BangumiCalendarPage(),
                        BangumiSortPage(),
                        BangumiStarPage()
                      ],
                    ),
                  ),
        
                  ValueListenableBuilder(
                    valueListenable: expandedMenuNotifier,
                    builder: (_,menuExpandedStatus,menu) {
        
                      return AnimatedPositioned(
                        left: menuExpandedStatus ? 0 : -350,
                        width: min(350, MediaQuery.sizeOf(context).width*3/4),
                        height: MediaQuery.sizeOf(context).height,
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOut,
                        child: menu!
                        
                      );
                    },
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Material(
                        color: Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0.9),
                        child: const AppDrawer()
                      )
                    ),
                  )
        
        
                ],
              ),
            )
            
          ],
        ),
      );
      },
      child: Padding( 
        padding: const EdgeInsets.symmetric(vertical: 25),
        child: Column(
          spacing: 16,
          children: [

            const Column(
              children: [
                Icon(Icons.live_tv_rounded),
                ScalableText("BanguLite"),
              ],
            ),


            IconButton(
              onPressed: ()=> expandedMenuNotifier.value = !expandedMenuNotifier.value,
              icon: const Icon(Icons.menu)
            ),
            

            IconButton(
              onPressed: ()=> showSearch(
                context: context,
                delegate: CustomSearchDelegate()
              ),
              icon: const Icon(Icons.search)
            ),
              
          ],
        ),
      ),
      
      
    );
    
  }
}