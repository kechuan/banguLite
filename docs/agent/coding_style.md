# Coding Style & Modularity Guide

> 仅在编写或重构 Dart / Flutter 代码时查阅本指南。

## 1. Dart 3.13+ 主构造函数写法

项目 `pubspec.yaml` 已要求 `sdk: ">=3.13.0 < 4.0.0"`，新增或拆分 Widget、数据类与 Enum 时统一使用精简主构造函数语法（参考 [lib/internal/utils/const.dart](../../lib/internal/utils/const.dart)）：

```dart
// Enum 主构造函数
enum StorageSize(
  final String suffix,
) {
  bytes("B"),
  kilobytes("KB"),
  megabytes("MB"),
  gigabytes("GB");
}

// StatelessWidget / StatefulWidget 主构造函数
class const GeneralContentAuthorInformationCard({
  super.key,
  required final UserInformation? authorUser,
  final Color? readableThemeColor,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) { ... }
}
```

- 遵守 [analysis_options.yaml](../../analysis_options.yaml) 启用的 `prefer_const_constructors`、`prefer_const_literals_to_create_immutables`、`prefer_const_declarations`。

## 2. 三目表达式书写风格

跨行三目表达式统一将 `?` 与 `:` 留在行尾，多条件用括号分行包裹，保持条件与两分支对齐：

```dart
// 单条件跨行
builder:
  Platform.isWindows ?
  (_, child) => ExcludeSemantics(child: child ?? const SizedBox.shrink()) :
  null,

// 多条件跨行
final Color seedColor =
  (
    config.isSelectedCustomColor == true &&
    config.customColor != null
  ) ?
  config.customColor! :
  (config.currentThemeColor ?? AppThemeColor.ruby).color;
```

避免把 `?` / `:` 缩进放在下一行行首的紧凑堆叠写法。

## 3. 组件拆分与命名规范

- **独立 Widget 类优先于 `_build*` 方法**：当某段 UI 超过简单包装或承担独立语义区块时，拆为顶层独立 `Widget` 类，避免在页面类内部堆积 `_buildHeader` / `_buildBody` / `_buildWideContent` / `_buildCompactContent`。
- **语义化、去抽象词命名**：不要使用泛化局部名（如 `buildWideContent`），也不要引入信息熵过高、指代含糊的抽象词（如 `Tone`、`Hero`、`Rail`、`Cluster`、`Strip`、`Muted`、`Accordion`、`Scope`、`Op`）或过度缩写（如 `bg`/`fg`）；优先用直白具体的业务与 Flutter 词汇替代（如 `Color`、`AuthorContent`、`Sidebar`、`Panel`、`Bar`、`Expandable`、`useDisabledStyle`、`backgroundColor`/`foregroundColor`）。参考：
  - `BangumiDetailIntro` → `IntroPortrait` / `IntroLandscape`（[lib/widgets/components/bangumi_detail_intro.dart](../../lib/widgets/components/bangumi_detail_intro.dart)）
  - `TimelineLandscape` / `TimelinePortrait`（[lib/catalogs/surf/bangumi_surf_timeline_page.dart](../../lib/catalogs/surf/bangumi_surf_timeline_page.dart)）
  - `GeneralContentLandscape` / `GeneralContentPortrait`（[lib/widgets/components/bangumi_general_content_panels.dart](../../lib/widgets/components/bangumi_general_content_panels.dart)）
- **避免滥用前导下划线 `_`**：下划线仅用于确实需要库内私有的内部实现细节；正在演进或具独立职责的 Widget / State / 辅助类直接公开具名，便于跨文件复用与单元测试。
- **文件落位**：
  - 跨页面或模块级复合面板 → `lib/widgets/components/`
  - 原子控件、列表条目、气泡、操作按钮 → `lib/widgets/fragments/`
  - 独立弹窗与底部表单 → `lib/widgets/dialogs/`
  - 仅在单文件内维护超长代码块时，及时将面板提取至对应的 `*_panels.dart`。

## 4. 常量复用与消除 Magic Number

- 优先使用 [lib/internal/utils/const.dart](../../lib/internal/utils/const.dart) 中的 `Padding6` / `Padding12` / `Padding16` / `Padding24`、`PaddingH*`、`PaddingV*`、`PaddingH*V*`。
- `>= 6` 且 `< 100` 的间距、内边距、圆角、头像与按钮尺寸统一落在 `6px` 步进网格上（`6, 12, 18, 24, 30, 36, 42, 48, 54`），不为了微调像素而引入 `34`、`38`、`14`、`10` 等零散数值（`< 6` 的极细微视觉对齐如 `2 / 3 / 4` 与 `>= 100` 的面板/视口宽度除外）。
- 字体大小统一使用 `AppFontSize.s12` ~ `AppFontSize.s18`（配合 `ScalableText` 支持全局字体缩放）。
