import 'dart:io';

import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/catalogs/test_page.dart';
import 'package:bangu_lite/internal/event_bus.dart';
import 'package:bangu_lite/internal/hive.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/color_palette.dart';
import 'package:bangu_lite/widgets/components/transition_container.dart';
import 'package:bangu_lite/widgets/dialogs/initial_image_storage_dialog.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:bangu_lite/widgets/fragments/unvisible_response.dart';
import 'package:docman/docman.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher_string.dart';

/// 设置页圆角分组容器，统一标题行与分割线列表。
class const SettingsSectionCard({
  super.key,
  required final IconData icon,
  required final String title,
  required final List<Widget> children,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Material(
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      color: getCurrentThemeColor(context).withValues(alpha: 0.2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: PaddingH16V12,
            child: Row(
              spacing: 12,
              children: [
                Icon(icon),
                ScalableText(
                  title,
                  style: TextStyle(color: Colors.grey.withValues(alpha: 0.8)),
                ),
              ],
            ),
          ),

          ListView.separated(
            physics: const NeverScrollableScrollPhysics(),
            shrinkWrap: true,
            itemCount: children.length,
            itemBuilder: (_, index) => children[index],
            separatorBuilder: (_, _) => const Divider(height: 1),
          ),
        ],
      ),
    );
  }
}

/// 设置项通用分段 Tab 选择器。
class const SettingsSegmentedTabBar({
  super.key,
  required final double maxWidth,
  required final Object tabKey,
  required final int initialIndex,
  required final List<String> labels,
  required final ValueChanged<int> onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Flexible(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxWidth,
          maxHeight: 60,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: Colors.grey.withValues(alpha: 0.2),
          ),
          child: DefaultTabController(
            key: ValueKey(tabKey),
            initialIndex: initialIndex,
            length: labels.length,
            child: TabBar(
              labelPadding: EdgeInsets.zero,
              onTap: onTap,
              dividerColor: Colors.transparent,
              indicatorSize: TabBarIndicatorSize.label,
              tabs: labels.map((label) => Center(child: Text(label))).toList(),
            ),
          ),
        ),
      ),
    );
  }
}

/// 80px 固定高度的布尔开关设置行。
class const SettingsSwitchTile({
  super.key,
  required final IconData icon,
  required final String title,
  required final bool? Function(IndexModel model) selector,
  required final void Function(IndexModel model, bool value) onChanged,
  final bool defaultValue = true,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final indexModel = context.read<IndexModel>();

    return SizedBox(
      height: 80,
      child: Center(
        child: Selector<IndexModel, bool?>(
          selector: (_, model) => selector(model),
          builder: (_, enabled, _) {
            return ListTile(
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    spacing: 12,
                    children: [
                      Icon(icon),
                      ScalableText(title),
                    ],
                  ),
                  Switch(
                    value: enabled ?? defaultValue,
                    onChanged: (value) => onChanged(indexModel, value),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 80px 固定高度的页面跳转设置行。
class const SettingsNavigationTile({
  super.key,
  required final IconData icon,
  required final String title,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 80,
      child: Center(
        child: ListTile(
          onTap: onTap,
          title: Row(
            spacing: 12,
            children: [
              Icon(icon),
              ScalableText(title, style: TextStyle(fontSize: AppFontSize.s16)),
            ],
          ),
        ),
      ),
    );
  }
}

class const FontSizeTile({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final indexModel = context.read<IndexModel>();

    return Selector<IndexModel, ScaleType>(
      selector: (_, model) => model.userConfig.fontScale ?? ScaleType.medium,
      builder: (_, fontScale, _) {
        return ListTile(
          title: Row(
            spacing: 12,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                spacing: 6,
                children: [
                  const Icon(Icons.text_fields),
                  ScalableText("文字大小", style: TextStyle(fontSize: AppFontSize.s16)),
                ],
              ),

              SettingsSegmentedTabBar(
                maxWidth: 50 * ScaleType.values.length.toDouble(),
                tabKey: fontScale,
                initialIndex: fontScale.index,
                labels: ScaleType.values.map((scale) => scale.sacleName).toList(),
                onTap: (value) => indexModel.updateFontSize(ScaleType.values[value]),
              ),
            ],
          ),
        );
      },
    );
  }
}

class const ColorThemeTile({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final indexModel = context.read<IndexModel>();

    return ListTile(
      title: Selector<IndexModel, (AppThemeColor?, bool, Color)>(
        selector: (_, model) => (
          model.userConfig.currentThemeColor,
          model.userConfig.isSelectedCustomColor == true,
          getCurrentThemeColor(context),
        ),
        builder: (context, themeSnapshot, _) {
          final (currentThemeColor, isCustomColor, activeColor) = themeSnapshot;

          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                spacing: 12,
                children: [
                  const Icon(Icons.border_color),
                  ScalableText(
                    "主题色设置",
                    style: TextStyle(color: activeColor.withValues(alpha: 0.8)),
                  ),
                ],
              ),

              Flexible(
                child: SizedBox(
                  width: 45 * (AppThemeColor.values.length + 1),
                  height: 45,
                  child: ListView.builder(
                    physics: const ClampingScrollPhysics(),
                    scrollDirection: Axis.horizontal,
                    itemCount: AppThemeColor.values.length + 1,
                    itemExtent: 45,
                    itemBuilder: (_, index) {
                      final bool isCustomSlot = index == AppThemeColor.values.length;
                      final bool isChecked =
                        isCustomSlot ?
                        isCustomColor :
                        (currentThemeColor == AppThemeColor.values[index] && !isCustomColor);

                      return Stack(
                        children: [
                          SizedBox(
                            width: 45,
                            height: 45,
                            child: Padding(
                              padding: PaddingH6,
                              child: UnVisibleResponse(
                                onTap: () async {
                                  if (!isCustomSlot) {
                                    indexModel.updateThemeColor(AppThemeColor.values[index]);
                                    return;
                                  }

                                  final Color? newColor = await showModalBottomSheet<Color>(
                                    isScrollControlled: true,
                                    enableDrag: false,
                                    backgroundColor: Colors.transparent,
                                    constraints: BoxConstraints(
                                      maxWidth: MediaQuery.sizeOf(context).width * 5 / 6,
                                      maxHeight: 450,
                                    ),
                                    context: context,
                                    builder: (_) {
                                      final Color fallbackColor =
                                        (indexModel.userConfig.currentThemeColor ?? AppThemeColor.ruby).color;
                                      final Color initialColor =
                                        indexModel.userConfig.customColor ?? fallbackColor;
                                      return HSLColorPicker(selectedColor: initialColor);
                                    },
                                  );

                                  if (newColor != null) {
                                    indexModel.updateCustomColor(newColor);
                                  }
                                },
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient:
                                      isCustomSlot ?
                                      LinearGradient(
                                        begin: Alignment.bottomCenter,
                                        end: Alignment.topCenter,
                                        stops: const [0.2, 0.4, 0.5, 1],
                                        colors: [
                                          Colors.red.withValues(alpha: 0.6),
                                          Colors.green.withValues(alpha: 0.6),
                                          Colors.blue.withValues(alpha: 0.6),
                                          Colors.yellow.withValues(alpha: 0.6),
                                        ],
                                      ) :
                                      null,
                                    color:
                                      isCustomSlot ?
                                      null :
                                      AppThemeColor.values[index].color.withValues(alpha: 0.8),
                                  ),
                                ),
                              ),
                            ),
                          ),

                          IgnorePointer(
                            child: Center(
                              child: Offstage(
                                offstage: !isChecked,
                                child: Icon(Icons.done, color: activeColor),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          );
        },
      ),
      subtitle: Selector<IndexModel, bool?>(
        selector: (_, model) => model.userConfig.isFollowThemeColor,
        builder: (_, followStatus, _) {
          return Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("番剧详细页跟随主题色"),
                Switch(
                  value: followStatus ?? false,
                  onChanged: indexModel.updateFollowThemeColor,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class const ThemeModeTile({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final indexModel = context.read<IndexModel>();

    return ListTile(
      title: Row(
        spacing: 12,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            spacing: 6,
            children: [
              const Icon(Icons.brightness_4),
              ScalableText("明亮模式", style: TextStyle(fontSize: AppFontSize.s16)),
            ],
          ),

          Selector<IndexModel, ThemeMode>(
            selector: (_, model) => model.userConfig.themeMode ?? ThemeMode.system,
            builder: (_, themeMode, _) {
              return SettingsSegmentedTabBar(
                maxWidth: 100 * ThemeMode.values.length.toDouble(),
                tabKey: themeMode,
                initialIndex: themeMode.index,
                labels: const ["系统", "明亮", "黑暗"],
                onTap: (value) => indexModel.updateThemeMode(
                  ThemeMode.values[value],
                  config: true,
                ),
              );
            },
          ),
        ],
      ),
      subtitle: AnimatedCrossFade(
        sizeCurve: Curves.easeOut,
        crossFadeState:
          Theme.brightnessOf(context) == Brightness.dark ?
          CrossFadeState.showFirst :
          CrossFadeState.showSecond,
        firstChild: Container(
          padding: const EdgeInsets.only(top: 24),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("纯黑的深色模式背景 (OLED屏幕省电)"),
              Selector<IndexModel, bool>(
                selector: (_, model) => model.userConfig.isPureDarkMode ?? true,
                builder: (_, isPureDark, _) {
                  return Switch(
                    value: isPureDark,
                    onChanged: indexModel.updatePureDarkMode,
                  );
                },
              ),
            ],
          ),
        ),
        secondChild: const SizedBox.shrink(),
        duration: const Duration(milliseconds: 300),
      ),
    );
  }
}

class const CommentImageLoadModeTile({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SettingsSwitchTile(
      icon: Icons.radio_button_checked,
      title: "评论区手动加载图片",
      selector: (model) => model.userConfig.isManuallyImageLoad,
      onChanged: (model, value) => model.updateCommentImageLoadMode(value),
    );
  }
}

class const UpdateAlertToggleTile({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SettingsSwitchTile(
      icon: Icons.upload,
      title: "启动时检查更新",
      selector: (model) => model.userConfig.isUpdateAlert,
      onChanged: (model, value) => model.updateUpdateAlertMode(value),
    );
  }
}

class const ClearCacheTile({super.key}) extends StatefulWidget {
  @override
  State<ClearCacheTile> createState() => _ClearCacheTileState();
}

class _ClearCacheTileState extends State<ClearCacheTile> {
  final ValueNotifier<bool> computingStatusNotifier = ValueNotifier<bool>(false);

  @override
  void dispose() {
    computingStatusNotifier.dispose();
    super.dispose();
  }

  Future<void> runCacheTask(Future<void> Function() task) async {
    if (computingStatusNotifier.value) return;

    computingStatusNotifier.value = true;
    try {
      await task();
    } catch (e) {
      debugPrint('[ClearCacheTile] cache operation error: $e');
    } finally {
      if (mounted) computingStatusNotifier.value = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final indexModel = context.read<IndexModel>();

    return Selector<IndexModel, int>(
      selector: (_, model) => model.cachedImageSize,
      builder: (_, cachedImageSize, _) {
        return SizedBox(
          height: 80,
          child: Center(
            child: ListTile(
              onTap: () => runCacheTask(indexModel.updateCachedSize),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    spacing: 12,
                    children: [
                      const Icon(Icons.image_not_supported),
                      ScalableText("清除图像缓存", style: TextStyle(fontSize: AppFontSize.s16)),
                    ],
                  ),
                  Row(
                    children: [
                      IconButton(
                        onPressed: () => runCacheTask(() async {
                          if (MyHive.cachedImageDir.existsSync()) {
                            await MyHive.cachedImageDir.delete(recursive: true);
                          }
                          await indexModel.updateCachedSize();
                        }),
                        icon: const Icon(Icons.delete_sweep),
                      ),
                      ValueListenableBuilder<bool>(
                        valueListenable: computingStatusNotifier,
                        builder: (_, computingStatus, _) {
                          return computingStatus ?
                            const ScalableText("Computing...") :
                            ScalableText(convertTypeSize(cachedImageSize));
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class const AboutTile({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SettingsNavigationTile(
      icon: Icons.info_outline,
      title: "关于",
      onTap: () async {
        await precacheImage(
          const AssetImage('assets/icons/icon.png'),
          context,
        );
        if (!context.mounted) return;
        Navigator.pushNamed(context, Routes.about);
      },
    );
  }
}

class const NetworkConfigTile({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SettingsNavigationTile(
      icon: Icons.wifi,
      title: "代理配置与连通性测试",
      onTap: () => Navigator.pushNamed(context, Routes.networkConfig),
    );
  }
}

class const ImageStorageManageTile({super.key}) extends StatefulWidget {
  @override
  State<ImageStorageManageTile> createState() => _ImageStorageManageTileState();
}

class _ImageStorageManageTileState extends State<ImageStorageManageTile> {
  late final ValueNotifier<Future<String>> storagePathFutureNotifier =
    ValueNotifier<Future<String>>(getImageStoragePath());

  @override
  void dispose() {
    storagePathFutureNotifier.dispose();
    super.dispose();
  }

  Future<String> getImageStoragePath() async {
    if (Platform.isAndroid) {
      final androidPermissionsList = await DocMan.perms.list();
      if (androidPermissionsList.isEmpty) return "未设置";

      androidPermissionsList.sort((a, b) => b.time.compareTo(a.time));
      return androidPermissionsList.first.uri;
    }

    return MyHive.downloadImageDir?.path ?? "未设置";
  }

  Future<void> handleConfigureStorage() async {
    if (Platform.isAndroid) {
      try {
        final String? result = await initialImageStorageDialog(context);
        if (result != null && mounted) {
          storagePathFutureNotifier.value = getImageStoragePath();
        }
      } catch (e) {
        debugPrint('[ImageStorageManageTile] initialImageStorageDialog error: $e');
      }
      return;
    }

    final String? dirPath = MyHive.downloadImageDir?.path;
    if (dirPath != null) {
      await launchUrlString(
        dirPath,
        mode: LaunchMode.externalApplication,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ListTile(
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              spacing: 12,
              children: [
                const Icon(Icons.folder),
                ScalableText("手动保存的图片位置", style: TextStyle(fontSize: AppFontSize.s16)),
              ],
            ),

            TextButton(
              onPressed: handleConfigureStorage,
              child: ScalableText(Platform.isAndroid ? "设置" : "打开目录"),
            ),
          ],
        ),
        subtitle: Padding(
          padding: PaddingV12,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: Theme.of(context).colorScheme.secondaryContainer.withValues(alpha: 0.6),
            ),
            child: Padding(
              padding: Padding6,
              child: ValueListenableBuilder<Future<String>>(
                valueListenable: storagePathFutureNotifier,
                builder: (_, pathFuture, _) {
                  return FutureBuilder<String>(
                    future: pathFuture,
                    builder: (_, snapshot) {
                      final String resultText = switch (snapshot.connectionState) {
                        ConnectionState.waiting => "正在检查...",
                        ConnectionState.done =>
                          snapshot.hasError ?
                          "读取失败: ${snapshot.error}" :
                          (snapshot.data ?? "未设置"),
                        _ => "",
                      };

                      return ScalableText("存储目录: $resultText");
                    },
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class const TestTile({super.key}) extends StatefulWidget {
  @override
  State<TestTile> createState() => _TestTileState();
}

class _TestTileState extends State<TestTile> {
  final TextEditingController urlController = TextEditingController();

  @override
  void dispose() {
    urlController.dispose();
    super.dispose();
  }

  Future<void> handleJumpRoute() async {
    final String targetUrl = urlController.text.trim();
    if (targetUrl.isEmpty) return;

    final bool launchable = await canLaunchUrlString(targetUrl);
    if (!mounted || !launchable) return;

    bus.emitAppRoute(targetUrl);
  }

  @override
  Widget build(BuildContext context) {
    return TransitionContainer(
      builder: (_, openAction) {
        return SizedBox(
          height: 110,
          child: Center(
            child: ListTile(
              onLongPress: openAction,
              title: Row(
                spacing: 12,
                children: [
                  const Icon(Icons.developer_board),
                  ScalableText("(Debug)测试触发工具 - 长按进入实验场", style: TextStyle(fontSize: AppFontSize.s16)),
                ],
              ),
              subtitle: SizedBox(
                height: 60,
                child: Row(
                  spacing: 12,
                  children: [
                    const ScalableText("AppRoute 跳转:"),

                    Flexible(
                      child: TextField(
                        controller: urlController,
                        decoration: const InputDecoration(
                          hintText: "请输入URL",
                          border: UnderlineInputBorder(),
                        ),
                      ),
                    ),

                    TextButton(
                      onPressed: handleJumpRoute,
                      child: const ScalableText("跳转"),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
      next: const TestPage(),
    );
  }
}
