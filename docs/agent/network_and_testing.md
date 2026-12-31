# Network, Mirror/Proxy & Verification Guide

> 仅在排查网络、镜像、代理、图片加载或执行测试与运行验证时查阅本指南。

## 1. API 客户端、镜像站与代理配置

- **HTTP 客户端**：[lib/internal/request_client.dart](../../lib/internal/request_client.dart)（基于 `Dio` 的 `HttpApiClient`，维护 `BangumiAPIUrls` / `BangumiWebUrls` / `browserHeader` / `currentProxyAddress`）。
- **镜像站域名切换**：[lib/internal/bangumi_mirror.dart](../../lib/internal/bangumi_mirror.dart)（`BangumiHostConfig` 统一接管主站、镜像站与自定义域名）。
- **代理地址保留约束**：启用镜像站模式时**不得清空或覆盖**用户已保存的 `currentProxyAddress`，确保切换回直连 + 代理或重启应用后代理输入框内容完整保留。
- **超时与弱网容忍**：Bangumi 官方源站与部分镜像在高峰期响应较慢（`calendar` 等接口可能超过 5s），网络超时配置需保留合理宽容度并做好错误回退与重试提示。

## 2. 图片加载与弹性缓存

- 统一图片加载器：[lib/widgets/fragments/cached_image_loader.dart](../../lib/widgets/fragments/cached_image_loader.dart)（底层使用 `cached_network_image` + `ProxyCacheManager`）。
- 代理/缓冲缓存管理器：[lib/internal/proxy_cache.dart](../../lib/internal/proxy_cache.dart)：
  - 通过 `ResilientImageFileService` 完整缓冲响应为 `HttpGetResponse` 后再落盘，并内置连接复位重试与 Bangumi 图床中转回退（`wsrv.nl` → WordPress），缓解镜像站或 CDN 流式传输中途触发 `Connection closed while receiving data` 异常；直连与代理模式使用独立的 `CacheManager` 实例隔离客户端生命周期。
  - 外链 `[img]` 图片受用户「外链图片也使用代理流量」开关控制（`judgeIsProxyMode(context)`）。

## 3. 登录与发帖交互约束（CF Turnstile）

- Bangumi 站点部分发帖/吐槽/登录链路涉及 Cloudflare Turnstile 人机校验（参见 [lib/widgets/dialogs/webview_verify_dialog.dart](../../lib/widgets/dialogs/webview_verify_dialog.dart) 与 [lib/catalogs/surf/bangumi_login_auth_page.dart](../../lib/catalogs/surf/bangumi_login_auth_page.dart)）。
- **设计约束**：因此不将「直接发吐槽」做成独立一级导航 Tab，而是收口在二级操作按钮（如时间线侧栏扁平 `发帖` 按钮、小组选定态 `在此发帖`、帖子详情 `回复本帖`）；未登录时对应按钮呈灰态禁用或提示。

## 4. 测试与运行验证工作流

每次代码改动完成后按以下顺序验证：

1. **静态分析**（必须 0 error / 0 warning）：
   ```powershell
   flutter analyze
   ```
2. **分模块增量测试（日常改动优先）与全量回归**：
   - 项目通过根目录 [dart_test.yaml](../../dart_test.yaml) 声明 8 个业务模块标签：`core` / `index` / `surf` / `subject` / `settings` / `network` / `auth` / `debug_ui`。
   - **自动增量测试**（根据当前 `git status` 变更自动映射单模块或跨多模块，并**仅编译命中标签的测试文件**，不浪费时间编译无关文件）：
     ```powershell
     dart run tool/test_modules.dart
     ```
   - **手动指定单模块 / 跨多模块**：
     ```powershell
     dart run tool/test_modules.dart settings
     dart run tool/test_modules.dart settings network auth
     # 或原生 flutter test 标签表达式：
     flutter test -t "settings || network"
     ```
   - 修改共享底层文件（如 `lib/main.dart`、`app_surface_palette.dart`、`const.dart`、`index_model.dart`、`lib/hive/`）时，脚本会自动升级为全量 `flutter test`；合并或发布前亦可执行全量 `flutter test`。
   - 新增测试文件时，单模块文件请在文件顶部声明 `@Tags(['<module>']) library;`；跨模块混合文件请在各 `test(..., tags: ['<module>'], ...)` / `testWidgets(..., tags: ['<module>'], ...)` 上标注（注意 `flutter_test` 的 `group()` 不支持 `tags:` 参数），运行器会自动扫描发现，无需手工维护测试列表。
3. **实时调试与热重载 / 热重启注意**：
   - **优先拉取运行期现场（Turn 0）**：若独立 VS Code MCP 在线且可直接读取 Debug Console / VM Service URI，优先直连其 `ws://...`（跳过 DTD）；若仅挂载 `flutter_dart-mcp-server`，先执行 `dtd(listDtdUris)` → 匹配 `banguLite` 工作区的最新 VS Code 实例 `dtd(connect)`，再调用 `get_runtime_errors` / `widget_inspector` / `vm_service`。
   - **进程内无感 UI 自动化（仅 `kDebugMode`，Windows / Android 通用）**：[lib/internal/debug_ui_automation.dart](../../lib/internal/debug_ui_automation.dart) 注册了以下 VM Service 扩展（先用 `vm_service(callMethod, method: "getVM")` 获取 `isolateId` 后调用），全部在 Flutter 进程内部注入事件，不抢焦点、不占物理鼠标：
     - `ext.banguLite.routes`：返回当前 `Navigator` 完整路由栈（`index` / `name` / `routeType` / `isCurrent`），1 秒定位重复入栈或弹窗状态。
     - `ext.banguLite.viewport`：返回逻辑视口宽高、`devicePixelRatio` 与安全区内边距。
     - `ext.banguLite.setViewport`（仅 Windows Debug，无焦点无第三方依赖）：参数 `preset` 支持 `"portrait"`（Penpot 移动端 `390×844`）与 `"landscape"` / `"reset"`（保持或恢复默认桌面窗口尺寸），也支持自定义逻辑 `width` & `height`；自动等待布局稳定后返回最新 `viewport`。
     - `ext.banguLite.findTargets`（参数：`query?`、`limit?`）：返回当前路由栈 + 视口 + 经 `hitTestInView` 过滤后的可见可点目标（覆盖 `text`/BBCode 局部 `TextSpan`、`tooltip`、`semantics`、`toggle` 开关与值、`input` 输入框与焦点/hint，以及无文字纯交互组件如头像/菜单按钮的组件名与中心坐标）。
     - `ext.banguLite.tap`（参数：`x` & `y` 或 `query` & `index?`，可选 `holdMs` 默认 `40`，长按可传 `650`）：合成触控点击/长按。
     - `ext.banguLite.drag`（参数：`fromX`、`fromY`、`toX`、`toY`，可选 `steps`、`durationMs`）：合成滑动/列表滚动。
     - `ext.banguLite.enterText`（参数：`text`，可选 `query`/`x`&`y` 自动先聚焦，可选 `submit: "true"` 触发提交）：直接向聚焦的 `EditableText` 写入文本。
   - 普通 UI/方法体改动可用 `hot_reload`。
   - 一旦重命名 `State` 类、修改 `initState` / 顶层常量或调整 Provider 结构，必须执行 **`hot_restart`**（否则易触发旧 `State` 字段查找失败），并再次调用 `get_runtime_errors` 确认零新增异常。
