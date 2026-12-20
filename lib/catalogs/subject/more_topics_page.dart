import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/catalogs/subject/bangumi_general_more_content_page.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/informations/subjects/topic_details.dart';
@FFAutoImport()
import 'package:bangu_lite/models/informations/subjects/topic_info.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
@FFAutoImport()
import 'package:bangu_lite/models/providers/topic_model.dart';
import 'package:ff_annotation_route_core/ff_annotation_route_core.dart';
import 'package:flutter/material.dart';

@FFRoute(name: '/moreTopics')
class const MoreTopicsPage({
  super.key,
  required final TopicModel topicModel,
  final Color? bangumiThemeColor,
  final String? title,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BangumiGeneralMoreContentView<TopicModel, TopicInfo>(
      contentModel: topicModel,
      title: '讨论版块: ${title ?? ''}',
      bangumiThemeColor: bangumiThemeColor,
      postCommentType: PostCommentType.postTopic,
      webUrl: BangumiWebUrls.subjectTopics(topicModel.subjectID),
      onLoadMore: ({int? offset}) => topicModel.loadSubjectTopics(offset: offset),
      onTapItem: (innerContext, index) {
        Navigator.pushNamed(
          innerContext,
          Routes.subjectTopic,
          arguments: {
            "topicModel": topicModel,
            "topicInfo": topicModel.contentListData[index],
            "themeColor": bangumiThemeColor,
            "sourceTitle": title,
          },
        );
      },
      onPostContent: (innerContext, message) {
        final int nowSeconds = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        final TopicInfo createdTopic = TopicInfo(
          id: unExistID,
          contentTitle: message.$1,
        )
          ..createdTime = nowSeconds
          ..updatedTime = nowSeconds
          ..repliesCount = 0
          ..userInformation = AccountModel.loginedUserInformations.userInformation;

        topicModel.contentListData.add(createdTopic);

        topicModel.contentDetailData[unExistID] = TopicDetails()
          ..content = message.$2
          ..createdTime = nowSeconds
          ..updatedTime = nowSeconds
          ..userInformation = AccountModel.loginedUserInformations.userInformation;

        Navigator.pushNamed(
          innerContext,
          Routes.subjectTopic,
          arguments: {
            "topicModel": topicModel,
            "topicInfo": createdTopic,
            "themeColor": getDetailRenderColor(innerContext, bangumiThemeColor),
            "sourceTitle": title,
          },
        );
      },
    );
  }
}
