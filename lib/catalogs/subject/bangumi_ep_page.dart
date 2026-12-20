import 'dart:math';

import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/custom_bbcode_tag.dart';
import 'package:bangu_lite/internal/lifecycle.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/informations/subjects/comment_details.dart';
import 'package:bangu_lite/models/informations/subjects/eps_info.dart';
@FFAutoImport()
import 'package:bangu_lite/models/providers/ep_model.dart';
import 'package:bangu_lite/widgets/components/custom_bbcode_text.dart';
import 'package:bangu_lite/widgets/components/general_replied_line.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_content_appbar.dart';
import 'package:bangu_lite/widgets/fragments/comment_filter.dart';
import 'package:bangu_lite/widgets/fragments/ep_comments_progress_slider.dart';
import 'package:bangu_lite/widgets/fragments/ep_toggle_panel.dart';
import 'package:bangu_lite/widgets/fragments/error_load_prompt.dart';
import 'package:bangu_lite/widgets/fragments/refresh_indicator.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:bangu_lite/widgets/fragments/skeleton_tile_template.dart';
import 'package:bangu_lite/widgets/views/ep_comments_view.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:ff_annotation_route_core/ff_annotation_route_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:sliver_tools/sliver_tools.dart';

typedef EpScrollMetrics = ({
  double offset,
  double startOffset,
  double opacityDegree,
  double commentProgress,
});

@FFRoute(name: '/subjectEp')
class const BangumiEpPage({
  super.key,
  required final EpModel epModel,
  final Color? bangumiThemeColor,
  final int? referPostContentID,
}) extends StatefulWidget {
  @override
  State<BangumiEpPage> createState() => _BangumiEpPageState();
}

class _BangumiEpPageState extends LifecycleRouteState<BangumiEpPage> {
  final ScrollController scrollViewController = ScrollController();
  final GlobalKey epInfoKey = GlobalKey();
  final ValueNotifier<EpScrollMetrics> scrollMetricsNotifier =
    ValueNotifier<EpScrollMetrics>((
      offset: 0.0,
      startOffset: 300.0 + (2 * kToolbarHeight),
      opacityDegree: 0.0,
      commentProgress: 0.0,
    ));

  @override
  void initState() {
    super.initState();
    widget.epModel.getEpsInformation(offset: widget.epModel.selectedEp ~/ 100);
    scrollViewController.addListener(handleScroll);
  }

  @override
  void dispose() {
    scrollViewController.removeListener(handleScroll);
    scrollViewController.dispose();
    scrollMetricsNotifier.dispose();
    super.dispose();
  }

  double resolveStartOffset() {
    final double infoHeight = epInfoKey.currentContext?.size?.height ?? 300.0;
    return max(1.0, infoHeight + (2 * kToolbarHeight));
  }

  void handleScroll() {
    if (!mounted || !scrollViewController.hasClients) return;

    final double offset = scrollViewController.position.pixels;
    final double maxScrollExtent = scrollViewController.position.maxScrollExtent;
    final double startOffset = resolveStartOffset();
    final double opacityDegree = (offset / startOffset).clamp(0.0, 0.6);
    final double scrollableRange = maxScrollExtent - startOffset;
    final double progress =
      scrollableRange > 0 ?
      ((offset - startOffset) / scrollableRange).clamp(0.0, 1.0) :
      0.0;

    final EpScrollMetrics previous = scrollMetricsNotifier.value;
    if (
      previous.offset == offset &&
      previous.startOffset == startOffset &&
      previous.opacityDegree == opacityDegree &&
      previous.commentProgress == progress
    ) {
      return;
    }

    scrollMetricsNotifier.value = (
      offset: offset,
      startOffset: startOffset,
      opacityDegree: opacityDegree,
      commentProgress: progress,
    );
  }

  void handleProgressSliderChanged(double progress) {
    if (!scrollViewController.hasClients) return;

    final double startOffset = scrollMetricsNotifier.value.startOffset;
    final double maxScrollExtent = scrollViewController.position.maxScrollExtent;
    final double scrollableRange = maxScrollExtent - startOffset;
    if (scrollableRange <= 0) return;

    final double clampedProgress = progress.clamp(0.0, 1.0);
    final double targetOffset =
      (clampedProgress * scrollableRange + startOffset).clamp(0.0, maxScrollExtent);
    scrollViewController.jumpTo(targetOffset);
  }

  @override
  Widget build(BuildContext context) {
    final EpModel epModel = widget.epModel;

    return ChangeNotifierProvider.value(
      value: epModel,
      builder: (context, _) {
        return EasyRefresh.builder(
          header: const TextHeader(),
          childBuilder: (_, physics) {
            return Theme(
              data: ThemeData(
                brightness: Theme.brightnessOf(context),
                colorSchemeSeed: getDetailRenderColor(context, widget.bangumiThemeColor),
                fontFamilyFallback: convertSystemFontFamily(),
              ),
              child: Scaffold(
                body: Selector<EpModel, num>(
                  selector: (_, model) => model.selectedEp,
                  shouldRebuild: (previous, next) => previous != next,
                  builder: (_, selectedEp, commentDetailChild) {
                    return Padding(
                      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
                      child: Stack(
                        alignment: Alignment.bottomCenter,
                        children: [
                          Positioned.fill(
                            child: CustomScrollView(
                              controller: scrollViewController,
                              physics: physics,
                              slivers: [
                                Selector<EpModel, EpsInfo?>(
                                  selector: (_, model) => model.epsData[model.selectedEp],
                                  shouldRebuild: (previous, next) => previous != next,
                                  builder: (_, currentEpInfoData, _) {
                                    return MultiSliver(
                                      pushPinnedChildren: true,
                                      children: [
                                        SliverPinnedHeader(
                                          child: SafeArea(
                                            bottom: false,
                                            child: EpPageAppBar(
                                              currentEpInfoData: currentEpInfoData,
                                              selectedEp: selectedEp,
                                            ),
                                          ),
                                        ),

                                        EpInfo(
                                          key: epInfoKey,
                                          epsInfo: epModel.epsData,
                                          selectedEp: selectedEp,
                                        ),
                                      ],
                                    );
                                  },
                                ),

                                MultiSliver(
                                  pushPinnedChildren: true,
                                  children: [
                                    SliverPinnedHeader(
                                      child: EpStickyControlHeader(
                                        selectedEp: selectedEp,
                                        scrollMetricsNotifier: scrollMetricsNotifier,
                                        onProgressChanged: handleProgressSliderChanged,
                                      ),
                                    ),

                                    commentDetailChild!,
                                  ],
                                ),
                              ],
                            ),
                          ),

                          EpBottomFloatingAppBar(
                            selectedEp: selectedEp,
                            scrollMetricsNotifier: scrollMetricsNotifier,
                          ),
                        ],
                      ),
                    );
                  },
                  child: EpCommentPageDetails(
                    bangumiThemeColor: widget.bangumiThemeColor,
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class const EpPageAppBar({
  super.key,
  required final EpsInfo? currentEpInfoData,
  required final num selectedEp,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BangumiContentAppbar(
      contentID: currentEpInfoData?.epID,
      titleText: convertCollectionName(currentEpInfoData, selectedEp),
      webUrl: BangumiWebUrls.ep(currentEpInfoData?.epID ?? 0),
      postCommentType: PostCommentType.replyEpComment,
      surfaceColor: Theme.of(context).colorScheme.surface.withValues(alpha: 0.6),
    );
  }
}

class const EpStickyControlHeader({
  super.key,
  required final num selectedEp,
  required final ValueNotifier<EpScrollMetrics> scrollMetricsNotifier,
  required final ValueChanged<double> onProgressChanged,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final EpModel epModel = context.read<EpModel>();

    return ValueListenableBuilder<EpScrollMetrics>(
      valueListenable: scrollMetricsNotifier,
      builder: (context, metrics, _) {
        final bool isPinnedExpanded = metrics.opacityDegree >= 0.6;

        return Padding(
          padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            color: getCurrentThemeColor(context).withValues(alpha: metrics.opacityDegree),
            height: isPinnedExpanded ? 120 : 60,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                Selector<EpModel, int>(
                  selector: (_, model) => model.epsData.length,
                  shouldRebuild: (previous, next) => previous != next,
                  builder: (_, totalEps, _) {
                    return SizedBox(
                      height: 60,
                      child: EpTogglePanel(
                        currentEp: selectedEp,
                        totalEps: epModel.epsData.length,
                      ),
                    );
                  },
                ),

                AnimatedSize(
                  duration: const Duration(milliseconds: 300),
                  child: SizedBox(
                    height: isPinnedExpanded ? 60 : 0,
                    child: EpCommentsProgressSlider(
                      commnetProgress: metrics.commentProgress,
                      offstage: !isPinnedExpanded,
                      onChanged: onProgressChanged,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class const EpBottomFloatingAppBar({
  super.key,
  required final num selectedEp,
  required final ValueNotifier<EpScrollMetrics> scrollMetricsNotifier,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<EpScrollMetrics>(
      valueListenable: scrollMetricsNotifier,
      builder: (_, metrics, appbar) {
        return AnimatedPositioned(
          duration: const Duration(milliseconds: 300),
          bottom: metrics.offset <= metrics.startOffset ? -60 : 0,
          height: 60,
          width: MediaQuery.sizeOf(context).width,
          child: appbar!,
        );
      },
      child: Selector<EpModel, EpsInfo?>(
        selector: (_, model) => model.epsData[model.selectedEp],
        shouldRebuild: (previous, next) => previous != next,
        builder: (_, currentEpInfoData, _) {
          return EpPageAppBar(
            currentEpInfoData: currentEpInfoData,
            selectedEp: selectedEp,
          );
        },
      ),
    );
  }
}

class const EpInfo({
  super.key,
  required final Map<num, EpsInfo> epsInfo,
  required final num selectedEp,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    if (epsInfo.isEmpty) {
      return const Skeletonizer(
        child: SkeletonListTileTemplate(),
      );
    }

    final EpsInfo? selectedInfo = epsInfo[selectedEp];
    final String titleText = selectedInfo?.nameCN ?? selectedInfo?.name ?? '';
    final String airDateText = selectedInfo?.airDate ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          title: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [
              ScalableText(titleText),
              ScalableText(
                airDateText,
                style: const TextStyle(fontSize: 14, color: Colors.grey),
              ),
            ],
          ),
        ),

        Padding(
          padding: Padding12,
          child: AdapterBBCodeText(
            data: selectedInfo?.description ?? "",
            stylesheet: appDefaultBBStyleSheet(context, selectableText: true),
          ),
        ),
      ],
    );
  }
}

class const EpCommentPageDetails({
  super.key,
  final Color? bangumiThemeColor,
}) extends StatefulWidget {
  @override
  State<EpCommentPageDetails> createState() => _EpCommentPageDetailsState();
}

class _EpCommentPageDetailsState extends State<EpCommentPageDetails> {
  final ValueNotifier<BangumiCommentRelatedType> commentSurfTypeNotifier =
    ValueNotifier<BangumiCommentRelatedType>(BangumiCommentRelatedType.normal);

  Future<void>? epCommentFuture;
  num? lastTrackedEp;

  @override
  void initState() {
    super.initState();
    final epModel = context.read<EpModel>();
    epModel.bangumiThemeColor = widget.bangumiThemeColor;
    lastTrackedEp = epModel.selectedEp;
    epCommentFuture = epModel.loadEpComment();
  }

  @override
  void dispose() {
    commentSurfTypeNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Selector<EpModel, (num, List<EpCommentDetails>?)>(
      selector: (_, epModel) => (
        epModel.selectedEp,
        epModel.epCommentData[epModel.selectedEp],
      ),
      builder: (_, epSnapshot, _) {
        final (currentEp, originalCommentList) = epSnapshot;
        final epModel = context.read<EpModel>();

        if (lastTrackedEp != currentEp) {
          lastTrackedEp = currentEp;
          epCommentFuture = epModel.loadEpComment();
        }

        return FutureBuilder<void>(
          future: epCommentFuture,
          builder: (_, snapshot) {
            if (snapshot.hasError) {
              return SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: ErrorLoadPrompt(
                    message: snapshot.error,
                    onRetryAction: () {
                      setState(() {
                        epCommentFuture = epModel.loadEpComment();
                      });
                    },
                  ),
                ),
              );
            }

            final bool isCommentLoading =
              originalCommentList == null || originalCommentList.isEmpty;

            return SliverPadding(
              padding: const EdgeInsets.only(bottom: 50),
              sliver: Skeletonizer.sliver(
                enabled: isCommentLoading,
                child: ValueListenableBuilder<BangumiCommentRelatedType>(
                  valueListenable: commentSurfTypeNotifier,
                  builder: (_, commentSurfType, _) {
                    final bool isEmptySentinel =
                      !isCommentLoading &&
                      originalCommentList.first == EpCommentDetails.empty();

                    final List<EpCommentDetails> displayComments =
                      (isCommentLoading || isEmptySentinel) ?
                      const [] :
                      filterCommentList(commentSurfType, originalCommentList);

                    final int itemCount =
                      isCommentLoading ?
                      3 :
                      (isEmptySentinel ? 2 : displayComments.length + 1);

                    return SliverList.separated(
                      itemCount: itemCount,
                      itemBuilder: (_, epCommentIndex) {
                        if (isCommentLoading) {
                          return const SkeletonListTileTemplate(scaleType: ScaleType.medium);
                        }

                        if (epCommentIndex == 0) {
                          return GeneralRepliedLine(
                            repliedCount: isEmptySentinel ? 0 : displayComments.length,
                            commentFilterTypeNotifier: commentSurfTypeNotifier,
                            onCommentFilter: (_) {},
                          );
                        }

                        if (isEmptySentinel) {
                          return const Center(
                            child: Padding(
                              padding: EdgeInsets.only(top: 64),
                              child: ScalableText("该集数暂无人评论..."),
                            ),
                          );
                        }

                        return MultiProvider(
                          providers: [
                            Provider<EpCommentDetails>.value(
                              value: displayComments[epCommentIndex - 1],
                            ),
                            Provider<EpCommentViewConfig>.value(
                              value: EpCommentViewConfig(
                                contentID:
                                  epModel.injectEpID != 0 ?
                                  epModel.injectEpID :
                                  (epModel.epsData[epModel.selectedEp]?.epID ?? 0),
                                postCommentType: PostCommentType.replyEpComment,
                              ),
                            ),
                          ],
                          child: const EpCommentView(),
                        );
                      },
                      separatorBuilder: (_, _) => Divider(
                        color: widget.bangumiThemeColor,
                      ),
                    );
                  },
                ),
              ),
            );
          },
        );
      },
    );
  }
}
