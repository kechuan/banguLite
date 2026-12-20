import 'dart:math' as math;

import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';

/// 刷新指示器胶囊基准高度（用于计算随下拉距离过渡的内边距）。
const double kRefreshIndicatorBaseHeight = 48;

/// 刷新/加载触发阈值（对齐 6px 网格，兼顾窄视口与常规视口的手势拉动距离）。
const double kRefreshIndicatorTriggerOffset = 60;

/// 刷新/加载越界阻尼：保留轻度橡皮筋阻尼，同时设定下限避免窄视口下阻力趋近 0 导致拉满半屏仍达不到触发阈值。
double refreshIndicatorFrictionFactor(double overscrollFraction) {
  final double clamped = overscrollFraction.clamp(0.0, 0.55);
  return math.max(0.42, 0.72 * math.pow(1 - clamped, 2).toDouble());
}

class const TextIndicator({
  super.key,

  /// Indicator properties and state.
  required final IndicatorState state,

  /// Indicator disappears duration.
  /// When the mode is [IndicatorMode.processed].
  required final Duration disappearDuration,

  /// True for up and left.
  /// False for down and right.
  required final bool reverse,

  /// See [ProgressIndicator.backgroundColor].
  final Color? backgroundColor,

  /// See [ProgressIndicator.color].
  final Color? color,

  /// See [ProgressIndicator.valueColor].
  final Animation<Color?>? valueColor,

  /// See [ProgressIndicator.semanticsLabel].
  final String? semanticsLabel,

  /// See [ProgressIndicator.semanticsLabel].
  final String? semanticsValue,

  /// Icon when [IndicatorResult.noMore].
  final Widget? noMoreIcon,

  /// Show bezier background.
  final bool showBezierBackground = false,

  /// Bezier background color.
  /// See [BezierBackground.color].
  final Color? bezierBackgroundColor,

  /// Bezier background animation.
  /// See [BezierBackground.useAnimation].
  final bool bezierBackgroundAnimation = false,

  /// Bezier background bounce.
  /// See [BezierBackground.bounce].
  final bool bezierBackgroundBounce = false,
}) extends StatefulWidget {
  @override
  State<TextIndicator> createState() => TextIndicatorState();
}

class TextIndicatorState extends State<TextIndicator> {
  IndicatorMode get mode => widget.state.mode;
  IndicatorResult get result => widget.state.result;
  Axis get axis => widget.state.axis;
  double get offset => widget.state.offset;
  double get actualTriggerOffset => widget.state.actualTriggerOffset;

  Widget buildIndicator(AppSurfacePalette palette) {
    if (offset <= 0) {
      return const SizedBox.shrink();
    }

    final bool isNoMore = result == IndicatorResult.noMore;
    final double progress =
      actualTriggerOffset > 0 ?
      (offset / actualTriggerOffset).clamp(0.0, 1.5) :
      1.0;

    late final String stateText;
    late final Color bgColor;
    late final Color borderColor;
    late final Color iconColor;
    late final Color textColor;
    late final Widget leadingWidget;

    if (isNoMore) {
      stateText = '没有更多内容了';
      bgColor = widget.backgroundColor ?? palette.cardSurface;
      borderColor = palette.border;
      iconColor = palette.textTertiary;
      textColor = palette.textTertiary;
      leadingWidget = widget.noMoreIcon ??
        Icon(Icons.horizontal_rule_rounded, size: 16, color: iconColor);
    } else {
      switch (mode) {
        case IndicatorMode.drag:
          stateText = widget.reverse ? '上拉加载更多' : '下拉刷新内容';
          bgColor = widget.backgroundColor ?? palette.hotCardSurface;
          borderColor = palette.border;
          iconColor = widget.color ?? palette.textSecondary;
          textColor = palette.textSecondary;
          leadingWidget = Transform.rotate(
            angle: progress * math.pi * 1.5,
            child: Icon(Icons.refresh_rounded, size: 16, color: iconColor),
          );

        case IndicatorMode.armed:
        case IndicatorMode.ready:
          stateText = widget.reverse ? '释放以加载' : '释放以刷新';
          bgColor = widget.backgroundColor ??
            Color.lerp(palette.cardSurface, palette.accentSoft, palette.isDark ? 0.40 : 0.72)!;
          borderColor = Color.lerp(palette.border, palette.accent, 0.45)!;
          iconColor = widget.color ?? palette.accent;
          textColor = palette.textPrimary;
          leadingWidget = Icon(Icons.refresh_rounded, size: 16, color: iconColor);

        case IndicatorMode.processing:
        case IndicatorMode.processed:
          stateText = widget.reverse ? '加载中' : '刷新中';
          bgColor = widget.backgroundColor ??
            Color.lerp(palette.cardSurface, palette.accentSoft, palette.isDark ? 0.40 : 0.72)!;
          borderColor = Color.lerp(palette.border, palette.accent, 0.45)!;
          iconColor = widget.color ?? palette.accent;
          textColor = palette.textPrimary;
          leadingWidget = SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: iconColor,
            ),
          );

        case IndicatorMode.done:
          stateText = widget.reverse ? '加载完成' : '刷新成功';
          bgColor = widget.backgroundColor ??
            Color.lerp(palette.cardSurface, palette.machaSoft, palette.isDark ? 0.40 : 0.72)!;
          borderColor = Color.lerp(palette.border, palette.machaFg, 0.45)!;
          iconColor = palette.machaFg;
          textColor = palette.machaFg;
          leadingWidget = Icon(Icons.check_rounded, size: 16, color: iconColor);

        default:
          stateText = widget.reverse ? '加载中' : '刷新中';
          bgColor = widget.backgroundColor ?? palette.cardSurface;
          borderColor = palette.border;
          iconColor = widget.color ?? palette.textSecondary;
          textColor = palette.textSecondary;
          leadingWidget = Icon(Icons.refresh_rounded, size: 16, color: iconColor);
      }
    }

    return Container(
      alignment:
        axis == Axis.vertical ?
        (widget.reverse ? Alignment.topCenter : Alignment.bottomCenter) :
        (widget.reverse ? Alignment.centerLeft : Alignment.centerRight),
      height: axis == Axis.vertical ? actualTriggerOffset : double.infinity,
      width: axis == Axis.horizontal ? actualTriggerOffset : double.infinity,
      padding: Padding6,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: PaddingH16V6,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
          boxShadow: palette.cardShadow,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            leadingWidget,

            ScalableText(
              stateText,
              style: TextStyle(
                fontSize: AppFontSize.s13,
                
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    double effectiveOffset = offset;
    if (widget.state.indicator.infiniteOffset != null &&
      widget.state.indicator.position == IndicatorPosition.locator &&
      (mode != IndicatorMode.inactive || result == IndicatorResult.noMore)) {
      effectiveOffset = actualTriggerOffset;
    }

    final double padding = math.max(offset - kRefreshIndicatorBaseHeight, 0) / 2;
    final bool isActiveMode = const [
      IndicatorMode.armed,
      IndicatorMode.ready,
      IndicatorMode.processing,
      IndicatorMode.processed,
      IndicatorMode.done,
    ].contains(mode);
    final double pullRatio =
      actualTriggerOffset > 0 ?
      (offset / actualTriggerOffset).clamp(0.0, 1.0) :
      1.0;
    final double resolvedOpacity = isActiveMode ? 1.0 : math.max(0.35, pullRatio);

    return Opacity(
      opacity: resolvedOpacity,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          SizedBox(
            width: axis == Axis.vertical ? double.infinity : effectiveOffset,
            height: axis == Axis.horizontal ? double.infinity : effectiveOffset,
          ),

          Positioned(
            top:
              axis == Axis.vertical ?
              (widget.reverse ? padding : null) :
              0,
            bottom:
              axis == Axis.vertical ?
              (widget.reverse ? null : padding) :
              0,
            left:
              axis == Axis.horizontal ?
              (widget.reverse ? padding : null) :
              0,
            right:
              axis == Axis.horizontal ?
              (widget.reverse ? null : padding) :
              0,
            child: Center(
              child: buildIndicator(palette),
            ),
          ),
        ],
      ),
    );
  }
}

class const TextHeader({
  final bool? reverse,
  super.triggerOffset = kRefreshIndicatorTriggerOffset,
  super.safeArea = false,
  super.triggerWhenRelease = true,
  super.frictionFactor = refreshIndicatorFrictionFactor,
}) extends MaterialHeader {

  @override
  Widget build(BuildContext context, IndicatorState state) {
    return TextIndicator(
      key: key,
      state: state,
      disappearDuration: processedDuration,
      reverse: reverse ?? state.reverse,
      backgroundColor: backgroundColor,
      color: color,
      valueColor: valueColor,
      semanticsLabel: semanticsLabel,
      semanticsValue: semanticsValue,
      noMoreIcon: noMoreIcon,
      showBezierBackground: showBezierBackground,
      bezierBackgroundColor: bezierBackgroundColor,
      bezierBackgroundAnimation: bezierBackgroundAnimation,
      bezierBackgroundBounce: bezierBackgroundBounce,
    );
  }
}

class const TextFooter({
  final bool? reverse = true,
  super.triggerOffset = kRefreshIndicatorTriggerOffset,
  super.safeArea = false,
  super.triggerWhenRelease = true,
  super.frictionFactor = refreshIndicatorFrictionFactor,
}) extends MaterialFooter {

  @override
  Widget build(BuildContext context, IndicatorState state) {
    return TextIndicator(
      key: key,
      state: state,
      disappearDuration: processedDuration,
      reverse: reverse ?? state.reverse,
      backgroundColor: backgroundColor,
      color: color,
      valueColor: valueColor,
      semanticsLabel: semanticsLabel,
      semanticsValue: semanticsValue,
      noMoreIcon: noMoreIcon,
      showBezierBackground: showBezierBackground,
      bezierBackgroundColor: bezierBackgroundColor,
      bezierBackgroundAnimation: bezierBackgroundAnimation,
      bezierBackgroundBounce: bezierBackgroundBounce,
    );
  }
}
