import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/catalogs/subject/bangumi_general_more_content_page.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/request_client.dart';
@FFAutoImport()
import 'package:bangu_lite/models/informations/subjects/review_details.dart';
@FFAutoImport()
import 'package:bangu_lite/models/providers/review_model.dart';
import 'package:ff_annotation_route_core/ff_annotation_route_core.dart';
import 'package:flutter/material.dart';

@FFRoute(name: '/moreReviews')
class const MoreReviewsPage({
  super.key,
  required final ReviewModel reviewModel,
  final Color? bangumiThemeColor,
  final String? title,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BangumiGeneralMoreContentView<ReviewModel, ReviewInfo>(
      contentModel: reviewModel,
      title: '长评板块: ${title ?? ''}',
      bangumiThemeColor: bangumiThemeColor,
      postCommentType: PostCommentType.postBlog,
      webUrl: BangumiWebUrls.subjectReviews(reviewModel.subjectID),
      onLoadMore: ({int? offset}) => reviewModel.loadSubjectReviews(offset: offset),
      onTapItem: (innerContext, index) {
        Navigator.pushNamed(
          innerContext,
          Routes.blog,
          arguments: {
            "reviewModel": reviewModel,
            "reviewInfo": reviewModel.contentListData[index],
            "themeColor": bangumiThemeColor,
            "sourceTitle": title,
          },
        );
      },
    );
  }
}
