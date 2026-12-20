import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:bangu_lite/widgets/fragments/skeleton_tile_template.dart';
import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// 条目详情页通用的可折叠区块外壳（统一保活、折叠状态释放、标题与「更多」入口及骨架占位）。
class const BangumiDetailCollapsibleSection({
  super.key,
  required final EdgeInsetsGeometry padding,
  required final String title,
  required final String moreLabel,
  required final VoidCallback onTapMore,
  required final bool isLoading,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<BangumiDetailCollapsibleSection> createState() =>
    _BangumiDetailCollapsibleSectionState();
}

class _BangumiDetailCollapsibleSectionState
    extends State<BangumiDetailCollapsibleSection>
    with AutomaticKeepAliveClientMixin {
  final ValueNotifier<bool> collapseStatusNotifier = ValueNotifier<bool>(false);

  @override
  void dispose() {
    collapseStatusNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return Padding(
      padding: widget.padding,
      child: ExpansionTile(
        initiallyExpanded: !collapseStatusNotifier.value,
        tilePadding: EdgeInsets.zero,
        showTrailingIcon: false,
        shape: const Border(),
        onExpansionChanged: (expanded) => collapseStatusNotifier.value = !expanded,
        title: Row(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  ScalableText(
                    widget.title,
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  ValueListenableBuilder<bool>(
                    valueListenable: collapseStatusNotifier,
                    builder: (_, collapsed, _) => Icon(
                      collapsed ?
                        Icons.arrow_drop_down_outlined :
                        Icons.arrow_drop_up_outlined,
                    ),
                  ),
                ],
              ),
            ),

            const Spacer(),

            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: TextButton(
                onPressed: widget.onTapMore,
                child: ScalableText(
                  widget.moreLabel,
                  style: const TextStyle(decoration: TextDecoration.underline),
                ),
              ),
            ),
          ],
        ),
        children: [
          Skeletonizer(
            enabled: widget.isLoading,
            child: widget.isLoading ? const SkeletonListTileTemplate() : widget.child,
          ),
        ],
      ),
    );
  }

  @override
  bool get wantKeepAlive => true;
}
