import 'dart:io';

/// BanguLite 分模块测试运行器（零外部依赖，跨平台支持 Windows / Linux / macOS）。
///
/// 用法示例：
/// - `dart run tool/test_modules.dart`                  根据当前 git 变更自动推断受影响模块并只编译命中测试文件
/// - `dart run tool/test_modules.dart settings`         仅运行 settings 模块测试
/// - `dart run tool/test_modules.dart settings network` 跨模块运行 settings || network 联合测试
/// - `dart run tool/test_modules.dart --base HEAD~1`    按相对某次 commit 的变更推断模块
/// - `dart run tool/test_modules.dart --list`           查看模块与测试文件映射
/// - `dart run tool/test_modules.dart --dry-run`        仅打印命中的模块与命令，不实际执行
const List<String> kAllModules = [
  'core',
  'index',
  'surf',
  'subject',
  'settings',
  'network',
  'auth',
  'debug_ui',
];

const Set<String> kFullSuiteTriggerPaths = {
  'pubspec.yaml',
  'dart_test.yaml',
  'lib/main.dart',
  'lib/bangu_lite_routes.dart',
  'lib/internal/utils/const.dart',
  'lib/models/providers/index_model.dart',
  'lib/widgets/components/app_surface_palette.dart',
};

const List<String> kFullSuiteTriggerPrefixes = [
  'lib/hive/',
  'lib/routes/',
];

final RegExp kTagTokenRegExp = RegExp(
  r"(?:@Tags|tags\s*:)\s*\(\s*\[([^\]]+)\]\s*\)|tags\s*:\s*\[([^\]]+)\]",
);
final RegExp kQuotedStringRegExp = RegExp(r'''['"]([a-zA-Z0-9_]+)['"]''');

/// 将单个项目相对路径映射到受影响的测试模块标签集合（返回 `{'all'}` 表示需跑全量）。
Set<String> resolveModulesForPath(String rawPath) {
  final String path = rawPath.replaceAll('\\', '/').trim();
  if (path.isEmpty) return const {};

  // 纯文档、设计稿、CI 配置等不影响 Dart 测试
  if (
    path.startsWith('docs/') ||
    path.startsWith('.github/') ||
    path.endsWith('.md') ||
    path == '.gitignore'
  ) {
    return const {};
  }

  if (
    kFullSuiteTriggerPaths.contains(path) ||
    kFullSuiteTriggerPrefixes.any(path.startsWith)
  ) {
    return const {'all'};
  }

  // 测试文件自身改动：直接解析其文件内声明的标签
  if (path.startsWith('test/') && path.endsWith('_test.dart')) {
    final File file = File(path);
    if (file.existsSync()) {
      final Set<String> fileTags = extractTagsFromFile(file);
      return fileTags.isNotEmpty ? fileTags : const {'all'};
    }
    return const {};
  }

  // 平台特定桥接（iOS 相册 / 跨平台深链）
  if (path == 'lib/internal/platforms/ios_photos.dart') {
    return const {'core', 'surf'};
  }

  if (path == 'lib/internal/platforms/register_windows_applink.dart') {
    return const {'core', 'auth'};
  }

  // 贴纸弹层（被评论与时间线贴条复用）
  if (path == 'lib/widgets/components/sticker_select_overlay.dart') {
    return const {'subject', 'surf'};
  }

  // 调试自动化与窗口缩放器
  if (
    path == 'lib/internal/debug_ui_automation.dart' ||
    path == 'lib/internal/platforms/debug_window_resizer.dart'
  ) {
    return const {'debug_ui'};
  }

  // 公共页头（被设置、网络、关于、消息通知共用）
  if (path == 'lib/widgets/components/lite_page_header.dart') {
    return const {'settings', 'network', 'surf'};
  }

  // 设置与关于页
  if (
    path == 'lib/catalogs/index/settings_page.dart' ||
    path == 'lib/catalogs/about_page.dart' ||
    path == 'lib/widgets/components/settings_tiles.dart' ||
    path == 'lib/widgets/components/color_palette.dart' ||
    path == 'lib/widgets/dialogs/new_update_dialog.dart'
  ) {
    return const {'settings'};
  }

  // 网络配置页（同时涉及设置与网络）
  if (
    path == 'lib/catalogs/network_config_page.dart' ||
    path == 'lib/widgets/components/network_config_panels.dart'
  ) {
    return const {'settings', 'network'};
  }

  // 认证与 WebView 验证弹窗
  if (
    path == 'lib/catalogs/surf/bangumi_login_auth_page.dart' ||
    path == 'lib/widgets/dialogs/webview_verify_dialog.dart' ||
    path == 'lib/models/providers/webview_model.dart'
  ) {
    return const {'auth', 'network'};
  }

  if (path == 'lib/models/providers/account_model.dart') {
    return const {'auth', 'surf', 'network'};
  }

  // 镜像、代理、请求客户端、缓存、测速
  if (
    path == 'lib/internal/bangumi_mirror.dart' ||
    path == 'lib/internal/proxy_cache.dart' ||
    path == 'lib/internal/request_client.dart' ||
    path == 'lib/internal/services/network_latency_service.dart' ||
    path == 'lib/widgets/dialogs/network_setup_guide_dialog.dart'
  ) {
    return const {'network', 'index', 'auth'};
  }

  // 主页、放送表、筛选、收藏、历史
  if (
    path.startsWith('lib/catalogs/index/') ||
    path.startsWith('lib/delegates/') ||
    path == 'lib/catalogs/history_page.dart' ||
    path == 'lib/models/providers/calendar_model.dart' ||
    path == 'lib/models/providers/history_model.dart' ||
    path == 'lib/internal/search_handler.dart' ||
    path == 'lib/internal/services/star_sync_service.dart' ||
    path == 'lib/widgets/components/index_navigation.dart' ||
    path == 'lib/widgets/components/search_filter.dart' ||
    path == 'lib/widgets/components/history_page_panels.dart' ||
    path == 'lib/widgets/views/index_shell.dart' ||
    path.startsWith('lib/models/informations/local/')
  ) {
    return const {'index'};
  }

  // 广场、时间线、小组、热点、通知、用户弹窗
  if (
    path.startsWith('lib/catalogs/surf/') ||
    path == 'lib/models/providers/timeline_flow_model.dart' ||
    path == 'lib/models/providers/groups_model.dart' ||
    path == 'lib/models/providers/user_model.dart' ||
    path == 'lib/widgets/components/social_hub_scaffold.dart' ||
    path == 'lib/widgets/components/notifications_panels.dart' ||
    path == 'lib/widgets/components/user_information_panels.dart' ||
    path == 'lib/widgets/dialogs/user_information_dialog.dart' ||
    path == 'lib/widgets/fragments/bangumi_timeline_tile.dart' ||
    path == 'lib/widgets/fragments/bangumi_user_avatar.dart' ||
    path.startsWith('lib/models/informations/surf/')
  ) {
    return const {'surf'};
  }

  // 条目详情、章节、通用帖子、评论与贴条
  if (
    path.startsWith('lib/catalogs/subject/') ||
    path == 'lib/models/providers/bangumi_model.dart' ||
    path == 'lib/models/providers/ep_model.dart' ||
    path == 'lib/models/providers/comment_model.dart' ||
    path == 'lib/models/providers/topic_model.dart' ||
    path == 'lib/models/providers/review_model.dart' ||
    path.startsWith('lib/widgets/components/bangumi_detail_') ||
    path.startsWith('lib/widgets/components/bangumi_general_content_') ||
    path.startsWith('lib/widgets/components/general_content_') ||
    path == 'lib/widgets/fragments/ep_comment_tile.dart' ||
    path == 'lib/widgets/fragments/comment_filter.dart' ||
    path == 'lib/widgets/fragments/comment_reaction.dart' ||
    path == 'lib/widgets/fragments/star_button.dart' ||
    path.startsWith('lib/models/informations/subjects/')
  ) {
    return const {'subject'};
  }

  // BBCode、RefreshIndicator、SnackBar、EventBus、工具类等共享基础设施
  if (
    path == 'lib/internal/custom_bbcode_tag.dart' ||
    path == 'lib/widgets/components/custom_bbcode_text.dart' ||
    path == 'lib/widgets/fragments/bbcode_displays.dart'
  ) {
    return const {'core', 'subject'};
  }

  if (path == 'lib/widgets/fragments/refresh_indicator.dart') {
    return const {'surf', 'index'};
  }

  if (
    path == 'lib/internal/event_bus.dart' ||
    path == 'lib/internal/bus_register_method.dart' ||
    path == 'lib/widgets/fragments/request_snack_bar.dart' ||
    path.startsWith('lib/models/state/') ||
    path.startsWith('lib/internal/utils/') ||
    path.startsWith('lib/internal/bangumi_define/') ||
    path.startsWith('lib/internal/services/')
  ) {
    return const {'core'};
  }

  // 其他未显式归类的 lib/ 文件保守回退到 core + 对应粗粒度模块或全量
  if (path.startsWith('lib/')) {
    return const {'all'};
  }

  return const {};
}

Set<String> extractTagsFromFile(File file) {
  final String content = file.readAsStringSync();
  final Set<String> tags = {};

  for (final match in kTagTokenRegExp.allMatches(content)) {
    final String? listBody = match.group(1) ?? match.group(2);
    if (listBody == null) continue;

    for (final tokenMatch in kQuotedStringRegExp.allMatches(listBody)) {
      final String tag = tokenMatch.group(1)!;
      if (kAllModules.contains(tag)) {
        tags.add(tag);
      }
    }
  }

  return tags;
}

Map<String, Set<String>> scanTestFileTags() {
  final Directory testDir = Directory('test');
  if (!testDir.existsSync()) return const {};

  final Map<String, Set<String>> map = {};
  final List<File> testFiles = testDir
    .listSync(recursive: true)
    .whereType<File>()
    .where((file) => file.path.endsWith('_test.dart'))
    .toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  for (final file in testFiles) {
    final String normalizedPath = file.path.replaceAll('\\', '/');
    map[normalizedPath] = extractTagsFromFile(file);
  }

  return map;
}

List<String> readGitChangedPaths({String? baseRef}) {
  final Set<String> paths = {};

  if (baseRef != null && baseRef.isNotEmpty) {
    final result = Process.runSync(
      'git',
      ['diff', '--name-only', baseRef],
      runInShell: Platform.isWindows,
    );
    if (result.exitCode == 0) {
      for (final line in result.stdout.toString().split(RegExp(r'\r?\n'))) {
        final String trimmed = line.trim();
        if (trimmed.isNotEmpty) paths.add(trimmed);
      }
    }
    return paths.toList()..sort();
  }

  final statusResult = Process.runSync(
    'git',
    ['status', '--porcelain'],
    runInShell: Platform.isWindows,
  );
  if (statusResult.exitCode == 0) {
    for (final line in statusResult.stdout.toString().split(RegExp(r'\r?\n'))) {
      if (line.length < 4) continue;
      String rawPath = line.substring(3).trim();
      final int renameArrow = rawPath.indexOf(' -> ');
      if (renameArrow != -1) {
        rawPath = rawPath.substring(renameArrow + 4).trim();
      }
      if (rawPath.startsWith('"') && rawPath.endsWith('"') && rawPath.length >= 2) {
        rawPath = rawPath.substring(1, rawPath.length - 1);
      }
      if (rawPath.isNotEmpty) paths.add(rawPath);
    }
  }

  return paths.toList()..sort();
}

void printUsage() {
  stdout.writeln('''
BanguLite 分模块测试运行器

用法:
  dart run tool/test_modules.dart [modules...] [options] [-- <extra flutter test args>]

可用模块标签:
  ${kAllModules.join(', ')}, all

选项:
  --list          列出每个模块命中的测试文件
  --dry-run       仅打印最终执行的 flutter test 命令，不实际运行
  --base <ref>    按 `git diff --name-only <ref>` 推断受影响模块（默认检查当前工作区变更）
  -h, --help      显示帮助
''');
}

Future<void> main(List<String> args) async {
  bool listOnly = false;
  bool dryRun = false;
  String? baseRef;
  final List<String> requestedModules = [];
  final List<String> extraFlutterArgs = [];

  bool passthrough = false;
  for (int i = 0; i < args.length; i++) {
    final String arg = args[i];
    if (passthrough) {
      extraFlutterArgs.add(arg);
      continue;
    }

    if (arg == '--') {
      passthrough = true;
    } else if (arg == '-h' || arg == '--help') {
      printUsage();
      return;
    } else if (arg == '--list') {
      listOnly = true;
    } else if (arg == '--dry-run') {
      dryRun = true;
    } else if (arg == '--base' && i + 1 < args.length) {
      baseRef = args[++i];
    } else if (arg.startsWith('--base=')) {
      baseRef = arg.substring('--base='.length);
    } else if (arg.startsWith('-')) {
      stderr.writeln('未知选项: $arg');
      exitCode = 2;
      return;
    } else {
      requestedModules.add(arg.trim().toLowerCase());
    }
  }

  final Map<String, Set<String>> testFileTags = scanTestFileTags();

  if (listOnly) {
    stdout.writeln('模块 → 测试文件映射:');
    for (final module in kAllModules) {
      final List<String> files = testFileTags.entries
        .where((entry) => entry.value.contains(module))
        .map((entry) => entry.key)
        .toList();
      stdout.writeln('  [$module] (${files.length} files):');
      for (final file in files) {
        stdout.writeln('    - $file');
      }
    }
    return;
  }

  final Set<String> selectedModules = {};
  bool runFullSuite = false;

  if (requestedModules.isNotEmpty) {
    for (final module in requestedModules) {
      if (module == 'all') {
        runFullSuite = true;
        break;
      }
      if (!kAllModules.contains(module)) {
        stderr.writeln('未知模块标签: "$module"。可选值: ${kAllModules.join(', ')}, all');
        exitCode = 2;
        return;
      }
      selectedModules.add(module);
    }
  } else {
    final List<String> changedPaths = readGitChangedPaths(baseRef: baseRef);
    if (changedPaths.isEmpty) {
      stdout.writeln('未检测到 Git 变更文件，跳过测试（如需全量测试请运行 `flutter test` 或指定模块名）。');
      return;
    }

    stdout.writeln('检测到 ${changedPaths.length} 个变更文件:');
    for (final path in changedPaths) {
      final Set<String> mapped = resolveModulesForPath(path);
      stdout.writeln('  - $path => ${mapped.isEmpty ? "(无测试映射)" : mapped.join(", ")}');
      if (mapped.contains('all')) {
        runFullSuite = true;
      } else {
        selectedModules.addAll(mapped);
      }
    }

    if (!runFullSuite && selectedModules.isEmpty) {
      stdout.writeln('变更仅涉及文档/非代码文件，无需运行 Dart 测试。');
      return;
    }
  }

  final List<String> flutterArgs = ['test'];

  if (runFullSuite) {
    stdout.writeln('命中核心共享文件或显式指定 all，执行全量测试: flutter test');
  } else {
    final List<String> orderedModules =
      kAllModules.where(selectedModules.contains).toList(growable: false);
    final String tagExpression = orderedModules.join(' || ');
    final List<String> matchedFiles = testFileTags.entries
      .where((entry) => entry.value.any(selectedModules.contains))
      .map((entry) => entry.key)
      .toList(growable: false);

    if (matchedFiles.isEmpty) {
      stderr.writeln('未找到包含标签 [$tagExpression] 的测试文件。');
      exitCode = 1;
      return;
    }

    stdout.writeln('命中模块: [${orderedModules.join(', ')}] → 编译 ${matchedFiles.length}/${testFileTags.length} 个测试文件');
    flutterArgs.addAll(['-t', tagExpression, ...matchedFiles]);
  }

  flutterArgs.addAll(extraFlutterArgs);
  stdout.writeln('> flutter ${flutterArgs.map((arg) => arg.contains(' ') ? '"$arg"' : arg).join(' ')}');

  if (dryRun) return;

  final Process process = await Process.start(
    'flutter',
    flutterArgs,
    runInShell: Platform.isWindows,
    mode: ProcessStartMode.inheritStdio,
  );
  exitCode = await process.exitCode;
}
