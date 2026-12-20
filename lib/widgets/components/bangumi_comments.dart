import 'dart:async';
import 'dart:math';

import 'package:bangu_lite/internal/lifecycle.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/models/providers/comment_model.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:bangu_lite/widgets/views/comment_cache_view.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class const CommentView({
  super.key,
  required final int totalPageLength,
  required final int subjectID,
  final Color? bangumiThemeColor,
  required final PageController commentPageController,
}) extends StatefulWidget {
  @override
  State<CommentView> createState() => _CommentViewState();
}

class _CommentViewState extends LifecycleRouteState<CommentView> with SingleTickerProviderStateMixin {

  late TabController commentTabController;

  //bool handleTabChange = false;
  //既然我没办法做到pageView预先加载 但预先填充数据这点 我还是能做到的


  @override
  void initState() {
    super.initState();

    commentTabController = TabController(
      vsync: this,
      length: widget.totalPageLength,
    );

    preloadInitialPages();
  }

  void preloadInitialPages() {
    if (widget.totalPageLength <= 0 || widget.subjectID == 0) return;

    final commentModel = context.read<CommentModel>();
    unawaited(
      Future.wait(
        List.generate(
          min(3, widget.totalPageLength),
          (index) => commentModel.loadComments(pageIndex: index + 1),
        ),
      ),
    );
  }

  @override
  void didUpdateWidget(covariant CommentView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.totalPageLength != widget.totalPageLength) {
      commentTabController.dispose();
      commentTabController = TabController(
        vsync: this,
        length: widget.totalPageLength,
      );
      preloadInitialPages();
    }
  }

  @override
  void dispose() {
    commentTabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {

    if(widget.totalPageLength == 0 || widget.subjectID == 0) return const CommentLoading();

    final commentModel = context.read<CommentModel>();

    return Theme(
      data: ThemeData(
        brightness: Theme.brightnessOf(context),
        colorSchemeSeed: widget.bangumiThemeColor,
        fontFamilyFallback: convertSystemFontFamily(),
        scrollbarTheme: const ScrollbarThemeData(
          thickness: WidgetStatePropertyAll(0.0) //it work
        ),
      ),
      child: ScaffoldMessenger(
        child: Scaffold(
          appBar: AppBar(
          leading: const SizedBox.shrink(),  
          flexibleSpace: EasyRefresh(
            child: TabBar(
              controller: commentTabController,
              onTap: (value) {
                widget.commentPageController.jumpToPage(value);
              },
              isScrollable: true,
              indicatorSize: TabBarIndicatorSize.tab,
              labelPadding: EdgeInsets.symmetric(horizontal: MediaQuery.sizeOf(context).width/min(widget.totalPageLength*2.5,14)), // 同屏数量*2
              
              tabs: 
                List.generate(
                  widget.totalPageLength,
                  (index) => SizedBox(
                    child: Tab(child: ScalableText("${index+1}"))
                  )
                ),
            ),
          ),
          toolbarHeight: 60,
          
        ),
        body: EasyRefresh(
          triggerAxis: Axis.horizontal,
          child: PageView.builder(
            controller: widget.commentPageController,
            onPageChanged: (newPageIndex){
              commentModel.changePage(newPageIndex+1);
              commentTabController.animateTo(newPageIndex);
              debugPrint("PageView Changed:${newPageIndex+1}");
            },
            itemCount: widget.totalPageLength,
            itemBuilder: (_,index)=> CommentCachePage(
              currentPageIndex: index,
              id: widget.subjectID,
            ),
          ),
        ),
      ),
      ),
    );
  
  }
}

class CommentLoading extends StatelessWidget {
  const CommentLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
        length: 1,
        child: ScaffoldMessenger(
          child: Scaffold(
            appBar: AppBar(
            leading: const SizedBox.shrink(),  
            flexibleSpace: const TabBar(
              tabs: [
                SizedBox(
                  height: 60,
                  child: Center(child: ScalableText("1"))
                )
              ],
            ),
        
            toolbarHeight: 60,
            
          ),
          body: const TabBarView(
            children: [
              Center(child: CircularProgressIndicator())
            ],
          ),
        ),
      ),
      );
  }
}
