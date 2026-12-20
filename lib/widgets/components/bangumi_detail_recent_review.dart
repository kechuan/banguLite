import 'dart:math';

import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/judge.dart';
import 'package:bangu_lite/models/informations/subjects/review_details.dart';
import 'package:bangu_lite/models/providers/bangumi_model.dart';
import 'package:bangu_lite/models/providers/review_model.dart';
import 'package:bangu_lite/widgets/components/bangumi_detail_collapsible_section.dart';
import 'package:bangu_lite/widgets/fragments/cached_image_loader.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class const BangumiDetailRecentReview({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final bangumiModel = context.read<BangumiModel>();

    return Consumer<ReviewModel>(
      builder: (_, reviewModel, _) {
        final List<ReviewInfo> reviewsList = reviewModel.contentListData;
        final bool isLoading = reviewsList.isEmpty;

        return BangumiDetailCollapsibleSection(
          padding: Padding16,
          title: "长评",
          moreLabel: "更多长评 >",
          isLoading: isLoading,
          onTapMore: () {
            Navigator.pushNamed(
              context,
              Routes.moreReviews,
              arguments: {
                "title": bangumiModel.bangumiDetails?.name,
                "reviewModel": reviewModel,
                "bangumiThemeColor": bangumiModel.bangumiThemeColor,
              },
            );
          },
          child: Builder(
            builder: (_) {
              if (reviewsList.first.reviewID == 0) {
                return const Center(child: ScalableText("该番剧暂无用户长评..."));
              }

              return Theme(
                data: ThemeData(
                  fontFamilyFallback: convertSystemFontFamily(),
                  brightness: judgeDarknessMode(context) ? Brightness.dark : null,
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: min(3, reviewsList.length),
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final ReviewInfo review = reviewsList[index];
                    final int? createdSeconds = review.createdTime;
                    final String timeText =
                      createdSeconds != null ?
                      convertDateTimeToString(
                        DateTime.fromMillisecondsSinceEpoch(createdSeconds * 1000),
                      ) :
                      '';

                    final String previewContent = review.summary
                      ?.split(quoteBBcodeRegexp)
                      .last
                      .replaceAll(bbcodeRegexp, '') ??
                      "";

                    return ListTile(
                      title: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 16,
                        children: [
                          BuildReviewAvatar(
                            avatarUri: review.userInformation?.avatarUrl,
                            userName: review.userInformation?.nickName,
                          ),

                          Expanded(
                            child: Column(
                              spacing: 6,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ScalableText(
                                  review.reviewTitle ?? '',
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),

                                // summary 被 api 限制在最大 120 长度之中
                                ScalableText(
                                  previewContent,
                                  style: const TextStyle(fontSize: 14),
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 6,
                                ),

                                Align(
                                  alignment: Alignment.centerRight,
                                  child: ScalableText(timeText),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      onTap: () {
                        Navigator.pushNamed(
                          context,
                          Routes.blog,
                          arguments: {
                            "reviewModel": reviewModel,
                            "reviewInfo": review,
                            "sourceTitle": bangumiModel.bangumiDetails?.name,
                            "themeColor": bangumiModel.bangumiThemeColor,
                          },
                        );
                      },
                    );
                  },
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class const BuildReviewAvatar({
  super.key,
  final String? avatarUri,
  final String? userName,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final double avatarSize = judgeLandscapeMode(context) ? 100 : 75;

    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      spacing: 24,
      children: [
        SizedBox(
          width: avatarSize,
          height: avatarSize,
          child: CachedImageLoader(
            imageUrl: avatarUri,
            borderDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(0),
            ),
          ),
        ),

        SizedBox(
          width: 100,
          child: ScalableText(
            userName ?? '',
            style: const TextStyle(decoration: TextDecoration.underline),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}
