import 'dart:async';

import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/hive.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/providers/history_model.dart';
import 'package:bangu_lite/widgets/components/history_page_panels.dart';
import 'package:bangu_lite/widgets/dialogs/general_transition_dialog.dart';
import 'package:bangu_lite/widgets/fragments/refresh_indicator.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:ff_annotation_route_core/ff_annotation_route_core.dart';
import 'package:flutter/material.dart';

export 'package:bangu_lite/widgets/components/history_page_panels.dart';

@FFRoute(name: '/history')
class const BangumiHistoryPage({super.key}) extends StatefulWidget {
  @override
  State<BangumiHistoryPage> createState() => BangumiHistoryPageState();
}

class BangumiHistoryPageState extends State<BangumiHistoryPage>
    with TickerProviderStateMixin {
  final HistoryModel historyModel = HistoryModel();

  @override
  void initState() {
    super.initState();

    historyModel.historyPageController = PageController();
    historyModel.bottomBarController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    historyModel.initData();
  }

  @override
  void dispose() {
    historyModel.dispose();
    super.dispose();
  }

  void createDeleteAnimation(int itemID) {
    if (historyModel.deleteControllers.containsKey(itemID)) return;

    final controller = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    final animation = Tween<double>(
      begin: 1.0,
      end: 0.0,
    ).animate(
      CurvedAnimation(
        parent: controller,
        curve: Curves.easeInOut,
      ),
    );

    historyModel.deleteControllers[itemID] = controller;
    historyModel.deleteAnimations[itemID] = animation;
  }

  Future<void> deleteSingleItem(int itemID) async {
    if (historyModel.deletingItems.contains(itemID)) return;

    setState(() {
      historyModel.deletingItems.add(itemID);
      createDeleteAnimation(itemID);
    });

    final AnimationController? controller = historyModel.deleteControllers[itemID];
    if (controller != null) {
      await controller.forward();
    }

    await MyHive.historySurfDataBase.delete(itemID);
    if (!mounted) return;

    historyModel.deleteControllers.remove(itemID)?.dispose();
    historyModel.deleteAnimations.remove(itemID);
    historyModel.deletingItems.remove(itemID);

    setState(() {
      historyModel.initData();
    });

    fadeToaster(
      color: getCurrentThemeColor(context),
      context: context,
      message: '记录已删除',
    );
  }

  Future<void> deleteSelectedItems() async {
    if (historyModel.selectedItems.isEmpty) return;

    final List<int> itemsToDelete = List<int>.from(historyModel.selectedItems);

    setState(() {
      for (final itemID in itemsToDelete) {
        historyModel.deletingItems.add(itemID);
        createDeleteAnimation(itemID);
      }
    });

    final List<Future<void>> animations = [
      for (final itemID in itemsToDelete)
        if (historyModel.deleteControllers[itemID] != null)
          historyModel.deleteControllers[itemID]!.forward(),
    ];
    await Future.wait(animations);

    await Future.wait(
      itemsToDelete.map((itemID) => MyHive.historySurfDataBase.delete(itemID)),
    );
    if (!mounted) return;

    historyModel.clearAllSelectionData();
    await historyModel.toggleMultiSelectMode(isOpen: false);
    if (!mounted) return;

    setState(() {
      historyModel.initData();
    });

    fadeToaster(
      context: context,
      message: '已删除 ${itemsToDelete.length} 条记录',
    );
  }

  Future<void> clearAllHistory() async {
    await MyHive.historySurfDataBase.clear();
    if (!mounted) return;

    await historyModel.toggleMultiSelectMode(isOpen: false);
    if (!mounted) return;

    setState(() {
      historyModel.initData();
    });

    fadeToaster(
      color: getCurrentThemeColor(context),
      context: context,
      message: '历史记录已清空',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const ScalableText('历史记录'),
        leading: ValueListenableBuilder<bool>(
          valueListenable: historyModel.multiSelectModeNotifier,
          builder: (_, multiSelectMode, _) {
            return PopScope(
              canPop: !multiSelectMode,
              onPopInvokedWithResult: (popStatus, _) {
                if (historyModel.multiSelectModeNotifier.value) {
                  historyModel.toggleMultiSelectMode();
                }
              },
              child: IconButton(
                onPressed: () {
                  multiSelectMode ?
                    historyModel.toggleMultiSelectMode() :
                    Navigator.of(context).pop();
                },
                icon: multiSelectMode ? const Icon(Icons.close) : const Icon(Icons.arrow_back),
              ),
            );
          },
        ),
        actions: [
          HistoryAppBarActions(
            historyModel: historyModel,
            onClearAll: () {
              showTransitionAlertDialog(
                context,
                title: "清空全部历史记录",
                content: "确定要清空全部历史记录吗？",
                confirmAction: clearAllHistory,
              );
            },
          ),
        ],
      ),
      body: EasyRefresh(
        triggerAxis: Axis.vertical,
        onRefresh: () => setState(() {
          historyModel.initData();
        }),
        header: const TextHeader(),
        child: HistoryPageContent(
          historyModel: historyModel,
          onDeleteSingleItem: deleteSingleItem,
        ),
      ),
      bottomNavigationBar: HistoryBottomActionBar(
        historyModel: historyModel,
        onConfirmDeleteSelected: () {
          if (historyModel.selectedItems.isEmpty) return;

          showTransitionAlertDialog(
            context,
            title: '历史记录删除',
            content: '确定要删除选中的 ${historyModel.selectedItems.length} 条记录吗？',
            confirmAction: deleteSelectedItems,
          );
        },
      ),
    );
  }
}
