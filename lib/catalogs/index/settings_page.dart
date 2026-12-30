import 'dart:io';

import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/catalogs/test_page.dart';
import 'package:bangu_lite/internal/event_bus.dart';
import 'package:bangu_lite/internal/hive.dart';
import 'package:bangu_lite/internal/platforms/ios_photos.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/internal/utils/judge.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/color_palette.dart';
import 'package:bangu_lite/widgets/components/transition_container.dart';
import 'package:bangu_lite/widgets/dialogs/initial_image_storage_dialog.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:bangu_lite/widgets/fragments/unvisible_response.dart';
import 'package:docman/docman.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:ff_annotation_route_core/ff_annotation_route_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher_string.dart';

@FFRoute(name: 'settings')
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {

    const List<Widget> appearanceConfigList = [
      FontSizeTile(),
      ColorThemeTile(),
      ThemeModeTile(),
    ];

    const List<Widget> behaviourConfigList = [
      CommentImageLoadModeTile(),
      ImageStorageManageTile(),
      ClearCacheTile(),
      NetWorkConfigTile(),
      UpdateAlertToggleTile(),
      AboutTile(),
      if(kDebugMode) TestTile()
    ];

    return Scaffold(
      appBar: AppBar(
        title: const ScalableText("设置"),
        actions: [
          IconButton(
            onPressed: () {
              final indexModel = context.read<IndexModel>();
              showDialog(
                context: context,
                builder: (_) {
                  return AlertDialog(
                    title: const ScalableText("重置配置确认"),
                    content: const ScalableText("要恢复默认配置吗"),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const ScalableText("取消")
                      ),
                      TextButton(
                        onPressed: () {
                          indexModel.resetConfig();
                          Navigator.of(context).pop();
                        }, 
                        child: const ScalableText("确认")
                      )
                    ]
                  );
                }
              );
            },
            icon: const Icon(Icons.refresh),

          )
        ],
      ),
      backgroundColor: judgeDarknessMode(context) ? getDarkContentSurfaceColor(context) : null,
      body: EasyRefresh(
        child: Padding(
          padding: PaddingH24,
          child: Theme(
            data: Theme.of(context).copyWith(
              scrollbarTheme: const ScrollbarThemeData(
                thickness: WidgetStatePropertyAll(0.0)
              ),
            ),
            child: ListView(

              children: [
                //[外观] 区域
                Material(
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
                            const Icon(Icons.color_lens),

                            ScalableText("外观", style: TextStyle(color: Colors.grey.withValues(alpha: 0.8))),
                          ],
                        ),
                      ),

                      ListView.separated(
                        physics: const NeverScrollableScrollPhysics(),
                        shrinkWrap: true,
                        itemCount: appearanceConfigList.length,
                        itemBuilder: (context, index) {
                          return appearanceConfigList[index];
                        },
                        separatorBuilder: (context, index) => const Divider(height: 1),

                      ),

                    ],
                  ),
                ),

                const Padding(padding: PaddingV16),

                //[功能设置] 区域
                Material(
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
                            const Icon(Icons.settings),

                            ScalableText("功能设置", style: TextStyle(color: Colors.grey.withValues(alpha: 0.8))),
                          ],
                        ),
                      ),

                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: behaviourConfigList.length,
                        itemBuilder: (context, index) {
                          return behaviourConfigList[index];
                        },
                        separatorBuilder: (context, index) => const Divider(height: 1),

                      ),

                    ],
                  ),
                ),

                const Padding(padding: PaddingV16),

              ],
            ),
          ),
        ),
      ),

    );
  }
}

class FontSizeTile extends StatelessWidget {
  const FontSizeTile({super.key});

  @override
  Widget build(BuildContext context) {

    final indexModel = context.read<IndexModel>();

    return Selector<IndexModel, ScaleType>(
      selector: (_, indexModel) => indexModel.userConfig.fontScale ?? ScaleType.medium,
      builder: (_, fontScale, child) {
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

              Flexible(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 50 * (ScaleType.values.length).toDouble(),
                    maxHeight: 60,
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      color: Colors.grey.withValues(alpha: 0.2)
                    ),
                    child: DefaultTabController(
                      key: ValueKey(fontScale),
                      initialIndex: fontScale.index,
                      length: ScaleType.values.length,
                      child: TabBar(
                        labelPadding: EdgeInsets.zero,
                        onTap: (value) {
                          indexModel.updateFontSize(ScaleType.values[value]);
                        },
                        dividerColor: Colors.transparent,
                        indicatorSize: TabBarIndicatorSize.label,
                        tabs: List.generate(ScaleType.values.length, (index) => Center(child: Text(ScaleType.values[index].sacleName)))
                      ),
                    ),
                  ),
                ),
              ),

            ],
          ),

        );
      }
    );
  }
}

class ColorThemeTile extends StatelessWidget {
  const ColorThemeTile({super.key});

  @override
  Widget build(BuildContext context) {

    final indexModel = context.read<IndexModel>();

    return ListTile(
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Selector<IndexModel, Color?>(
            selector: (_, indexModel) => getCurrentThemeColor(context),

            builder: (_, currentColor, child) {
              return Row(
                spacing: 12,
                children: [
                  const Icon(Icons.border_color),
                  ScalableText("主题色设置", style: TextStyle(color: getCurrentThemeColor(context).withValues(alpha: 0.8)))
                ]
              );
            }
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

                  return Stack(
                    children: [

                      SizedBox(
                        width: 45,
                        height: 45,
                        child: Padding(
                          padding: PaddingH6,
                          child: UnVisibleResponse(
                            onTap: () {
                              if (index != AppThemeColor.values.length) {
                                indexModel.updateThemeColor(AppThemeColor.values[index]);
                              }

                              else {
                                //show 调色板
                                showModalBottomSheet(
                                  isScrollControlled: true,
                                  enableDrag: false,
                                  backgroundColor: Colors.transparent,
                                  constraints: BoxConstraints(
                                    maxWidth: MediaQuery.sizeOf(context).width * 5 / 6,
                                    maxHeight: 450
                                  ),
                                  context: context,
                                  builder: (_) {
                                    final Color color = indexModel.userConfig.customColor ?? indexModel.userConfig.currentThemeColor!.color;
                                    return HSLColorPicker(selectedColor: color);
                                  }
                                ).then((newColor) {
                                    if (newColor != null) indexModel.updateCustomColor(newColor);
                                  });
                              }

                            },
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: index == AppThemeColor.values.length ? 
                                LinearGradient(
                                  begin: Alignment.bottomCenter,
                                  end: Alignment.topCenter,
                                  stops: const[0.2, 0.4, 0.5, 1],
                                  colors: [
                                    Colors.red.withValues(alpha: 0.6),
                                    Colors.green.withValues(alpha: 0.6),
                                    Colors.blue.withValues(alpha: 0.6),
                                    Colors.yellow.withValues(alpha: 0.6),
                                  ]
                                ) : null,
                                color: index != AppThemeColor.values.length ? AppThemeColor.values[index].color.withValues(alpha: 0.8) : null
                              ),

                            ),
                          ),
                        ),
                      ),

                      Selector<IndexModel, AppThemeColor?>(
                        selector: (_, indexModel) => indexModel.userConfig.currentThemeColor,
                        shouldRebuild: (previous, next) {
                          if (indexModel.userConfig.isSelectedCustomColor == true) return true;
                          return previous != next;
                        },
                        builder: (_, themeColor, child) {
                          return IgnorePointer(
                            child: Center(
                              child: Builder(
                                builder: (_) {
                                  if (index == AppThemeColor.values.length) {
                                    return Offstage(
                                      offstage: !(indexModel.userConfig.isSelectedCustomColor == true),
                                      child: Icon(Icons.done, color: getCurrentThemeColor(context))
                                    );
                                  }

                                  return Offstage(
                                    offstage: !(themeColor == AppThemeColor.values.elementAt(index) && indexModel.userConfig.isSelectedCustomColor == false),
                                    child: Icon(Icons.done, color: getCurrentThemeColor(context))
                                  );
                                }
                              ),
                            ),
                          );
                        }
                      ),

                    ],
                  );
                },
              ),
            )

          )

        ],
      ),
      subtitle: Selector<IndexModel, bool?>(
        selector: (_, indexModel) => indexModel.userConfig.isFollowThemeColor,

        builder: (_, followStatus, child) {
          return Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("番剧详细页跟随主题色"),
                Switch(
                  value: followStatus ?? false, 
                  onChanged: (value) {
                    indexModel.updateFollowThemeColor(value);
                  }
                ),
              ],
            ),
          );
        }
      ),
    );

  }

}

class ThemeModeTile extends StatelessWidget {
  const ThemeModeTile({super.key});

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

          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 100 * (ThemeMode.values.length).toDouble(),
                maxHeight: 60,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: Colors.grey.withValues(alpha: 0.2)
                ),
                child: Selector<IndexModel, ThemeMode>(
                  selector: (_, model) => model.userConfig.themeMode ?? ThemeMode.system,
                  builder: (_, themeMode, _) {
                    return DefaultTabController(
                      key: ValueKey(themeMode),
                      initialIndex: themeMode.index,
                      length: ThemeMode.values.length,
                      child: TabBar(
                        labelPadding: const EdgeInsets.all(0),
                        onTap: (value) {
                          indexModel.updateThemeMode(ThemeMode.values[value], config: true);
                        },
                        dividerColor: Colors.transparent,
                        indicatorSize: TabBarIndicatorSize.label,
                        tabs: const[
                          Center(child: Text("系统")),
                          Center(child: Text("明亮")),
                          Center(child: Text("黑暗")),
                        ]
                      ),
                    );
                  },
                ),
              ),
            ),
          ),

        ],
      ),
      subtitle: AnimatedCrossFade(
        sizeCurve: Curves.easeOut,
        crossFadeState: Theme.brightnessOf(context) == Brightness.dark ? CrossFadeState.showFirst : CrossFadeState.showSecond,
        firstChild: Container(
          padding: const EdgeInsets.only(top: 24),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("纯黑的深色模式背景 (OLED屏幕省电)"),
              Switch(
                value: context.select<IndexModel, bool>((m) => m.userConfig.isPureDarkMode ?? true), 
                onChanged: (value) {
                  indexModel.updatePureDarkMode(value);
                }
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

class CommentImageLoadModeTile extends StatelessWidget {
  const CommentImageLoadModeTile({super.key});

  @override
  Widget build(BuildContext context) {

    final indexModel = context.read<IndexModel>();

    return SizedBox(
      height: 80,
      child: Center(
        child: Selector<IndexModel, bool?>(
          selector: (_, indexModel) => indexModel.userConfig.isManuallyImageLoad,

          builder: (_, manualStatus, child) {
            return ListTile(
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    spacing: 12,
                    children: [
                      Icon(Icons.radio_button_checked),
                      ScalableText("评论区手动加载图片"),
                    ],
                  ),
                  Switch(
                    value: manualStatus ?? true, 
                    onChanged: (value) => indexModel.updateCommentImageLoadMode(value)
                  ),
                ],
              ),
            );
          }
        ),
      ),
    );

  }

}

class ClearCacheTile extends StatefulWidget {
  const ClearCacheTile({super.key});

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

  @override
  Widget build(BuildContext context) {

    return Selector<IndexModel, int>(
      selector: (_, indexModel) => indexModel.cachedImageSize,
      builder: (_, cachedImageSize, child) {
        return SizedBox(
          height: 80,
          child: Center(
            child: ListTile(
              onTap: () async {

                computingStatusNotifier.value = true;
                try {
                  await context.read<IndexModel>().updateCachedSize();
                } finally {
                  if (mounted) computingStatusNotifier.value = false;
                }

              },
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
                        onPressed: () async {

                          computingStatusNotifier.value = true;

                          final indexModel = context.read<IndexModel>();

                          try {
                            if (MyHive.cachedImageDir.existsSync()) {
                              await MyHive.cachedImageDir.delete(recursive: true);
                            }
                            await indexModel.updateCachedSize();
                          } finally {
                            if (mounted) computingStatusNotifier.value = false;
                          }

                        },
                        icon: const Icon(Icons.delete_sweep)
                      ),
                      ValueListenableBuilder(
                        valueListenable: computingStatusNotifier,
                        builder: (_, computingStatus, child) {
                          return computingStatus ? const ScalableText("Computing...") : ScalableText(convertTypeSize(cachedImageSize));
                        }
                      ),
                    ],
                  ),
                ],
              ),

            ),
          ),
        );
      }
    );

  }

}

class UpdateAlertToggleTile extends StatelessWidget {
  const UpdateAlertToggleTile({super.key});

  @override
  Widget build(BuildContext context) {
    final indexModel = context.read<IndexModel>();

    return SizedBox(
      height: 80,
      child: Center(
        child: Selector<IndexModel, bool?>(
          selector: (_, indexModel) => indexModel.userConfig.isUpdateAlert,

          builder: (_, manualStatus, child) {
            return ListTile(
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    spacing: 12,
                    children: [
                      Icon(Icons.upload),
                      ScalableText("启动时检查更新"),
                    ],
                  ),
                  Switch(
                    value: manualStatus ?? true, 
                    onChanged: (value) => indexModel.updateUpdateAlertMode(value)
                  ),
                ],
              ),
            );
          }
        ),
      ),
    ); 

  }

}

class AboutTile extends StatelessWidget {
  const AboutTile({super.key});

  @override
  Widget build(BuildContext context) {

    return SizedBox(
      height: 80,
      child: Center(
        child: ListTile(
          onTap: () async {
            await precacheImage(
              const AssetImage('assets/icons/icon.png'),
              context
            );
            if (!context.mounted) return;
            Navigator.pushNamed(context, Routes.about);
          },
          title: Row(
            spacing: 12,
            children: [
              const Icon(Icons.info_outline),
              ScalableText("关于", style: TextStyle(fontSize: AppFontSize.s16)),
            ],
          )
        ),
      ),
    );

  }

}

class ImageStorageManageTile extends StatefulWidget {
  const ImageStorageManageTile({super.key});

  @override
  State<ImageStorageManageTile> createState() => _ImageStorageManageTileState();
}

class _ImageStorageManageTileState extends State<ImageStorageManageTile> {
  final ValueNotifier<int> updateStorageNotifier = ValueNotifier(0);
  late Future<String> imageStoragePath;

  @override
  void initState() {
    super.initState();
    imageStoragePath = getImageStoragePath();
  }

  @override
  void dispose() {
    updateStorageNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {

    return Center(
      child: ListTile(
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                spacing: 12,
                children: [
                  const Icon(Icons.folder),
                  Flexible(
                    child: ScalableText(
                      "手动保存的图片位置",
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: AppFontSize.s16),
                    ),
                  ),
                ],
              ),
            ),

            Row(
              spacing: 12,
              children: [

                TextButton(
                  onPressed: () {

                    if (Platform.isAndroid) {
                      initialImageStorageDialog(context).then((result) {
                        if (result != null && mounted) {
                          imageStoragePath = getImageStoragePath();
                          updateStorageNotifier.value += 1;
                        }
                      });
                    }

                    else if (Platform.isIOS) {
                      openIosAppSettings();
                    }

                    else {
                      final dirPath = MyHive.downloadImageDir?.path;
                      if (dirPath != null) {
                        launchUrlString(
                          dirPath,
                          mode: LaunchMode.externalApplication,
                        );
                      }

                    }

                  }, 
                  child: ScalableText(
                    Platform.isAndroid ?
                    "设置" :
                    (Platform.isIOS ? "系统设置" : "打开目录")
                  )
                ),

              ],

            )

          ],
        ),
        subtitle: Padding(
          padding: PaddingV12,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: Theme.of(context).colorScheme.secondaryContainer.withValues(alpha: 0.6)
            ),
            child: Padding(
              padding: Padding6,
              child: ValueListenableBuilder(
                valueListenable: updateStorageNotifier,
                builder: (_, _, _) {
                  return FutureBuilder(
                    future: imageStoragePath,
                    builder: (_, snapshot) {

                      String resultText = "";

                      switch (snapshot.connectionState) {

                        case ConnectionState.waiting:{
                          resultText = "正在检查...";
                        }

                        case ConnectionState.done:{
                          resultText = snapshot.hasError ? "读取失败: ${snapshot.error}" : (snapshot.data ?? "未设置");
                        }

                        default:{
                        }
                      }

                      return ScalableText(
                        Platform.isIOS ?
                        "存储位置: $resultText" :
                        "存储目录: $resultText"
                      );
                    }
                  );
                }
              ),
            )
          ),
        ),

      ),
    );

  }

  Future<String> getImageStoragePath() async { 

    String resultPath = "";

    if (Platform.isAndroid) {

      final androidPermissionsList = await DocMan.perms.list();
      if (androidPermissionsList.isEmpty) return "未设置";

      androidPermissionsList.sort((a, b) => b.time.compareTo(a.time));
      resultPath = androidPermissionsList.first.uri;
    }

    else if (Platform.isIOS) {
      resultPath = "系统相册（照片）";
    }

    else {
      resultPath = "${MyHive.downloadImageDir?.path}";
    }

    return resultPath;
  }

}

class TestTile extends StatefulWidget {
  const TestTile({super.key});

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

  @override
  Widget build(BuildContext context) {

    List<Widget> testWidgets = [

      SizedBox(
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
              onPressed: () async {
                if (urlController.text.isEmpty) return;
                if (await canLaunchUrlString(urlController.text) != true) return;

                bus.emitAppRoute(urlController.text);
              },
              child: const ScalableText("跳转")
            ),

          ],
        ),
      ),

    ];

    return TransitionContainer(
      builder: (_, openAction) {
        return SizedBox(
          height: testWidgets.length * 50 + 60,
          child: Center(
            child: ListTile(
              onLongPress: openAction,
              title: Row(
                spacing: 12,
                children: [
                  const Icon(Icons.developer_board),
                  Expanded(
                    child: ScalableText(
                      "(Debug)测试触发工具 - 长按进入实验场",
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: AppFontSize.s16),
                    ),
                  ),
                ],
              ),
              subtitle: Column(
                spacing: 6,
                children: testWidgets
              ),
            ),
          ),
        );
      },
      next: const TestPage()
    );

  }

}

class NetWorkConfigTile extends StatelessWidget {
  const NetWorkConfigTile({super.key});

  @override
  Widget build(BuildContext context) {

    return SizedBox(
      height: 80,
      child: Center(
        child: ListTile(
          onTap: () {
            Navigator.pushNamed(context, Routes.networkConfig);
          },
          title: Row(
            spacing: 12,
            children: [
              const Icon(Icons.wifi),
              ScalableText("代理配置与连通性测试", style: TextStyle(fontSize: AppFontSize.s16)),
            ],
          )
        ),
      ),
    );

  }

}


void saveImageFile(DocumentFile? targetWriteDocument, DocumentFile? selectedDocFile) async {

  if (selectedDocFile == null || targetWriteDocument == null) return;

  debugPrint("目标目录 URI: ${targetWriteDocument.uri}");
  debugPrint("目标目录是否存在 (exists()): ${targetWriteDocument.exists}");
  debugPrint("目标目录是否为目录 (isDirectory()): ${targetWriteDocument.isDirectory}");

  if (targetWriteDocument.isDirectory && targetWriteDocument.canCreate) {
    targetWriteDocument.createFile(
      name: selectedDocFile.name,
      bytes: await selectedDocFile.read()
    );
    debugPrint("${selectedDocFile.name} created!");
  }


}
