import 'dart:math';

import 'package:bangu_lite/bangu_lite_routes.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/extension.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/internal/utils/judge.dart';
import 'package:bangu_lite/models/informations/subjects/topic_info.dart';
import 'package:bangu_lite/models/providers/bangumi_model.dart';
import 'package:bangu_lite/models/providers/topic_model.dart';
import 'package:bangu_lite/widgets/components/bangumi_detail_collapsible_section.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class const BangumiDetailTopics({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final bangumiModel = context.read<BangumiModel>();

    return Consumer<TopicModel>(
      builder: (_, topicModel, _) {
        final List<TopicInfo> topicsList = topicModel.contentListData;
        final bool isLoading = topicsList.isEmpty;

        return BangumiDetailCollapsibleSection(
          padding: Padding12,
          title: "讨论版",
          moreLabel: "更多讨论 >",
          isLoading: isLoading,
          onTapMore: () {
            Navigator.pushNamed(
              context,
              Routes.moreTopics,
              arguments: {
                "title": bangumiModel.bangumiDetails?.name,
                "topicModel": topicModel,
                "bangumiThemeColor": bangumiModel.bangumiThemeColor,
              },
            );
          },
          child: Builder(
            builder: (_) {
              if (topicsList.first.id == 0) {
                return const Center(child: ScalableText("该番剧暂无讨论版..."));
              }

              final Color cardThemeColor =
                getDetailRenderColor(context, bangumiModel.bangumiThemeColor);

              return Theme(
                data: ThemeData(
                  fontFamilyFallback: convertSystemFontFamily(),
                  brightness: judgeDarknessMode(context) ? Brightness.dark : null,
                ),
                child: ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: min(6, topicsList.length),
                  itemBuilder: (context, index) {
                    final TopicInfo topic = topicsList[index];
                    final int? createdSeconds = topic.createdTime;
                    final String timeText =
                      createdSeconds != null ?
                      convertDateTimeToString(
                        DateTime.fromMillisecondsSinceEpoch(createdSeconds * 1000),
                      ) :
                      '';

                    return Card(
                      color: cardThemeColor,
                      child: DefaultTextStyle(
                        style: TextStyle(
                          color:
                            cardThemeColor.computeLuminance() >= 0.4 ?
                            cardThemeColor.darken(amount: 0.25) :
                            null,
                        ),
                        child: ListTile(
                          title: ScalableText(topic.contentTitle ?? ''),
                          trailing: ScalableText(timeText),
                          onTap: () {
                            Navigator.pushNamed(
                              context,
                              Routes.subjectTopic,
                              arguments: {
                                "topicModel": topicModel,
                                "topicInfo": topic,
                                "themeColor": getDetailRenderColor(
                                  context,
                                  bangumiModel.bangumiThemeColor,
                                ),
                                "sourceTitle": bangumiModel.bangumiDetails?.name,
                              },
                            );
                          },
                        ),
                      ),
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
