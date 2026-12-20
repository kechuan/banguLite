import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/internal/utils/judge.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/settings_tiles.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:ff_annotation_route_library/ff_annotation_route_library.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

export 'package:bangu_lite/widgets/components/settings_tiles.dart';

@FFRoute(name: 'settings')
class const SettingsPage({super.key}) extends StatelessWidget {
  static const List<Widget> appearanceConfigList = [
    FontSizeTile(),
    ColorThemeTile(),
    ThemeModeTile(),
  ];

  static const List<Widget> behaviourConfigList = [
    CommentImageLoadModeTile(),
    ImageStorageManageTile(),
    ClearCacheTile(),
    NetworkConfigTile(),
    UpdateAlertToggleTile(),
    AboutTile(),
    if (kDebugMode) TestTile(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const ScalableText("设置"),
        actions: [
          IconButton(
            onPressed: () {
              final indexModel = context.read<IndexModel>();
              showDialog<void>(
                context: context,
                builder: (dialogContext) {
                  return AlertDialog(
                    title: const ScalableText("重置配置确认"),
                    content: const ScalableText("要恢复默认配置吗"),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        child: const ScalableText("取消"),
                      ),
                      TextButton(
                        onPressed: () {
                          indexModel.resetConfig();
                          Navigator.of(dialogContext).pop();
                        },
                        child: const ScalableText("确认"),
                      ),
                    ],
                  );
                },
              );
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      backgroundColor: judgeDarknessMode(context) ? getDarkContentSurfaceColor(context) : null,
      body: EasyRefresh(
        child: Padding(
          padding: PaddingH24,
          child: Theme(
            data: Theme.of(context).copyWith(
              scrollbarTheme: const ScrollbarThemeData(
                thickness: WidgetStatePropertyAll(0.0),
              ),
            ),
            child: ListView(
              children: const [
                SettingsSectionCard(
                  icon: Icons.color_lens,
                  title: "外观",
                  children: appearanceConfigList,
                ),

                Padding(padding: PaddingV16),

                SettingsSectionCard(
                  icon: Icons.settings,
                  title: "功能设置",
                  children: behaviourConfigList,
                ),

                Padding(padding: PaddingV16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
