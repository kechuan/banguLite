import 'dart:math';
import 'dart:ui';

import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/judge.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// 底部悬浮胶囊导航栏需要为滚动内容预留的基础安全区高度（不含系统手势栏高度）。
const double kIndexDockSafePadding = 96;

/// 宽屏 / 桌面端页面内容区最大居中宽度。
const double kIndexMaxContentWidth = 1160;

/// 根据视口宽度计算居中的水平外边距。
double indexHorizontalPadding(double viewportWidth) {
  if (viewportWidth > kIndexMaxContentWidth + 36) {
    return (viewportWidth - kIndexMaxContentWidth) / 2;
  }

  return viewportWidth >= 600 ? 18 : 12;
}

/// 底部悬浮胶囊导航栏 + 系统手势条的完整滚动留白。
double indexBottomSafePadding(BuildContext context) {
  return kIndexDockSafePadding + MediaQuery.paddingOf(context).bottom;
}

/// 主页及关联组件使用的轻量色彩与阴影配置，自动适配浅色、深色、纯黑深色与主题色预设。
class AppSurfacePalette {
  const AppSurfacePalette({
    required this.isDark,
    required this.canvas,
    required this.surface,
    required this.cardSurface,
    required this.hotCardSurface,
    required this.subtle,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.accent,
    required this.accentSoft,
    required this.machaSoft,
    required this.machaFg,
    required this.rubySoft,
    required this.rubyFg,
    required this.seaSoft,
    required this.seaFg,
    required this.danger,
    required this.dockBg,
    required this.dockBorder,
    required this.pinnedHeaderBg,
    required this.buttonShadow,
    required this.cardShadow,
    required this.sectionShadow,
    required this.dockShadow,
  });

  final bool isDark;
  final Color canvas;
  final Color surface;
  final Color cardSurface;
  final Color hotCardSurface;
  final Color subtle;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color accent;
  final Color accentSoft;
  final Color machaSoft;
  final Color machaFg;
  final Color rubySoft;
  final Color rubyFg;
  final Color seaSoft;
  final Color seaFg;
  final Color danger;
  final Color dockBg;
  final Color dockBorder;
  final Color pinnedHeaderBg;
  final List<BoxShadow> buttonShadow;
  final List<BoxShadow> cardShadow;
  final List<BoxShadow> sectionShadow;
  final List<BoxShadow> dockShadow;

  factory AppSurfacePalette.of(BuildContext context, {bool listen = true}) {
    // Theme.of(context) 已订阅 MainApp 顶层 Selector 对 (主题色, 深浅色, 纯黑模式) 的变更，
    // 这里直接通过 read 读取配置，既能实时响应切换，又避免在嵌套 builder 中触发 context.select 断言。
    final bool isDark = listen
      ? Theme.of(context).brightness == Brightness.dark
      : judgeDarknessMode(context);

    final config = context.read<IndexModel>().userConfig;
    final Color seedColor =
      (config.isSelectedCustomColor == true && config.customColor != null)
        ? config.customColor!
        : (config.currentThemeColor ?? AppThemeColor.ruby).color;
    final bool pureDark = isDark && config.isPureDarkMode == true;

    final ColorScheme tonedScheme = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: isDark ? Brightness.dark : Brightness.light,
    );

    final (Color accent, Color resolvedSoft) = _resolveAccentPair(
      seedColor: seedColor,
      isDark: isDark,
      surface: tonedScheme.surface,
    );

    final Color canvas = isDark
      ? (pureDark
        ? const Color(0xFF000000)
        : Color.lerp(tonedScheme.surface, accent, 0.06)!)
      : Color.lerp(const Color(0xFFFAFBFD), accent, 0.032)!;

    final Color surface = isDark
      ? (pureDark
        ? Color.lerp(const Color(0xFF101114), accent, 0.05)!
        : Color.lerp(tonedScheme.surfaceContainer, accent, 0.08)!)
      : Color.lerp(Colors.white, accent, 0.008)!;

    final Color cardSurface = isDark
      ? (pureDark
        ? Color.lerp(const Color(0xFF16181D), accent, 0.07)!
        : Color.lerp(tonedScheme.surfaceContainerHigh, accent, 0.09)!)
      : Color.lerp(Colors.white, accent, 0.008)!;

    // 热番轮换卡：浅色比背景略深一点，形成「背景 → 白容器 → 轮换卡」的轻盈层次
    final Color hotCardSurface = isDark
      ? (pureDark
        ? Color.lerp(const Color(0xFF1A1D24), accent, 0.09)!
        : Color.lerp(tonedScheme.surfaceContainerHighest, accent, 0.11)!)
      : Color.lerp(Colors.white, accent, 0.060)!;

    final Color subtle = isDark
      ? Color.lerp(tonedScheme.surfaceContainerHighest, accent, 0.13)!
      : Color.lerp(const Color(0xFFF3F5F8), accent, 0.075)!;

    final Color border = isDark
      ? Color.lerp(tonedScheme.outlineVariant, accent, 0.20)!
      : Color.lerp(const Color(0xFFE4E7EE), accent, 0.14)!;

    final Color accentSoft = isDark
      ? Color.lerp(surface, accent, 0.24)!
      : Color.lerp(resolvedSoft, accent, 0.05)!;

    final Color textPrimary = isDark
      ? Color.lerp(const Color(0xFFF3F4F8), accent, 0.04)!
      : Color.lerp(const Color(0xFF181A1F), accent, 0.06)!;

    final Color textSecondary = isDark
      ? Color.lerp(const Color(0xFFA2A8B6), accent, 0.08)!
      : Color.lerp(const Color(0xFF616670), accent, 0.09)!;

    final Color textTertiary = isDark
      ? Color.lerp(const Color(0xFF727887), accent, 0.08)!
      : Color.lerp(const Color(0xFF8C919C), accent, 0.09)!;

    return AppSurfacePalette(
      isDark: isDark,
      canvas: canvas,
      surface: surface,
      cardSurface: cardSurface,
      hotCardSurface: hotCardSurface,
      subtle: subtle,
      border: border,
      textPrimary: textPrimary,
      textSecondary: textSecondary,
      textTertiary: textTertiary,
      accent: accent,
      accentSoft: accentSoft,
      machaSoft: isDark ? const Color(0xFF173024) : const Color(0xFFE6F5E9),
      machaFg: isDark ? const Color(0xFF6EE7A0) : const Color(0xFF1E6B3A),
      rubySoft: isDark ? const Color(0xFF361B25) : const Color(0xFFFDECEF),
      rubyFg: isDark ? const Color(0xFFF48BA0) : const Color(0xFFC94860),
      seaSoft: isDark ? const Color(0xFF183047) : const Color(0xFFE7F4FD),
      seaFg: isDark ? const Color(0xFF7CC8F8) : const Color(0xFF2B8BD4),
      danger: isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
      dockBg: isDark
        ? surface.withValues(alpha: 0.82)
        : Color.lerp(Colors.white, accent, 0.03)!.withValues(alpha: 0.88),
      dockBorder: isDark
        ? Color.lerp(border, accent, 0.25)!.withValues(alpha: 0.82)
        : Color.lerp(border, accent, 0.16)!.withValues(alpha: 0.92),
      pinnedHeaderBg: isDark
        ? Color.lerp(canvas, accent, 0.05)!.withValues(alpha: 0.58)
        : Color.lerp(Colors.white, accent, 0.025)!.withValues(alpha: 0.78),
      buttonShadow: isDark
        ? const [
            BoxShadow(
              color: Color(0x52000000),
              blurRadius: 12,
              offset: Offset(0, 3),
              spreadRadius: -2,
            ),
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 2,
              offset: Offset(0, 1),
            ),
          ]
        : const [
            BoxShadow(
              color: Color(0x14131B26),
              blurRadius: 8,
              offset: Offset(0, 2),
              spreadRadius: -2,
            ),
            BoxShadow(
              color: Color(0x0B131B26),
              blurRadius: 2,
              offset: Offset(0, 1),
            ),
          ],
      cardShadow: isDark
        ? const [
            BoxShadow(
              color: Color(0x66000000),
              blurRadius: 16,
              offset: Offset(0, 6),
              spreadRadius: -4,
            ),
            BoxShadow(
              color: Color(0x40000000),
              blurRadius: 3,
              offset: Offset(0, 1),
            ),
          ]
        : const [
            BoxShadow(
              color: Color(0x16131B26),
              blurRadius: 14,
              offset: Offset(0, 4),
              spreadRadius: -4,
            ),
            BoxShadow(
              color: Color(0x0D131B26),
              blurRadius: 3,
              offset: Offset(0, 1),
            ),
          ],
      sectionShadow: isDark
        ? const [
            BoxShadow(
              color: Color(0x75000000),
              blurRadius: 24,
              offset: Offset(0, 10),
              spreadRadius: -10,
            ),
            BoxShadow(
              color: Color(0x47000000),
              blurRadius: 4,
              offset: Offset(0, 1),
            ),
          ]
        : const [
            BoxShadow(
              color: Color(0x14131B26),
              blurRadius: 24,
              offset: Offset(0, 8),
              spreadRadius: -10,
            ),
            BoxShadow(
              color: Color(0x0A131B26),
              blurRadius: 3,
              offset: Offset(0, 1),
            ),
          ],
      dockShadow: isDark
        ? const [
            BoxShadow(
              color: Color(0x8C000000),
              blurRadius: 32,
              offset: Offset(0, 12),
              spreadRadius: -6,
            ),
            BoxShadow(
              color: Color(0x52000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ]
        : const [
            BoxShadow(
              color: Color(0x24131B26),
              blurRadius: 28,
              offset: Offset(0, 10),
              spreadRadius: -6,
            ),
            BoxShadow(
              color: Color(0x0F131B26),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
    );
  }

  static (Color, Color) _resolveAccentPair({
    required Color seedColor,
    required bool isDark,
    required Color surface,
  }) {
    if (seedColor == AppThemeColor.sea.color) {
      return isDark
        ? (const Color(0xFF7CC8F8), const Color(0xFF183047))
        : (const Color(0xFF2B8BD4), const Color(0xFFE7F4FD));
    }

    if (seedColor == AppThemeColor.macha.color) {
      return isDark
        ? (const Color(0xFF6EE7A0), const Color(0xFF173324))
        : (const Color(0xFF2E8B57), const Color(0xFFE5F5EB));
    }

    if (seedColor == AppThemeColor.ruby.color) {
      return isDark
        ? (const Color(0xFFF48BA0), const Color(0xFF3B1C26))
        : (const Color(0xFFD64E67), const Color(0xFFFDECEF));
    }

    if (seedColor == AppThemeColor.ice.color) {
      return isDark
        ? (const Color(0xFF7CE6F5), const Color(0xFF14353D))
        : (const Color(0xFF0E8FA3), const Color(0xFFE3F9FC));
    }

    final hsl = HSLColor.fromColor(seedColor);
    final double tunedSaturation = max(0.45, hsl.saturation.clamp(0.0, 0.85));
    final Color accent = hsl
      .withSaturation(tunedSaturation)
      .withLightness(isDark ? hsl.lightness.clamp(0.68, 0.80) : hsl.lightness.clamp(0.36, 0.48))
      .toColor();
    final Color soft = isDark
      ? Color.lerp(surface, accent, 0.22)!
      : hsl.withSaturation(min(0.75, tunedSaturation)).withLightness(0.94).toColor();

    return (accent, soft);
  }
}

/// 轻量毛玻璃吸顶容器（用于 SliverPinnedHeader，滚动时保留半透明通透感与底部分割线）。
class PinnedFrostedHeader extends StatelessWidget {
  const PinnedFrostedHeader({
    super.key,
    required this.child,
    this.padding,
    this.showBottomBorder = true,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final bool showBottomBorder;

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: palette.isDark ? 8 : 10,
          sigmaY: palette.isDark ? 8 : 10,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.pinnedHeaderBg,
            border: showBottomBorder
              ? Border(
                  bottom: BorderSide(
                    color: palette.border.withValues(alpha: 0.65),
                  ),
                )
              : null,
          ),
          child: padding != null ? Padding(padding: padding!, child: child) : child,
        ),
      ),
    );
  }
}

/// 通用区块容器卡片，可选微投影以增强界面层次。
class AppSurfaceCard extends StatelessWidget {
  const AppSurfaceCard({
    super.key,
    required this.child,
    this.padding = Padding12,
    this.radius = 16,
    this.color,
    this.borderColor,
    this.elevated = false,
    this.cardElevation = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;
  final Color? borderColor;
  final bool elevated;
  final bool cardElevation;

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: color ?? (cardElevation ? palette.cardSurface : palette.surface),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? palette.border),
        boxShadow: cardElevation
          ? palette.cardShadow
          : (elevated ? palette.sectionShadow : null),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}
