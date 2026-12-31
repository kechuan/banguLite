import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/internal/bangumi_mirror.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/informations/subjects/group_details.dart';
import 'package:bangu_lite/models/informations/subjects/group_topic_info.dart';
import 'package:bangu_lite/models/informations/subjects/review_details.dart';
import 'package:bangu_lite/models/informations/subjects/topic_info.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/ep_model.dart';
import 'package:bangu_lite/models/providers/groups_model.dart';
import 'package:bangu_lite/models/providers/review_model.dart';
import 'package:bangu_lite/models/providers/topic_model.dart';
import 'package:bangu_lite/widgets/dialogs/webview_verify_dialog.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher_string.dart';

final pathRegExp = RegExp(r'^[^?]*');

// 424493#post_3306858
final anchorRegExp = RegExp(r'#post_(\d+)');

void appRouteMethodListener(BuildContext context, String link, {dynamic data}) {
  final String routeLink = BangumiHostConfig.convertToActiveWebLink(link);
  final Uri? appRouteUri = Uri.tryParse(routeLink);
  if (appRouteUri == null) {
    launchUrlString(link);
    return;
  }

  if (
    routeLink.startsWith(BangumiWebUrls.baseUrl) ||
    routeLink.startsWith(BangumiWebUrls.relativeUrl) ||
    routeLink.startsWith(BangumiAPIUrls.newUrl)
  ) {

    debugPrint("detected BangumiUrls: $routeLink");

    //example: https://bangumi.tv/ep/1471078?subjectID=1471078&selectedEp=2
    String? matchLink = pathRegExp.firstMatch(routeLink)?.group(0);
    String? matchPath = matchLink?.split(RegExp('/')).last ?? "";

    final matchResult = RegExp(r'\d+').allMatches(matchPath);

    final int resID = matchResult.isEmpty ? 0 :
    int.tryParse(
      matchResult.first.group(0) ?? ""
    ) ?? 0
    ;

    final int? postReferID = int.tryParse(anchorRegExp.firstMatch(routeLink)?.group(1) ?? "");

    final String normalizedPathLink = matchLink?.endsWith('/') == true ?
      matchLink!.substring(0, matchLink.length - 1) :
      (matchLink ?? '');

    if (
      normalizedPathLink == BangumiWebUrls.subject(resID) ||
      normalizedPathLink == BangumiWebUrls.relativeSubject(resID)
    ) {
      if (context.mounted) Navigator.pushNamed(context, Routes.subjectDetail, arguments: {"subjectID":resID});
    }

    else if (
      routeLink.startsWith(BangumiWebUrls.ep(resID)) ||
      routeLink.startsWith(BangumiWebUrls.relativeEp(resID))
    ) {
      if (context.mounted) {
        //EpModel(subjectID: widget.subjectID,selectedEp: 1)
        //难点在于怎么传递 subjectID 信息 答案: Params传递  

        debugPrint("ep link: $routeLink");

        int subjectID = int.tryParse(appRouteUri.queryParameters['subjectID'] ?? "") ?? 0;
        num selectedEp = num.tryParse(appRouteUri.queryParameters['selectedEp'] ?? "") ?? 0;

        Navigator.pushNamed(
          context, Routes.subjectEp,
          arguments: {
            /// 单EP模式
            //'epModel': EpModel(
            //  injectEpID: resID,
            //),

            // 正常模式
            'epModel': EpModel(
              subjectID: subjectID,
              selectedEp: selectedEp,
              injectEpID: subjectID == 0 ? resID : 0,
            ),

            "referPostContentID": postReferID,
          }
        );

      }

    }

    else if (
      routeLink.startsWith(BangumiWebUrls.subjectTopic(resID)) ||
      routeLink.startsWith(BangumiWebUrls.relativeSubjectTopic(resID))
    ) {
      if (context.mounted) {

        debugPrint("topic link: $routeLink");
        final int parsedSourceID = int.tryParse(appRouteUri.queryParameters['sourceID'] ?? '') ?? 0;

        Navigator.pushNamed(
          context, 
          Routes.subjectTopic,
          arguments: {
            // 优先沿用链接参数传入的 sourceID，缺失时退回 0（纯外部 URL 链接 / 历史模式）
            "topicModel": TopicModel(subjectID: parsedSourceID),
            "topicInfo": TopicInfo(
              id: resID,
              contentTitle: appRouteUri.queryParameters['topicTitle'] ?? "topicID: $resID",
            )..sourceID = parsedSourceID > 0 ? parsedSourceID : null,
            "sourceTitle": appRouteUri.queryParameters['sourceTitle'],
            "referPostContentID": postReferID,
            "themeColor": getCurrentThemeColor(context),
          }
        );

      }
    }

    else if (
      routeLink.startsWith(BangumiWebUrls.groupTopic(resID)) ||
      routeLink.startsWith(BangumiWebUrls.relativeGroupTopic(resID))
    ) {
      if (context.mounted) {

        //那topic呢。。 一般的topic链接是不会拥有 subject/group 这种信息的
        //只有单独的 topic/postID

        debugPrint("groupTopic link: $routeLink,refer: $postReferID");

        Navigator.pushNamed(
          context, 
          Routes.groupTopic,
          arguments: {
            "groupsModel": GroupsModel(
              subjectID: appRouteUri.queryParameters['sourceID'] ?? appRouteUri.queryParameters['sorceID'],
            ),
            "groupTopicInfo":
            GroupTopicInfo(id: resID)
              ..contentTitle = appRouteUri.queryParameters['groupTopicTitle']
            ,
            'sourceTitle': appRouteUri.queryParameters['sourceTitle'],
            "referPostContentID": postReferID,
            "themeColor":getCurrentThemeColor(context),
          }

        );

      }
    }

    else if (
      routeLink.startsWith(BangumiWebUrls.userBlog(resID)) ||
      routeLink.startsWith(BangumiWebUrls.relativeBlog(resID))
    ) {
      if (context.mounted) {
        final int parsedSourceID = int.tryParse(appRouteUri.queryParameters['sourceID'] ?? '') ?? 0;

        Navigator.pushNamed(
          context,
          Routes.blog,
          arguments: {
            "reviewModel": ReviewModel(subjectID: parsedSourceID),
            "reviewInfo": ReviewInfo(id: resID)
              ..sourceID = parsedSourceID > 0 ? parsedSourceID : null,
            'sourceTitle': appRouteUri.queryParameters['sourceTitle'],
            "referPostContentID": postReferID,
            "themeColor": getCurrentThemeColor(context),
          }
        );
      }
    }

    else if (
      routeLink.startsWith(BangumiWebUrls.group(matchLink?.split(RegExp('/')).last)) ||
      routeLink.startsWith(BangumiWebUrls.relativeGroup(matchLink?.split(RegExp('/')).last))
    ) {

      final groupSegments = appRouteUri.pathSegments;
      final groupIdx = groupSegments.indexOf('group');
      final String? parsedGroupName =
          (groupIdx != -1 && groupIdx + 1 < groupSegments.length)
              ? groupSegments[groupIdx + 1]
              : RegExp('group/([^&?]+)').firstMatch(routeLink)?.group(1);
      final String? parsedGroupTitle = appRouteUri.queryParameters['groupTitle'];

      debugPrint(
        "groupName:$parsedGroupName "
        "groupTitle:$parsedGroupTitle "
        "referPostContentID: $postReferID"
      );

      if (context.mounted) {

        Navigator.pushNamed(
          context,
          Routes.groups,
          arguments: {
            "selectedGroupInfo": GroupInfo()
              ..groupName = parsedGroupName
              ..groupTitle = parsedGroupTitle,
          },
        );
      }
    }

    else if (
    //特殊状况
      routeLink.startsWith(BangumiAPIUrls.timelineReply(int.tryParse(appRouteUri.queryParameters['timelineID'] ?? '') ?? 0))
    //不启用这个分支
    //|| RegExp(r'https://bangumi.tv/user/\w+:?/timeline/status').hasMatch(routeLink)
    ) {

      /// 因为跳转的时候 一般会拥有 用户信息 那么传个userName什么的也没有问题

      if (context.mounted) {
        final int parsedTimelineID = int.tryParse(appRouteUri.queryParameters['timelineID'] ?? '') ?? resID;

        //stupid way. but general...
        Navigator.pushNamed(
          context,
          Routes.timelineChat,
          arguments: {
            'timelineID': parsedTimelineID,
            'onDeleteAction':(int resultID) {

              if (resultID != 0) {
                showRequestSnackBar(
                  message: '删除成功',
                  requestStatus: true,
                );
              }
            },

          }
        );

      }
    }

    else {
      launchUrlString(routeLink);
    }

  }

  else {
    launchUrlString(link);
  }
}

void appLoginMethodListener(BuildContext context, String link) {
  final accountModel = context.read<AccountModel>();

  debugPrint("detected BangumiLogin: $link");

  final String expectedScheme = APPInformationRepository.bangumiOAuthCallbackUri.scheme.toLowerCase();
  final String? actualScheme = Uri.tryParse(link)?.scheme.toLowerCase();

  if (actualScheme == expectedScheme || link.toLowerCase().startsWith('$expectedScheme://')) {
    final code = Uri.tryParse(link)?.queryParameters["code"] ?? link.split("code=").last;
    accountModel.getAccessToken(
      code,
      onNeedWebViewVerify: (tokenUrl, requestBody) async {
        if (!context.mounted) return null;
        return showOAuthTokenVerifyDialog(
          context,
          tokenUrl: tokenUrl,
          requestBody: requestBody,
        );
      },
      fallbackAction: (message) {
        if (!context.mounted) return;
        showRequestSnackBar(message: message, requestStatus: false, backgroundColor: getCurrentThemeColor(context));
      },
    );
  }
}
