
import 'dart:io';

import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/hive.dart';
import 'package:bangu_lite/internal/platforms/android_intent.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/update_client.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/extension.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/widgets/dialogs/general_transition_dialog.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:dio/dio.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:github/github.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:url_launcher/url_launcher_string.dart';

class NewUpdateDialog extends StatelessWidget {
  const NewUpdateDialog({
    super.key,
    required this.latestRelease
  });

  final Release latestRelease;

  @override
  Widget build(BuildContext context) {

    final UpdateClient updateClient = UpdateClient.updateClient;

    return Padding(
      padding: Padding16,
      child: EasyRefresh(
        child: Column(
          spacing: 12,
          children: [

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ScalableText("New Version", style: TextStyle(color: getCurrentThemeColor(context))),
                ScalableText("Tag v${APPInformationRepository.version} => v${latestRelease.tagName}"),
              ],
            ),

            Platform.isIOS ?
            const ScalableText("iOS 端点击下载将跳转浏览器获取安装包（长按可复制链接）") :
            const ScalableText("即将使用gh-proxy镜像源进行下载"),

            ValueListenableBuilder(
              valueListenable: updateClient.progressNotifier,
              builder: (_, progress, _) {
                return Stack(
                  children: [

                    Offstage(
                      offstage: updateClient.progressNotifier.value == 0,
                      child: Text("存储位置:${MyHive.downloadDir?.path}"),
                    ),

                    Offstage(
                      offstage: updateClient.progressNotifier.value != 0,
                      child: const ScalableText("(长按项目以复制下载链接)"),
                    ),
                  ],
                );
              },
            ),

            ValueListenableBuilder(
              valueListenable: updateClient.progressNotifier,
              builder: (_, progress, child) {
                return AnimatedSize(
                  duration: const Duration(milliseconds: 200),
                  child: SizedBox(
                    height: progress != 0 ? 50 : 0,

                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [

                        Expanded(
                          child: Stack(
                            alignment: Alignment.center,
                            children: [

                              Positioned.fill(
                                child: Offstage(
                                  offstage: progress == 1,
                                  child: LinearProgressIndicator(value: progress),
                                ),
                              ),

                              Offstage(
                                offstage: progress == 1,
                                child: ScalableText("${(progress * 100).toStringAsFixed(2)}%"),
                              ),

                            ],
                          ),
                        ),

                        const Padding(padding: PaddingH6),

                        ScalableText("${updateClient.speedValue}/s")
                      ],
                    ),
                  ),
                );
              }
            ),

            ExpansionTile(
              initiallyExpanded: false,
              tilePadding: const EdgeInsets.all(0),
              title: const ScalableText("更新说明:"),
              shape: const Border(),
              children: [
                SizedBox(
                  height: 200,
                  child: ListView(
                    children: [
                      ScalableText("${latestRelease.body}")
                    ],
                  ),
                )
              ],
            ),

            Expanded(
              child: ListView.builder(
                itemCount: latestRelease.assets?.length ?? 0,
                itemBuilder: (_, index) {
                  return ListTile(

                    onLongPress: () async {
                      final mirrorDownloadUrl = APPInformationRepository.toGithubMirrorUrl(
                        latestRelease.assets![index].browserDownloadUrl ?? "",
                      );

                      Clipboard.setData(ClipboardData(text: mirrorDownloadUrl));
                      fadeToaster(color: getCurrentThemeColor(context), context: context, message: "下载链接已复制剪切板");
                    },

                    title: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        SizedBox(
                          height: 50,
                          width: MediaQuery.sizeOf(context).width * 2 / 5,
                          child: ScalableText("${latestRelease.assets![index].name}", maxLines: 2, overflow: TextOverflow.ellipsis,)
                        ),

                      ],
                    ),
                    trailing: IconButton(

                      onPressed: () {
                        final asset = latestRelease.assets![index];

                        if (Platform.isIOS) {
                          final String targetUrl =
                            (asset.browserDownloadUrl?.isNotEmpty == true) ?
                            APPInformationRepository.toGithubMirrorUrl(asset.browserDownloadUrl!) :
                            APPInformationRepository.link;
                          launchUrlString(targetUrl, mode: LaunchMode.externalApplication);
                          return;
                        }

                        if (UpdateClient.updateClient.speedTimer != null) {
                          fadeToaster(color: getCurrentThemeColor(context), context: context, message: "已存在进行中的任务");
                          //初次安装授权取消后的处理
                          if (Platform.isAndroid) {
                            installApk(File("${MyHive.downloadDir!.path}${Platform.pathSeparator}${asset.name}"));
                          }
                          return;
                        }

                        fadeToaster(color: getCurrentThemeColor(context), context: context, message: "开始下载 ${asset.name}");

                        UpdateClient.getInstance().totalSize = asset.size ?? 0;
                        downloadApplication(
                          context,
                          asset.browserDownloadUrl,
                          updateClient.progressNotifier
                        );
                      },
                      icon: const Icon(Icons.download)
                    ),
                    subtitle: Row(
                      spacing: 3,
                      children: [

                        Text(convertTypeSize(latestRelease.assets![index].size ?? 0), style: const TextStyle(fontSize: 12)),

                        Builder(
                          builder: (_) {
                            String currentAbiName = "";
                            AbiType.values.any(
                              (currentAbi) {
                                if (latestRelease.assets![index].name?.contains(currentAbi.name) ?? false) {
                                  currentAbiName = currentAbi.abiName;
                                  return true;
                                }
                                return false;
                              }
                            );

                            return Text("/ $currentAbiName", style: const TextStyle(fontSize: 12));

                          }
                        )

                      ],
                    ),
                  );
                }
              ),
            ),

            Row(
              spacing: 12,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: () => launchUrlString(APPInformationRepository.link), child: const ScalableText("浏览器打开")),
                TextButton(onPressed: () => Navigator.of(context).maybePop(), child: const ScalableText("下次再说"))
              ],
            ),

          ],
        ),
      ),
    );

  }

  void downloadApplication(
    BuildContext context,
    String? assestUrl,
    ValueNotifier<double> progressNotifier
  ) async {
    if (assestUrl == null || MyHive.downloadDir == null) return;

    invokeDialog() => showTransitionAlertDialog(
      context,
      title: "安装授权已取消",
      content: "如要安装应用 则需要授于本应用安装权限.或者自行在文件管理器安装",
      confirmAction: () async => await checkInstallPermission()
    );

    final String mirrorAssetUrl = APPInformationRepository.toGithubMirrorUrl(assestUrl);
    String storagePath = "${MyHive.downloadDir!.path}${Platform.pathSeparator}${assestUrl.split('/').last}";
    File downloadedFile = File(storagePath);
    bool fileExist = false;

    fileExist = await downloadedFile.exists();

    //hash when..
    if (fileExist) {
      if (Platform.isAndroid) {
        installApk(downloadedFile, fallback: invokeDialog);
      }

      else if (!Platform.isIOS && MyHive.downloadDir?.uri != null) {
        if (await canLaunchUrl(MyHive.downloadDir!.uri)) {
          launchUrl(MyHive.downloadDir!.uri);
        }
      }
    }

    else {
      UpdateClient.getInstance().startDownloadTimer();

      await HttpApiClient.client.download(
        mirrorAssetUrl,
        storagePath,
        onReceiveProgress: (count, total) {
          if (total > 0) {
            progressNotifier.value = count / total;
          }
        },
      ).then((_) async {

          UpdateClient.getInstance().finishDownload();
          if (MyHive.downloadDir?.uri != null) {

            if (Platform.isAndroid) {
              installApk(downloadedFile);
            }

            else {
              if (await canLaunchUrl(MyHive.downloadDir!.uri)) {
                launchUrl(MyHive.downloadDir!.uri);
              }
            }

          }

        }).catchError((dioException) {
          UpdateClient.getInstance().finishDownload();

          if (dioException is DioException) {
            switch (dioException.type) {
              case DioExceptionType.badResponse: {
                debugPrint('链接不存在或拒绝访问');
                break;
              }
              case DioExceptionType.connectionTimeout:
              case DioExceptionType.sendTimeout:
              case DioExceptionType.receiveTimeout: {
                debugPrint('请求超时');
                break;
              }
              default:
                debugPrint('下载异常: ${dioException.message}');
            }
          }
        });
    }

  }

}


Future<Release?> pullLatestRelease() async {

  Release? latestRelease;

  try {
    final requestUrl = APPInformationRepository.toGithubMirrorUrl(
      APPInformationRepository.githubLatestReleaseApi,
    );

    final response = await HttpApiClient.client.get(
      requestUrl,
      options: Options(
        headers: {
          'Accept': 'application/vnd.github+json',
        },
      ),
    );

    if (response.data is Map) {
      latestRelease = Release.fromJson(Map<String, dynamic>.from(response.data));
    }
  }

  catch (e) {
    debugPrint('获取 tags 时出错: $e');
    showRequestSnackBar(message: "$e");
  }

  return latestRelease;

}


void cleanInstalledPackageCache(String? tagName) {
  if (tagName == null) return;

  final List<String> detecedFileList = [
    'banguLite-$tagName-arm64-v8a.apk',
    'banguLite-$tagName-armeabi-v7a.apk',
    'banguLite-$tagName-windows-x64.rar',
    'banguLite-$tagName-ios-unsigned.ipa',
  ];

  MyHive.downloadDir?.let((it) {
    if (it.existsSync()) {
      for (FileSystemEntity currentFileSystem in it.listSync()){

        if (currentFileSystem is File) {

          String currentFileName = 
            currentFileSystem.uri.toFilePath()
              .split(Platform.pathSeparator).removeLast();

          if (detecedFileList.contains(currentFileName)) {
            currentFileSystem.delete();
          }

        }

      }

    }

  });

}

void showUpdateDialog(BuildContext context, Release? latestRelease) {
  if (latestRelease == null) return;

  showModalBottomSheet<void>(
    context: context,
    constraints: BoxConstraints(
      maxWidth: MediaQuery.sizeOf(context).width * 5 / 6,
      maxHeight: MediaQuery.sizeOf(context).height * 3 / 5 + MediaQuery.paddingOf(context).bottom + 20,
    ),
    builder: (_) => NewUpdateDialog(latestRelease: latestRelease),
  );
}
