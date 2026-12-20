import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/widgets/dialogs/new_update_dialog.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:ff_annotation_route_library/ff_annotation_route_library.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher_string.dart';

export 'package:bangu_lite/widgets/dialogs/new_update_dialog.dart' show showUpdateDialog;

@FFRoute(name: 'about')
class const AboutPage({super.key}) extends StatefulWidget {
  @override
  State<AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<AboutPage> {
  static const String issuesUrl =
    'https://github.com/${APPInformationRepository.author}/${APPInformationRepository.projectName}/issues';

  bool isCheckingUpdate = false;

  Future<void> checkForUpdate() async {
    if (isCheckingUpdate) return;
    isCheckingUpdate = true;

    final Color toasterColor = getCurrentThemeColor(context);
    fadeToaster(color: toasterColor, context: context, message: "检查中...");

    try {
      final latestRelease = await pullLatestRelease();
      if (!mounted) return;

      if (
        latestRelease == null ||
        latestRelease.hasErrors ||
        APPInformationRepository.version == latestRelease.tagName
      ) {
        fadeToaster(
          color: getCurrentThemeColor(context),
          context: context,
          message: "暂无更新",
        );
      } else {
        showUpdateDialog(context, latestRelease);
      }
    } finally {
      isCheckingUpdate = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const ScalableText('关于'),
      ),
      body: EasyRefresh(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              Image.asset(
                'assets/icons/icon.png',
                height: 200,
                width: 200,
              ),

              const Padding(
                padding: EdgeInsets.symmetric(vertical: 50),
                child: Center(
                  child: ScalableText(
                    'BanguLite, Lite to Surf Bangumi.',
                    style: TextStyle(fontStyle: FontStyle.italic, color: Colors.blueGrey),
                  ),
                ),
              ),

              ListView(
                prototypeItem: const ListTile(title: Text("data")),
                shrinkWrap: true,
                children: [
                  const AboutInfoTile(
                    label: '作者',
                    value: APPInformationRepository.author,
                  ),

                  const AboutInfoTile(
                    label: '版本号',
                    value: APPInformationRepository.version,
                  ),

                  ListTile(
                    title: const ScalableText('检查更新'),
                    onTap: checkForUpdate,
                  ),

                  ListTile(
                    onTap: () => launchUrlString(issuesUrl),
                    title: const ScalableText('意见反馈'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class const AboutInfoTile({
  super.key,
  required final String label,
  required final String value,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          ScalableText(label),
          ScalableText(value, style: const TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }
}
