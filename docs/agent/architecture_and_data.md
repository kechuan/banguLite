# Architecture, State, Routing & Persistence Guide

> 仅在改动状态管理、本地存储、路由跳转或 BBCode 渲染时查阅本指南。

## 1. Provider 状态树

全局常驻 Provider 在 [lib/main.dart](../../lib/main.dart) 注入，页面级 Provider 按需在路由或页面内创建：

| Model | 路径 | 职责 |
| :--- | :--- | :--- |
| `IndexModel` | [lib/models/providers/index_model.dart](../../lib/models/providers/index_model.dart) | 用户配置 `AppConfig`、主题/字体缩放、草稿箱 `draftContent`、本地评论覆盖 `userCommentMap`、收藏同步 |
| `AccountModel` | [lib/models/providers/account_model.dart](../../lib/models/providers/account_model.dart) | 登录态 `isLogined()`、登录用户信息、发帖/回复/贴条/好友/拉黑操作 |
| `CalendarModel` | [lib/models/providers/calendar_model.dart](../../lib/models/providers/calendar_model.dart) | 放送表、季度番剧数据与加载状态 |
| `TimelineFlowModel` | [lib/models/providers/timeline_flow_model.dart](../../lib/models/providers/timeline_flow_model.dart) | 时间线/全站动态流分页与筛选状态 |
| `UserModel` | [lib/models/providers/user_model.dart](../../lib/models/providers/user_model.dart) | 用户信息与时间线动态缓存（含 `timelineChatsData`，独立吐槽页正文依赖该缓存） |
| `GroupsModel` | [lib/models/providers/groups_model.dart](../../lib/models/providers/groups_model.dart) | 小组列表与小组话题流 |
| `BangumiModel` / `EpModel` / `TopicModel` / `ReviewModel` / `CommentModel` | `lib/models/providers/` | 条目详情、章节、讨论帖、长评、吐槽的局部状态 |

- 局部订阅优先使用 `Selector` 并显式实现 `shouldRebuild`（或在 `AppSurfacePalette.of(context)` 依赖 `Theme.of(context)` 订阅主题变更），避免在嵌套 `builder` 中滥用 `context.select` 触发断言。

## 2. Hive CE 本地持久化

- 初始化与 Box 管理位于 [lib/internal/hive.dart](../../lib/internal/hive.dart)（`MyHive.init()`）。
- 配置模型定义于 [lib/hive/config_model.dart](../../lib/hive/config_model.dart)，适配器注册在 [lib/hive/hive_adapters.dart](../../lib/hive/hive_adapters.dart)。
- 修改 Hive 字段或新增持久化类后，必须运行代码生成并检查生成的 `*.g.dart`：
  ```powershell
  dart run build_runner build --delete-conflicting-outputs
  ```
- **不要破坏向后兼容**：新增 `AppConfig` 字段保持可空或提供默认值（`defaultAPPConfig()`），避免老版本本地缓存反序列化失败。

## 3. 路由与深链分发

- 页面路由通过 `ff_annotation_route_core` 的 `@FFRoute(name: ...)` 注解声明，路由常量集中在 [lib/bangu_lite_routes.dart](../../lib/bangu_lite_routes.dart)，自定义转场在 [lib/routes/bangu_lite_route.dart](../../lib/routes/bangu_lite_route.dart)。
- 站内 URL 与 AppLink 统一经过 [lib/internal/bus_register_method.dart](../../lib/internal/bus_register_method.dart) 的 `appRouteMethodListener` 解析分发：
  - 先经 `BangumiHostConfig.convertToActiveWebLink(link)` 归一化镜像/主站域名，再匹配 `subject / ep / subjectTopic / groupTopic / blog / group / user` 等路径。
  - 注意透传 `queryParameters` 中的上下文参数（例如 `sourceID`、`subjectID`、`selectedEp`）以及 `#post_<id>` 锚点 `referPostContentID`。

## 4. BBCode 与富文本渲染

- 封装入口：[lib/widgets/components/custom_bbcode_text.dart](../../lib/widgets/components/custom_bbcode_text.dart)（`AdapterBBCodeText` 与 `appDefaultBBStyleSheet`）。
- 自定义标签：[lib/internal/custom_bbcode_tag.dart](../../lib/internal/custom_bbcode_tag.dart)（`AdapterUrlTag`、`AdapterImgTag` 等）。
  - 注意：`AdapterUrlTag` 必须直接实现 `onTagStart` / `onTagEnd` 控制自定义样式（如 `underlineLinks: false`），不要直接透传给内置 `UrlTag` 导致自定义样式被绕过。
- 贴纸与外部图床链接需配合 `convertBangumiCommentSticker` 与 `allowedImageForwardLinks`（`const.dart`）处理。
