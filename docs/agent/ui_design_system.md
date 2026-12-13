# UI Design System Guide (Lite UI)

> 仅在设计、新建或改造界面组件时查阅本指南。核心实现位于 [lib/widgets/components/app_surface_palette.dart](../../lib/widgets/components/app_surface_palette.dart)。

## 1. 色彩与表面深度层级（AppSurfacePalette）

所有页面通过 `AppSurfacePalette.of(context)` 获取主题色板，自动适配浅色、深色、纯黑深色与主题预设（`AppThemeColor.sea / macha / ruby / ice` 及自定义色）：

| 层级 | Token | 用途 |
| :--- | :--- | :--- |
| 1 级画布底 | `palette.canvas` | 页面背景（与设置页染色深度对齐） |
| 浮层主容器 | `palette.surface` / `palette.cardSurface` | 主体区块卡片、顶栏、不透明弹窗（配合 `border` + `sectionShadow` / `cardShadow`） |
| 轻柔内嵌面 | `palette.postInset` | 比 `canvas` 更淡的柔和内嵌面：帖子入口 Tile、楼中楼容器、用户弹窗统计条与动态流 |
| 次级控件底 | `palette.subtle` / `palette.hotCardSurface` | 计数徽章、禁用态底色、热番轮换卡、模式切换轨道 |
| 语义柔色对 | `accentSoft/accent`、`machaSoft/machaFg`、`seaSoft/seaFg`、`rubySoft/rubyFg`、`amberSoft/amberFg` | 状态标签、分类徽章、评分与提醒区分 |
| 可读主题文字 | `palette.resolveReadableColor(overrideColor)` | 作者昵称、`@ID`、签名、楼层号与时间戳统一带主题色调 |

- 弹窗（如 `UserInformationDialog`）必须使用**不透明** `palette.surface` 卡片防止透字；非模态用户卡片不放置冗余右上角关闭按钮。

## 2. 排版与三档字重纪律

大多数中文字体在实际渲染中仅区分 **细 / 常规 / 粗** 三档，`w500` / `w600` / `w700` 在界面中容易挤成一团粗体。因此：

- **默认使用 Regular（不设 `fontWeight`）**：页面标题、区块吸顶标题、帖子标题、作者昵称、胶囊标签、按钮文字、筛选说明全部用常规体，依靠 `AppFontSize`（`s12` ~ `s18`）与色彩主次建立层次。
- **仅在以下场景使用 `FontWeight.bold`**：
  - 高辨识度数值读数：评分（`8.9`）、排名（`Rank #14`）、用户弹窗 5 列收藏统计数字、热点回复/排名徽章数字。
  - 当前激活的导航/筛选/菜单选中项。

## 3. 6px 几何步进规范

对 `>= 6` 且 `< 100` 的布局尺寸严格对齐 6 的倍数：

- **圆角**：小徽章 / 角色标签 / 方圆角 Home 键 `6`；嵌套卡片 / 操作按钮 / 筛选行 `12`；外层大卡片与胶囊按钮 `18`（不再使用 `999` 夸张圆角）。
- **图标**：微图标 `12`；常规行内与操作图标 `18`；顶栏无边框主操作图标 `24`（热区 `42×42`）。
- **头像**：用户与小组头像统一圆形（`BoxShape.circle` / `ClipOval`），常用尺寸 `30 / 36 / 42 / 48 / 54`，与方圆角图标按钮（`radius: 6`）形成形态区分。
- **评论楼层行**：`EpCommentTile` 头部行高 `minHeight: 54`、`48px` 头像、`s16` 昵称、`s13` `@ID`/签名/时间、`s15` `#floor`、`36×36` 无框 `⋮` 菜单、`s16` 正文。

## 4. 响应式布局与通用容器

- **通用基础组件**：
  - `PinnedFrostedHeader`：吸顶半透明毛玻璃栏（`IndexAppBar` 高度 `54`，`GeneralContentHeaderBar` 宽屏占满全宽、无外框左右图标、不放冗余类型标签与刷新按钮）。
  - `AppSurfaceCard`：统一圆角 + 描边 + 微投影容器；列表内部统一用 1px `SocialHubDivider` 分隔。
  - `SocialHubPrimaryButton`：宽度对齐侧栏的扁平主按钮（支持 `useDisabledStyle: !isLogined` 未登录灰态），取代顶栏发帖按钮。
- **典型断点**：
  - 主页内容居中与宽窄切换：`>= 600`（`indexHorizontalPadding`，宽屏最大内容宽 `kIndexMaxContentWidth = 1160`）。
  - 广场页（时间线 / 小组 / 热点）：`kSocialHubWideBreakpoint`，侧栏宽 `kSocialHubSidebarWidth`。
  - 帖子详情 / 独立吐槽页：`kGeneralContentLandscapeBreakpoint = 860`，桌面端左侧阅读流随窗口**流体自适应变宽**（边缘与栏间距 `18`），右侧固定 `kGeneralContentSidebarWidth = 316`（上为 `GeneralContentAuthorInformationCard`，下为 `GeneralContentFilterPanel` 或快捷回复面板）。
- **业务展示约定**：
  - 广场入口顺序统一为 **`时间线` → `小组` → `热点话题`**（`CalendarTopControlRow` 与 `SocialHubAppBar` 一致）。
  - 热点页 `热议番剧聚合` 仅展示条目且过滤 `< 2` 帖条目；小组页在页内切换小组不额外 `Navigator.push`，无头像字段时不渲染占位头像。
  - 用户弹窗 `最近动态` 使用 `Wrap` 实现「短内容单行、长内容自动换行」，链接无下划线。
