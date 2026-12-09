
import 'package:bangu_lite/models/informations/subjects/base_details.dart';
import 'package:bangu_lite/models/informations/subjects/comment_details.dart';
import 'package:bangu_lite/models/informations/surf/user_details.dart';

class TopicDetails extends ContentDetails{

  TopicDetails({
    super.detailID,
    super.contentTitle,
    super.contentRepliedComment,
  });

  int? get topicID => detailID;
  //set topicID(int? value) => detailID = value;

  String? get topicTitle => contentTitle;
  set topicTitle(String? value) => contentTitle = value;

  int? sourceID;
  String? sourceTitle;

  List<EpCommentDetails>? get topicRepliedComment => contentRepliedComment;
  set topicRepliedComment(List<EpCommentDetails>? value) => contentRepliedComment = value;

  factory TopicDetails.empty() => TopicDetails(detailID: 0);

}

TopicDetails loadTopicDetails(Map<String, dynamic> topicData) {
  final List replies = topicData["replies"] is List
    ? topicData["replies"]
    : const [];

  final currentTopic = TopicDetails(
    detailID: topicData["id"],
  );

  final Map<String, dynamic>? subjectMap =
    topicData["subject"] is Map<String, dynamic> ?
    topicData["subject"] as Map<String, dynamic> :
    null;
  final int? parsedSourceID =
    topicData["parentID"] is int ?
    topicData["parentID"] as int :
    (subjectMap?["id"] is int ? subjectMap!["id"] as int : null);
  final String? parsedSourceTitle =
    (subjectMap?["nameCN"] is String && (subjectMap!["nameCN"] as String).trim().isNotEmpty) ?
    (subjectMap["nameCN"] as String).trim() :
    (
      subjectMap?["name"] is String && (subjectMap!["name"] as String).trim().isNotEmpty ?
      (subjectMap["name"] as String).trim() :
      null
    );

  currentTopic
    ..sourceID = parsedSourceID
    ..sourceTitle = parsedSourceTitle
    ..topicTitle = topicData["title"]
    ..firstPostID = replies.isEmpty ? null : replies.first["id"]
    ..content = replies.isEmpty ? "" : replies.first["content"] ?? ""
    ..contentReactions = replies.isEmpty ? {} : loadReactionDetails(replies.first["reactions"])
    ..state = topicData["state"]
    ..createdTime = topicData["createdAt"]
    ..topicRepliedComment = loadEpCommentDetails(replies).skip(1).toList()
    ..userInformation = loadUserInformations(topicData["creator"])
  ;

  return currentTopic;
}
