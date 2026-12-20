import 'dart:math';

import 'package:bangu_lite/catalogs/subject/bangumi_detail_page.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/models/providers/relation_model.dart';
import 'package:bangu_lite/widgets/components/transition_container.dart';
import 'package:bangu_lite/widgets/fragments/cached_image_loader.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class const BangumiDetailRelations({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: Padding16,
      child: Consumer<RelationModel>(
        builder: (_, relationModel, _) {
          final bool isRelationsEmpty =
            relationModel.contentListData.isEmpty ||
            relationModel.contentListData.first.sourceID == 0;

          return SizedBox(
            height: isRelationsEmpty ? 100 : 300,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 16,
              children: [
                const ScalableText(
                  "相关条目",
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),

                Expanded(
                  child: LayoutBuilder(
                    builder: (_, constraint) {
                      if (isRelationsEmpty) {
                        return const Center(
                          child: ScalableText("该番剧暂无相关条目..."),
                        );
                      }

                      final double nameBoxHeight = max(0.0, constraint.maxHeight - 200);

                      return NotificationListener<ScrollNotification>(
                        onNotification: (_) => true,
                        child: EasyRefresh(
                          child: ListView.builder(
                            shrinkWrap: true,
                            itemExtent: 200,
                            itemCount: relationModel.contentListData.length,
                            scrollDirection: Axis.horizontal,
                            itemBuilder: (_, index) {
                              final relation = relationModel.contentListData[index];

                              return Padding(
                                padding: PaddingH6,
                                child: Tooltip(
                                  message: relation.description ?? '',
                                  child: TransitionContainer(
                                    builder: (_, openAction) {
                                      return ListTile(
                                        onTap: openAction,
                                        title: SizedBox(
                                          height: 180,
                                          child: CachedImageLoader(
                                            imageUrl: relation.subjectDetail?.coverUrl,
                                          ),
                                        ),
                                        subtitle: Padding(
                                          padding: PaddingV12,
                                          child: Column(
                                            spacing: 6,
                                            children: [
                                              SizedBox(
                                                height: nameBoxHeight,
                                                child: ScalableText(
                                                  relation.subjectDetail?.name ?? '',
                                                  maxLines: 2,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              ScalableText(
                                                relation.contentTitle ?? '',
                                                style: const TextStyle(color: Colors.grey),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                    next: BangumiDetailPage(
                                      subjectID: relation.subjectDetail?.id ?? 0,
                                      injectBangumiInfoDetail: relation.subjectDetail,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
