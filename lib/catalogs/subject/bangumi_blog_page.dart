import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/catalogs/subject/bangumi_general_content_page.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/informations/subjects/blog_details.dart';
@FFAutoImport()
import 'package:bangu_lite/models/informations/subjects/review_details.dart';
@FFAutoImport()
import 'package:bangu_lite/models/providers/review_model.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:ff_annotation_route_core/ff_annotation_route_core.dart';
import 'package:flutter/material.dart';

@FFRoute(name: '/Blog')
class const BangumiBlogPage({
  super.key,
  required final ReviewModel reviewModel,
  required final ReviewInfo reviewInfo,

  final Color? themeColor,
  final int? referPostContentID,
  final String? sourceTitle,
}) extends StatelessWidget {

  int? get targetBlogID => reviewInfo.blogID ?? reviewInfo.id;

  @override
  Widget build(BuildContext context) {
    final Color snackColor = getCurrentThemeColor(context);

    return BangumiGeneralContentView<ReviewModel, ReviewInfo, BlogDetails>(
      contentModel: reviewModel,
      contentInfo: reviewInfo,
      subContentID: targetBlogID,
      createEmptyDetailData: BlogDetails.empty,
      getWebUrl: (blogID) => BangumiWebUrls.userBlog(blogID ?? 0),
      postCommentType: PostCommentType.replyBlog,

      themeColor: themeColor,
      sourceTitle: sourceTitle,
      referPostContentID: referPostContentID,
      resolveSourceTap: (context, _, _) {
        final int? subjectID =
          (reviewInfo.sourceID ?? 0) > 0 ?
          reviewInfo.sourceID :
          (reviewModel.subjectID > 0 ? reviewModel.subjectID : null);
        if (subjectID == null) return null;
        return () => Navigator.pushNamed(
          context,
          Routes.subjectDetail,
          arguments: {'subjectID': subjectID},
        );
      },

      isContentLoading: (model, blogID) =>
        model.contentDetailData[blogID]?.blogID == null ||
        model.contentDetailData[blogID]?.blogReplies == null,

      getTrailingPhotosUri: (model) =>
        model.contentDetailData[targetBlogID]?.trailingPhotosUri,

      loadContent: (blogID, {bool isRefresh = false}) {
        return reviewModel.loadBlog(
          blogID,
          isRefresh: isRefresh,
          fallbackAction: (message) => showRequestSnackBar(
            message: message,
            requestStatus: false,
            backgroundColor: snackColor,
          ),
        );
      },
    );

  }
}
