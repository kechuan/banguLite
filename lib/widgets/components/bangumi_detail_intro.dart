import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/informations/subjects/bangumi_details.dart';
import 'package:bangu_lite/models/informations/subjects/eps_info.dart';
import 'package:bangu_lite/models/providers/bangumi_model.dart';
import 'package:bangu_lite/models/providers/ep_model.dart';
import 'package:bangu_lite/widgets/components/bangumi_detail_eps.dart';
import 'package:bangu_lite/widgets/components/bangumi_detail_images.dart';
import 'package:bangu_lite/widgets/components/bangumi_detail_infobox.dart';
import 'package:bangu_lite/widgets/components/bangumi_detail_tags.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_rank_box.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:bangu_lite/widgets/fragments/star_button.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

class const BangumiDetailIntro({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Selector<BangumiModel, (BangumiDetails?, Color?)>(
      selector: (_, bangumiModel) => (
        bangumiModel.bangumiDetails,
        bangumiModel.bangumiThemeColor,
      ),
      builder: (_, detailSnapshot, _) {
        final (bangumiDetails, bangumiThemeColor) = detailSnapshot;
        final BangumiDetails resolvedDetails = bangumiDetails ?? BangumiDetails();

        return MediaQuery.orientationOf(context) == Orientation.portrait ?
          IntroPortrait(
            bangumiDetails: resolvedDetails,
            bangumiThemeColor: bangumiThemeColor,
          ) :
          IntroLandscape(
            bangumiDetails: resolvedDetails,
            bangumiThemeColor: bangumiThemeColor,
          );
      },
    );
  }
}

/// 竖屏/横屏共用的条目标题与别称复制项。
class const SubjectTitleTile({
  super.key,
  required final BangumiDetails bangumiDetails,
  final Widget? trailing,
  final int? subtitleMaxLines,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final String name = bangumiDetails.name ?? '';
    final String alias = bangumiDetails.airInfo.alias ?? '';

    return ListTile(
      onTap: () {
        Clipboard.setData(ClipboardData(text: name));
        fadeToaster(
          color: getCurrentThemeColor(context),
          context: context,
          message: "标题已复制,长按复制别称",
        );
      },
      onLongPress: () {
        Clipboard.setData(ClipboardData(text: alias));
        fadeToaster(
          color: getCurrentThemeColor(context),
          context: context,
          message: "别称已复制",
        );
      },
      title: ScalableText(
        name,
        style: const TextStyle(fontSize: 18),
      ),
      subtitle: ScalableText(
        alias,
        maxLines: subtitleMaxLines,
        overflow: subtitleMaxLines != null ? TextOverflow.ellipsis : null,
      ),
      trailing: trailing,
    );
  }
}

class const IntroPortrait({
  super.key,
  required final BangumiDetails bangumiDetails,
  final Color? bangumiThemeColor,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final BangumiAirInfo airInfo = bangumiDetails.airInfo;

    return Column(
      spacing: 12,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 2,
              child: FittedBox(
                child: BuildDetailImages(
                  imageName: bangumiDetails.name,
                  imageID: bangumiDetails.id,
                  detailImageUrl: bangumiDetails.coverUrl,
                ),
              ),
            ),

            Expanded(
              flex: 3,
              child: Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SubjectTitleTile(
                      bangumiDetails: bangumiDetails,
                      subtitleMaxLines: 2,
                    ),

                    BuildInfoBox(
                      informationList: bangumiDetails.informationList,
                      type: bangumiDetails.type,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        StarButton(
          bangumiDetails: bangumiDetails,
          bangumiThemeColor: bangumiThemeColor,
        ),

        LayoutBuilder(
          builder: (_, constraint) {
            return BangumiRankBox(
              constraint: constraint,
              bangumiDetails: bangumiDetails,
            );
          },
        ),

        InkResponse(
          onTap: () {
            showModalBottomSheet<void>(
              backgroundColor: getDetailRenderColor(context, bangumiThemeColor).withValues(alpha: 0.8),
              constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width),
              context: context,
              builder: (_) {
                return MultiProvider(
                  providers: [
                    ChangeNotifierProvider.value(value: context.read<BangumiModel>()),
                    ChangeNotifierProvider.value(value: context.read<EpModel>()),
                  ],
                  child: EasyRefresh(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: BuildEps(
                          subjectID: bangumiDetails.id ?? 0,
                          subjectName: bangumiDetails.name,
                          informationList: bangumiDetails.informationList,
                          portialMode: true,
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
          child: SizedBox(
            height: 50,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0.6),
              ),
              child: Padding(
                padding: PaddingH12,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const ScalableText("放送详情"),

                    Row(
                      children: [
                        Selector<EpModel, int>(
                          selector: (_, epModel) => epModel.epsData.length,
                          shouldRebuild: (previous, next) => previous != next,
                          builder: (_, epCount, _) {
                            final epModel = context.read<EpModel>();

                            if (
                              epModel.epsData.isEmpty ||
                              epModel.epsData.values.first == EpsInfo.empty()
                            ) {
                              return ScalableText(
                                "暂无数据",
                                style: TextStyle(color: Colors.grey.withValues(alpha: 0.8)),
                              );
                            }

                            if (
                              airInfo.airWeekday == null ||
                              convertAiredEps(airInfo.airDate) >= epCount ||
                              epCount > 500
                            ) {
                              return ScalableText("共$epCount集");
                            }

                            final int airedEps = epModel.computeAiredEps();
                            return ScalableText("$airedEps/$epCount");
                          },
                        ),

                        const Padding(
                          padding: EdgeInsets.only(left: 6),
                          child: Icon(Icons.arrow_forward_ios, size: 16),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        ConstrainedBox(
          constraints: const BoxConstraints.tightFor(width: double.infinity),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: BuildTags(tagsList: bangumiDetails.tagsList),
          ),
        ),
      ],
    );
  }
}

class const IntroLandscape({
  super.key,
  required final BangumiDetails bangumiDetails,
  final Color? bangumiThemeColor,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      spacing: 12,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          spacing: 6,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: FittedBox(
                child: BuildDetailImages(
                  detailImageUrl: bangumiDetails.coverUrl,
                  imageID: bangumiDetails.id,
                  imageName: bangumiDetails.name,
                ),
              ),
            ),

            Expanded(
              flex: 3,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  spacing: 12,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SubjectTitleTile(
                      bangumiDetails: bangumiDetails,
                      trailing: SizedBox(
                        width: 120,
                        child: StarButton(
                          bangumiDetails: bangumiDetails,
                          bangumiThemeColor: bangumiThemeColor,
                        ),
                      ),
                    ),

                    Row(
                      children: [
                        BuildInfoBox(
                          informationList: bangumiDetails.informationList,
                          type: bangumiDetails.type,
                        ),

                        const Spacer(),

                        BangumiRankBox(
                          bangumiDetails: bangumiDetails,
                          constraint: const BoxConstraints(minWidth: 300, maxWidth: 400),
                        ),
                      ],
                    ),

                    BuildEps(
                      subjectID: bangumiDetails.id ?? 0,
                      subjectName: bangumiDetails.name,
                      informationList: bangumiDetails.informationList,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        const Padding(
          padding: PaddingH12,
          child: ScalableText(
            "标签",
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
        ),

        Padding(
          padding: PaddingH12,
          child: BuildTags(tagsList: bangumiDetails.tagsList),
        ),
      ],
    );
  }
}
