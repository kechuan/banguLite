import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/general_content_header.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';

/// 通用吸顶毛玻璃顶部导航栏（占满窗口全宽，左返回 + 标题，右侧可选操作区）。
class const LitePageHeaderBar({
  super.key,
  required final String title,
  required final bool isLandscape,
  final Widget? trailing,
  final VoidCallback? onBack,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return PinnedFrostedHeader(
      showBottomBorder: true,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 54,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: isLandscape ? 18 : 12),
            child: Row(
              spacing: isLandscape ? 12 : 6,
              children: [
                GeneralContentHeaderIconButton(
                  tooltip: '返回',
                  icon: Icons.arrow_back_rounded,
                  onTap: onBack ?? () => Navigator.of(context).maybePop(),
                ),

                Expanded(
                  child: ScalableText(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppFontSize.s18,
                      color: palette.textPrimary,
                    ),
                  ),
                ),

                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
