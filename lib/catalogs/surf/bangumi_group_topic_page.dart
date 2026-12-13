import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/catalogs/subject/bangumi_general_content_page.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/informations/subjects/group_details.dart';
import 'package:bangu_lite/models/informations/subjects/group_topic_details.dart';
@FFAutoImport()
import 'package:bangu_lite/models/informations/subjects/group_topic_info.dart';
@FFAutoImport()
import 'package:bangu_lite/models/providers/groups_model.dart';
import 'package:bangu_lite/models/providers/timeline_flow_model.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:ff_annotation_route_core/ff_annotation_route_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

@FFRoute(name: '/groupTopic')
class const BangumiGroupTopicPage({
  super.key,
  required final GroupsModel groupsModel,
  required final GroupTopicInfo groupTopicInfo,

  final Color? themeColor,
  final int? referPostContentID,
  final String? sourceTitle,
}) extends StatelessWidget {

  @override
  Widget build(BuildContext context) {

    return BangumiGeneralContentView<GroupsModel, GroupTopicInfo, GroupTopicDetails>(
      contentModel: groupsModel,
      contentInfo: groupTopicInfo,
      createEmptyDetailData: GroupTopicDetails.empty,
      getWebUrl: (groupTopicID) => BangumiWebUrls.groupTopic(groupTopicID ?? 0),
      postCommentType: PostCommentType.replyGroupTopic,

      themeColor: themeColor,
      sourceTitle: sourceTitle,
      referPostContentID: referPostContentID,
      resolveSourceTitle: (detail) =>
        detail.groupInfo?.groupTitle ?? groupTopicInfo.groupInfo?.groupTitle,
      resolveSourceTap: (context, detail, displayTitle) {
        GroupInfo? resolvedGroup = detail.groupInfo ?? groupTopicInfo.groupInfo;
        if (resolvedGroup == null && (groupsModel.subjectID?.isNotEmpty ?? false)) {
          final String groupName = groupsModel.subjectID!;
          resolvedGroup =
            context.read<TimelineFlowModel?>()?.groupInfoCache[groupName] ??
            (
              GroupInfo()
                ..groupName = groupName
                ..groupTitle = displayTitle
            );
        }
        if (resolvedGroup == null) return null;
        return () => Navigator.pushNamed(
          context,
          Routes.groups,
          arguments: {'selectedGroupInfo': resolvedGroup},
        );
      },

      loadContent: (groupTopicID, {bool isRefresh = false}) {
        return groupsModel.loadContentDetail(
          groupTopicID,
          isRefresh: isRefresh,
          fallbackAction: (message) => showRequestSnackBar(
            message: message,
            requestStatus: false,
            backgroundColor: getCurrentThemeColor(context),
          ),
        );
      },
    );

  }
}
