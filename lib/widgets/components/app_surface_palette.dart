import 'dart:math';
import 'dart:ui';

import 'package:bangu_lite/internal/utils/const.dart';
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
class const AppSurfacePalette({
  required final bool isDark,
  required final Color canvas,
  required final Color surface,
  required final Color cardSurface,
  required final Color hotCardSurface,
  required final Color subtle,
  required final Color border,
  required final Color textPrimary,
  required final Color textSecondary,
  required final Color textTertiary,
  required final Color accent,
  required final Color accentSoft,
  required final Color machaSoft,
  required final Color machaFg,
  required final Color rubySoft,
  required final Color rubyFg,
  required final Color seaSoft,
  required final Color seaFg,
  required final Color amberSoft,
  required final Color amberFg,
  required final Color onAccent,
  required final Color danger,
  required final Color dockBg,
  required final Color dockBorder,
  required final Color pinnedHeaderBg,
  required final List<BoxShadow> buttonShadow,
  required final List<BoxShadow> cardShadow,
  required final List<BoxShadow> sectionShadow,
  required final List<BoxShadow> dockShadow,
}) {
  /// 比 canvas 更轻柔的内嵌表面色（用于帖子条目、楼中楼容器、用户弹窗统计条与动态列表）。
  Color get postInset => Color.lerp(surface, canvas, isDark ? 0.55 : 0.45)!;

  /// 禁用态文字与图标色（未登录筛选项、不可点选项等）。
  Color get textDisabled => textTertiary.withValues(alpha: isDark ? 0.55 : 0.60);

  /// 统一解析用于昵称、@ID、签名、楼层号和时间戳的可读主题色。
  Color resolveReadableColor(Color? overrideColor) => overrideColor ?? accent;

  static final Map<(int, bool, bool), AppSurfacePalette> _paletteCache = {};

  static ({Color foregroundColor, Color backgroundColor}) resolvePresetColors(
    AppThemeColor preset, {
    required bool isDark,
  }) {
    switch (preset) {
      case AppThemeColor.sea:
        return isDark ?
          (foregroundColor: const Color(0xFF7CC8F8), backgroundColor: const Color(0xFF183047)) :
          (foregroundColor: const Color(0xFF2B8BD4), backgroundColor: const Color(0xFFE7F4FD));
      case AppThemeColor.macha:
        return isDark ?
          (foregroundColor: const Color(0xFF6EE7A0), backgroundColor: const Color(0xFF173024)) :
          (foregroundColor: const Color(0xFF1E6B3A), backgroundColor: const Color(0xFFE6F5E9));
      case AppThemeColor.ruby:
        return isDark ?
          (foregroundColor: const Color(0xFFF48BA0), backgroundColor: const Color(0xFF361B25)) :
          (foregroundColor: const Color(0xFFC94860), backgroundColor: const Color(0xFFFDECEF));
      case AppThemeColor.ice:
        return isDark ?
          (foregroundColor: const Color(0xFF7CE6F5), backgroundColor: const Color(0xFF14353D)) :
          (foregroundColor: const Color(0xFF0E8FA3), backgroundColor: const Color(0xFFE3F9FC));
    }
  }

  factory AppSurfacePalette.of(BuildContext context) {
    // Theme.brightnessOf 已订阅 MainApp 顶层 Selector 对 (主题色, 深浅色, 纯黑模式) 的变更，
    // 结合 (seedColor, isDark, pureDark) 静态缓存避免每个叶节点 build 重复运行 ColorScheme.fromSeed。
    final bool isDark = Theme.brightnessOf(context) == Brightness.dark;
    final config = context.read<IndexModel>().userConfig;
    final Color seedColor =
      (
        config.isSelectedCustomColor == true &&
        config.customColor != null
      ) ?
      config.customColor! :
      (config.currentThemeColor ?? AppThemeColor.ruby).color;
    final bool pureDark = isDark && config.isPureDarkMode == true;

    final cacheKey = (seedColor.toARGB32(), isDark, pureDark);
    final cached = _paletteCache[cacheKey];
    if (cached != null) return cached;

    if (_paletteCache.length >= 16) {
      _paletteCache.clear();
    }

    final palette = _buildPalette(
      seedColor: seedColor,
      isDark: isDark,
      pureDark: pureDark,
    );
    _paletteCache[cacheKey] = palette;
    return palette;
  }

  static AppSurfacePalette _buildPalette({
    required Color seedColor,
    required bool isDark,
    required bool pureDark,
  }) {
    final ColorScheme seedColorScheme = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: isDark ? Brightness.dark : Brightness.light,
    );

    final (Color accent, Color resolvedSoft) = resolveAccentPair(
      seedColor: seedColor,
      isDark: isDark,
      surface: seedColorScheme.surface,
    );

    final machaColors = resolvePresetColors(AppThemeColor.macha, isDark: isDark);
    final rubyColors = resolvePresetColors(AppThemeColor.ruby, isDark: isDark);
    final seaColors = resolvePresetColors(AppThemeColor.sea, isDark: isDark);

    // 1 级背景色（页底与内嵌卡片）：对齐设置页主题染色深度，浅色基于 M3 secondaryContainer 柔和着染
    final Color canvas =
      isDark ?
      (
        pureDark ?
        const Color(0xFF000000) :
        Color.lerp(seedColorScheme.surface, accent, 0.09)!
      ) :
      Color.lerp(seedColorScheme.surface, seedColorScheme.secondaryContainer, 0.38)!;

    // 浮层主容器：略亮于 1 级背景，保持干净通透的卡片层次
    final Color surface =
      isDark ?
      (
        pureDark ?
        Color.lerp(const Color(0xFF101114), accent, 0.06)! :
        Color.lerp(seedColorScheme.surfaceContainer, accent, 0.11)!
      ) :
      Color.lerp(Colors.white, seedColorScheme.surface, 0.55)!;

    final Color cardSurface =
      isDark ?
      (
        pureDark ?
        Color.lerp(const Color(0xFF16181D), accent, 0.08)! :
        Color.lerp(seedColorScheme.surfaceContainerHigh, accent, 0.12)!
      ) :
      Color.lerp(Colors.white, seedColorScheme.surface, 0.55)!;

    // 2 级区块（热番轮换卡与中性轨道）：随 1 级背景略微加深，3 级语义柔色保持原有深度不继续加重
    final Color hotCardSurface =
      isDark ?
      (
        pureDark ?
        Color.lerp(const Color(0xFF1A1D24), accent, 0.10)! :
        Color.lerp(seedColorScheme.surfaceContainerHighest, accent, 0.14)!
      ) :
      Color.lerp(seedColorScheme.surface, seedColorScheme.secondaryContainer, 0.50)!;

    final Color subtle =
      isDark ?
      Color.lerp(seedColorScheme.surfaceContainerHighest, accent, 0.16)! :
      Color.lerp(seedColorScheme.surface, seedColorScheme.secondaryContainer, 0.62)!;

    final Color border =
      isDark ?
      Color.lerp(seedColorScheme.outlineVariant, accent, 0.22)! :
      Color.lerp(seedColorScheme.outlineVariant, seedColorScheme.surface, 0.35)!;

    final Color accentSoft =
      isDark ?
      Color.lerp(surface, accent, 0.24)! :
      Color.lerp(resolvedSoft, accent, 0.05)!;

    final Color textPrimary =
      isDark ?
      Color.lerp(const Color(0xFFF3F4F8), accent, 0.04)! :
      Color.lerp(const Color(0xFF181A1F), accent, 0.06)!;

    final Color textSecondary =
      isDark ?
      Color.lerp(const Color(0xFFA2A8B6), accent, 0.08)! :
      Color.lerp(const Color(0xFF616670), accent, 0.09)!;

    final Color textTertiary =
      isDark ?
      Color.lerp(const Color(0xFF727887), accent, 0.08)! :
      Color.lerp(const Color(0xFF8C919C), accent, 0.09)!;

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
      machaSoft: machaColors.backgroundColor,
      machaFg: machaColors.foregroundColor,
      rubySoft: rubyColors.backgroundColor,
      rubyFg: rubyColors.foregroundColor,
      seaSoft: seaColors.backgroundColor,
      seaFg: seaColors.foregroundColor,
      amberSoft: isDark ? const Color(0xFF362A14) : const Color(0xFFFEF3C7),
      amberFg: isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309),
      onAccent: isDark ? const Color(0xFF0E1924) : Colors.white,
      danger: isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
      dockBg:
        isDark ?
        surface.withValues(alpha: 0.82) :
        Color.lerp(Colors.white, seedColorScheme.surface, 0.65)!.withValues(alpha: 0.90),
      dockBorder:
        isDark ?
        Color.lerp(border, accent, 0.25)!.withValues(alpha: 0.82) :
        Color.lerp(border, accent, 0.16)!.withValues(alpha: 0.92),
      pinnedHeaderBg:
        isDark ?
        Color.lerp(canvas, accent, 0.05)!.withValues(alpha: 0.58) :
        Color.lerp(surface, canvas, 0.45)!.withValues(alpha: 0.82),
      buttonShadow:
        isDark ?
        const [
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
        ] :
        const [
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
      cardShadow:
        isDark ?
        const [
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
        ] :
        const [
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
      sectionShadow:
        isDark ?
        const [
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
        ] :
        const [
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
      dockShadow:
        isDark ?
        const [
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
        ] :
        const [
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

  static (Color, Color) resolveAccentPair({
    required Color seedColor,
    required bool isDark,
    required Color surface,
  }) {
    for (final preset in AppThemeColor.values) {
      if (seedColor == preset.color) {
        final pair = resolvePresetColors(preset, isDark: isDark);
        return (pair.foregroundColor, pair.backgroundColor);
      }
    }

    final hsl = HSLColor.fromColor(seedColor);
    final double tunedSaturation = max(0.45, hsl.saturation.clamp(0.0, 0.85));
    final Color accent = hsl
      .withSaturation(tunedSaturation)
      .withLightness(isDark ? hsl.lightness.clamp(0.68, 0.80) : hsl.lightness.clamp(0.36, 0.48))
      .toColor();
    final Color soft =
      isDark ?
      Color.lerp(surface, accent, 0.22)! :
      hsl.withSaturation(min(0.75, tunedSaturation)).withLightness(0.94).toColor();

    return (accent, soft);
  }
}

/// 轻量毛玻璃吸顶容器（用于 SliverPinnedHeader，滚动时保留半透明通透感与底部分割线）。
class const PinnedFrostedHeader({
  super.key,
  required final Widget child,
  final EdgeInsetsGeometry? padding,
  final bool showBottomBorder = true,
}) extends StatelessWidget {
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
            border:
              showBottomBorder ?
              Border(
                bottom: BorderSide(
                  color: palette.border.withValues(alpha: 0.65),
                ),
              ) :
              null,
          ),
          child: padding != null ? Padding(padding: padding!, child: child) : child,
        ),
      ),
    );
  }
}

/// 通用区块容器卡片，可选微投影以增强界面层次。
class const AppSurfaceCard({
  super.key,
  required final Widget child,
  final EdgeInsetsGeometry padding = Padding12,
  final double radius = 16,
  final Color? color,
  final Color? borderColor,
  final bool elevated = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: color ?? palette.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? palette.border),
        boxShadow: elevated ? palette.sectionShadow : null,
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}
