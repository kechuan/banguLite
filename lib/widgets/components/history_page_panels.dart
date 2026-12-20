import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/internal/utils/judge.dart';
import 'package:bangu_lite/models/informations/surf/surf_timeline_details.dart';
import 'package:bangu_lite/models/providers/history_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/dialogs/history_range_select_dialog.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_timeline_tile.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sliver_tools/sliver_tools.dart';

/// 预计算 15 分钟分组时间节点标记，避免在 `itemBuilder` 中变更外部闭包状态。
List<bool> computeHistoryShowTimeFlags(List<SurfTimelineDetails> rangeData) {
  DateTime recordTime = DateTime(0);
  final List<bool> flags = List<bool>.filled(rangeData.length, false);

  for (int i = 0; i < rangeData.length; i++) {
    final DateTime currentTime =
      DateTime.fromMillisecondsSinceEpoch(rangeData[i].updatedAt ?? 0);
    if (currentTime.difference(recordTime).inMinutes.abs() > 15) {
      recordTime = currentTime;
      flags[i] = true;
    }
  }

  return flags;
}

/// 多选模式联动显隐动效外壳（底部操作栏与左侧复选框共用）。
class const HistoryRevealTransition({
  super.key,
  required final AnimationController controller,
  required final Axis slideAxis,
  required final Widget child,
  final double extent = 60,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (_, animatedChild) {
        final double progress = controller.value;
        if (progress < 0.1) return const SizedBox.shrink();
        if (progress > 0.9) return animatedChild!;

        final Offset offset =
          slideAxis == Axis.vertical ?
          Offset(0, extent - progress * extent) :
          Offset(progress * extent - extent, 0);

        final Widget content = Opacity(
          opacity: progress,
          child: Transform.translate(
            offset: offset,
            child: animatedChild!,
          ),
        );

        return slideAxis == Axis.horizontal ?
          SizedBox(width: progress * extent, child: content) :
          content;
      },
      child: child,
    );
  }
}

/// 历史记录页顶部操作栏。
class const HistoryAppBarActions({
  super.key,
  required final HistoryModel historyModel,
  required final VoidCallback onClearAll,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        historyModel.multiSelectModeNotifier,
        historyModel.multiSelectCountNotifier,
        historyModel.historyPageController,
      ]),
      builder: (_, _) {
        final bool multiSelectMode = historyModel.multiSelectModeNotifier.value;
        final int currentPage = historyModel.resolveCurrentPageIndex();
        final bool allCurrentPageSelected =
          historyModel.isPageFullySelected(currentPage);

        return Row(
          spacing: 6,
          children: [
            if (kDebugMode)
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: getCurrentThemeColor(context).withValues(alpha: 0.8),
                    width: 1,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: IconButton(
                  onPressed: () {
                    debugPrint(
                      "totalCount:${historyModel.dataSource.length}\n"
                      "localHistoryPageMap:${historyModel.localHistoryPageMap}",
                    );
                  },
                  icon: const Icon(Icons.date_range),
                ),
              ),

            if (multiSelectMode)
              IconButton(
                onPressed: () {
                  historyModel.toggleSelectCurrentPage(
                    historyModel.resolveCurrentPageIndex(),
                  );
                },
                icon: Icon(
                  allCurrentPageSelected ? Icons.deselect : Icons.select_all,
                ),
              )
            else ...[
              IconButton(
                onPressed: () => historyModel.toggleMultiSelectMode(),
                icon: const Icon(Icons.checklist),
                tooltip: '多选模式',
              ),
              IconButton(
                onPressed: onClearAll,
                icon: const Icon(Icons.delete_sweep),
                tooltip: '清空全部',
              ),
            ],
          ],
        );
      },
    );
  }
}

/// 历史记录页多选模式底部操作栏。
class const HistoryBottomActionBar({
  super.key,
  required final HistoryModel historyModel,
  required final VoidCallback onConfirmDeleteSelected,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: PaddingH12V16,
      child: HistoryRevealTransition(
        controller: historyModel.bottomBarController,
        slideAxis: Axis.vertical,
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(
              top: BorderSide(
                color: Theme.of(context).dividerColor,
                width: 0.5,
              ),
            ),
          ),
          child: SafeArea(
            child: Row(
              children: [
                Expanded(
                  child: ValueListenableBuilder<int>(
                    valueListenable: historyModel.multiSelectCountNotifier,
                    builder: (_, multiSelectCount, _) {
                      return ScalableText('已选择 $multiSelectCount 项');
                    },
                  ),
                ),

                ElevatedButton.icon(
                  onPressed: onConfirmDeleteSelected,
                  icon: const Icon(Icons.delete),
                  label: const ScalableText('删除'),
                  style: ElevatedButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 历史记录顶部日期范围翻页条。
class const HistoryDateRangeBar({
  super.key,
  required final HistoryModel historyModel,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final List<String> groupKeys = historyModel.groupIndices.keys.toList(growable: false);

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: getCurrentThemeColor(context).withValues(alpha: 0.5),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            onPressed: () {
              if (!historyModel.historyPageController.hasClients) return;
              historyModel.historyPageController.previousPage(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
              );
            },
            icon: const Icon(Icons.arrow_back_ios_new_outlined),
          ),

          AnimatedBuilder(
            animation: historyModel.historyPageController,
            builder: (_, rangeButton) {
              final int currentPage = historyModel.resolveCurrentPageIndex();
              final int startIndex = historyModel.convertHistoryPageStartIndex(currentPage);
              final int endIndex = historyModel.convertHistoryPageEndIndex(currentPage);

              return Row(
                spacing: 16,
                children: [
                  ScalableText(
                    "${groupKeys.elementAtOrNull(startIndex) ?? ""}"
                    " ~ "
                    "${groupKeys.elementAtOrNull(endIndex) ?? ""}",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppFontSize.s16),
                  ),

                  rangeButton!,
                ],
              );
            },
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: getCurrentThemeColor(context).withValues(alpha: 0.5),
              ),
              child: IconButton(
                onPressed: () async {
                  if (!historyModel.historyPageController.hasClients) return;
                  final int? selectedIndex = await showHistoryDateRangeSelectDialog(
                    context,
                    historyModel.resolveCurrentPageIndex(),
                    historyModel: historyModel,
                  );
                  if (selectedIndex != null && historyModel.historyPageController.hasClients) {
                    historyModel.historyPageController.jumpToPage(selectedIndex);
                  }
                },
                icon: const Icon(Icons.date_range),
              ),
            ),
          ),

          IconButton(
            onPressed: () {
              if (!historyModel.historyPageController.hasClients) return;
              historyModel.historyPageController.nextPage(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
              );
            },
            icon: const Icon(Icons.arrow_forward_ios_outlined),
          ),
        ],
      ),
    );
  }
}

/// 历史记录日期吸顶分组头。
class const HistorySectionHeader({
  super.key,
  required final String dateTimeText,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SliverPinnedHeader(
      child: Container(
        padding: PaddingH12,
        decoration: BoxDecoration(
          border: Border(bottom: Divider.createBorderSide(context)),
          color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.6),
        ),
        child: SizedBox(
          height: 50,
          child: Align(
            alignment: Alignment.centerLeft,
            child: ScalableText(dateTimeText, style: const TextStyle(fontSize: 14)),
          ),
        ),
      ),
    );
  }
}

/// 单条历史浏览记录条目（含多选框、时间戳、主体卡片与多选态删除按钮）。
class const HistoryRecordTile({
  super.key,
  required final HistoryModel historyModel,
  required final SurfTimelineDetails item,
  required final bool showTimeLabel,
  final ValueChanged<int>? onDeleteSingleItem,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final int? itemID = item.detailID;
    final DateTime currentTime =
      DateTime.fromMillisecondsSinceEpoch(item.updatedAt ?? 0);

    return GestureDetector(
      onLongPress: () {
        if (!historyModel.multiSelectModeNotifier.value) {
          historyModel.toggleMultiSelectMode();
        }
      },
      onTap: () {
        if (historyModel.multiSelectModeNotifier.value && itemID != null) {
          historyModel.toggleItemSelection(itemID);
        }
      },
      child: Stack(
        children: [
          Positioned.fill(
            child: ValueListenableBuilder<int>(
              valueListenable: historyModel.multiSelectCountNotifier,
              builder: (_, _, _) {
                final bool isSelected =
                  itemID != null && historyModel.selectedItems.contains(itemID);
                return Container(
                  decoration: BoxDecoration(
                    color:
                      isSelected ?
                      Theme.of(context).colorScheme.primary.withValues(alpha: 0.1) :
                      null,
                    borderRadius: BorderRadius.circular(8),
                  ),
                );
              },
            ),
          ),

          Row(
            spacing: 6,
            children: [
              HistoryRevealTransition(
                controller: historyModel.bottomBarController,
                slideAxis: Axis.horizontal,
                child: ValueListenableBuilder<int>(
                  valueListenable: historyModel.multiSelectCountNotifier,
                  builder: (_, _, _) {
                    return Checkbox(
                      value: itemID != null && historyModel.selectedItems.contains(itemID),
                      onChanged: (_) {
                        if (itemID != null) historyModel.toggleItemSelection(itemID);
                      },
                    );
                  },
                ),
              ),

              Padding(
                padding: judgeLandscapeMode(context) ? PaddingH16 + PaddingH12 : PaddingH12,
                child: ScalableText(
                  '${convertDigitNumString(currentTime.hour)}:${convertDigitNumString(currentTime.minute)}',
                  style: TextStyle(
                    color: showTimeLabel ? Colors.grey : Colors.transparent,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              Expanded(
                child: Padding(
                  padding: PaddingH12,
                  child: MultiProvider(
                    key: ValueKey(itemID),
                    providers: [
                      Provider<SurfTimelineDetails>.value(value: item),
                      Provider<BangumiTimelineTileUIConfig>.value(
                        value: BangumiTimelineTileUIConfig(
                          isRecordMode: true,
                          onInterception: () {
                            if (historyModel.multiSelectModeNotifier.value) {
                              if (itemID != null) {
                                historyModel.toggleItemSelection(itemID);
                              }
                              return false;
                            }
                            return true;
                          },
                        ),
                      ),
                    ],
                    child: const BangumiTimelineTile(),
                  ),
                ),
              ),

              // 多选模式下显示的单项快捷删除按钮
              ValueListenableBuilder<bool>(
                valueListenable: historyModel.multiSelectModeNotifier,
                builder: (_, multiSelectMode, child) {
                  return multiSelectMode ? child! : const SizedBox.shrink();
                },
                child: IconButton(
                  onPressed: () {
                    if (itemID != null) onDeleteSingleItem?.call(itemID);
                  },
                  icon: const Icon(Icons.close),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 历史记录分页内容视图。
class const HistoryPageContent({
  super.key,
  required final HistoryModel historyModel,
  final ValueChanged<int>? onDeleteSingleItem,
}) extends StatelessWidget {
  List<Widget> buildPageSections(int pageIndex) {
    final int pageStartGroup = historyModel.convertHistoryPageStartIndex(pageIndex);
    final int pageGroupCount = historyModel.getCurrentPageGroupCount(pageIndex);
    final List<MapEntry<String, int>> groupEntries =
      historyModel.groupIndices.entries.toList(growable: false);
    final List<int> groupCounts = historyModel.cachedGroupCounts;

    return List.generate(pageGroupCount, (index) {
      final int groupIdx = pageStartGroup + index;
      final MapEntry<String, int> entry = groupEntries[groupIdx];
      final int startIndex = entry.value;
      final int itemCount = groupCounts[groupIdx];
      final String headerText =
        "${entry.key}${kDebugMode ? '\t[index:$startIndex]' : ''}";

      final List<SurfTimelineDetails> rangeData =
        historyModel.dataSource.sublist(startIndex, startIndex + itemCount);
      final List<bool> showTimeFlags = computeHistoryShowTimeFlags(rangeData);

      return MultiSliver(
        pushPinnedChildren: true,
        children: [
          HistorySectionHeader(dateTimeText: headerText),
          SliverPadding(
            padding: PaddingH6V12,
            sliver: SliverList.builder(
              itemCount: rangeData.length,
              itemBuilder: (_, itemIndex) {
                final SurfTimelineDetails item = rangeData[itemIndex];
                final int? itemID = item.detailID;
                final Animation<double>? deleteAnimation =
                  (itemID != null && historyModel.deletingItems.contains(itemID)) ?
                  historyModel.deleteAnimations[itemID] :
                  null;

                final Widget tile = HistoryRecordTile(
                  historyModel: historyModel,
                  item: item,
                  showTimeLabel: showTimeFlags[itemIndex],
                  onDeleteSingleItem: onDeleteSingleItem,
                );

                if (deleteAnimation == null) return tile;

                return AnimatedBuilder(
                  animation: deleteAnimation,
                  builder: (_, child) {
                    return SizeTransition(
                      sizeFactor: deleteAnimation,
                      child: FadeTransition(
                        opacity: deleteAnimation,
                        child: child,
                      ),
                    );
                  },
                  child: tile,
                );
              },
            ),
          ),
        ],
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: Padding16,
        child: Column(
          spacing: 12,
          children: [
            HistoryDateRangeBar(historyModel: historyModel),

            Expanded(
              child: PageView(
                controller: historyModel.historyPageController,
                children: [
                  if (historyModel.historyPages.isEmpty)
                    const Center(
                      child: ScalableText("空空如也"),
                    )
                  else
                    for (int index = 0; index < historyModel.historyPages.length; index++)
                      CustomScrollView(
                        slivers: buildPageSections(index),
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
