# BanguLite Agent Guide

> **BanguLite** — Lite Flutter client for Bangumi (`sdk >= 3.13.0 < 4.0.0`, Windows / Android).
> 本文件仅保留全局硬约束与目录/文档路由表（Lazy Import）；**按当前任务按需查阅对应专题文档，勿全量预读。**

## 1. 全局硬约束（Always-On）

- **Dart 3.13 主构造函数**：新增或拆分 Widget / 数据类 / Enum 优先使用主构造函数精简写法（`class const Foo({super.key, required final ...}) extends StatelessWidget`、`enum Bar(final String label)`）。
- **三目表达式格式**：跨行三目统一将 `?` 与 `:` 置于行尾；多条件先用括号包裹再接 `?`。
- **组件拆分与命名**：复杂区块独立为具名 Widget 类（如 `*Portrait` / `*Landscape`），放置于 `widgets/components/` 或 `widgets/fragments/`，避免在单文件堆砌 `_build*` 辅助方法；建设中的组件/类无需为防撞名而加无意义前导 `_`。命名力求直白准确，避免 `Tone`、`Hero`、`Rail`、`Cluster`、`Strip`、`Muted` 等高信息熵抽象词。
- **UI 几何与字重底线**：
  - `6px` 步进网格：`>= 6` 且 `< 100` 的间距、内边距、圆角、图标与控件尺寸对齐 `6 / 12 / 18 / 24 / 30 / 36 / 42 / 48 / 54`，优先复用 `const.dart` 的 `Padding*` 与 `AppFontSize`。
  - 中文字体三档约束：标题、昵称、胶囊、按钮统一使用 **Regular**，通过字号与色彩建立层次；**Bold** 仅用于评分、排名、统计数字与选中态。
  - 色彩统一取自 `AppSurfacePalette.of(context)`，禁止散落硬编码主题色。
- **工程与环境安全**：
  - 忽略 `lib/backup/*.rar` 历史归档包；未明确要求时勿改动或提交工作区已有无关脏文件。
  - 当前开发机为 Windows PowerShell 5.1（勿用 `&&` / `||` 或 bash 参数）。
  - **调试连接规范**：当 VS Code MCP 在线时，不要使用 DTD（`dtd`），直接连接正在运行的 Dart Debug WebSocket 服务器（VM Service `ws://...`）进行热重载与调试。

## 2. 目录指示牌（Where Things Live）

| 路径 | 职责与内容 |
| :--- | :--- |
| `lib/main.dart` | 应用入口、Hive / 镜像 / 代理初始化、顶层 `MultiProvider` 与主题注入 |
| `lib/catalogs/index/` | 主页标签页：放送表（`bangumi_calendar_page`）、筛选（`sort`）、收藏（`star`）、设置 |
| `lib/catalogs/surf/` | Bangumi 广场与互动：时间线、小组、热点话题、独立吐槽页、登录、通知、发帖 |
| `lib/catalogs/subject/` | 条目详情、章节讨论、通用帖子详情（`bangumi_general_content_page`）、日志/评论 |
| `lib/widgets/components/` | 页面级/模块级复用区块与 `AppSurfacePalette`、`PinnedFrostedHeader`、`AppSurfaceCard` |
| `lib/widgets/fragments/` | 原子/条目级 UI 片段（头像、评论楼层 `ep_comment_tile`、贴条、时间线 Tile、动效） |
| `lib/widgets/dialogs/` | 弹窗与底部弹层（用户信息弹窗 `user_information_dialog`、选季、收藏、验证等） |
| `lib/widgets/views/` | 通用视图容器（网格/列表视图、评论缓存视图、表情/样式选择视图） |
| `lib/models/providers/` | `Provider` / `ChangeNotifier` 状态模型（`IndexModel`, `AccountModel`, `CalendarModel` 等） |
| `lib/models/informations/` | API 与本地数据实体（`subjects/`、`surf/`、`local/`） |
| `lib/internal/` | 网络客户端、镜像与代理缓存、BBCode 标签、路由分发、事件总线、`bangumi_define/`、`utils/` |
| `lib/hive/` | `hive_ce` 本地配置模型与代码生成适配器（`*.g.dart`） |
| `lib/routes/` & `lib/bangu_lite_routes.dart` | `ff_annotation_route` 路由配置与生成表 |
| `lib/delegates/` | 搜索委托与收藏排序策略 |
| `test/` | 单元测试与 Widget 布局回归测试 |

## 3. 按需加载专题文档（Lazy Imports）

| 当任务涉及以下领域时 | 先读取对应文档 |
| :--- | :--- |
| Dart 3.13 语法、三目/排版风格、Widget 拆分与命名 | [docs/agent/coding_style.md](docs/agent/coding_style.md) |
| 新 UI 页面、配色层级、6px 网格、字号字重、响应式双栏 | [docs/agent/ui_design_system.md](docs/agent/ui_design_system.md) |
| Provider 状态流、Hive 持久化、深链/路由、BBCode 渲染 | [docs/agent/architecture_and_data.md](docs/agent/architecture_and_data.md) |
| Dio/镜像/代理/图片缓存、CF Turnstile 限制、测试与热重载 | [docs/agent/network_and_testing.md](docs/agent/network_and_testing.md) |

## 4. 常用验证命令

```powershell
flutter analyze
flutter test
dart run build_runner build --delete-conflicting-outputs
```
