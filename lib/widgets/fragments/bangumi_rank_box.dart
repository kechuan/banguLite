import 'dart:async';

import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/judge.dart';
import 'package:bangu_lite/models/informations/subjects/bangumi_details.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';

class const BangumiRankBox({
  super.key,
  required final BangumiDetails bangumiDetails,
  required final BoxConstraints constraint,
}) extends StatefulWidget {
  @override
  State<BangumiRankBox> createState() => _BangumiRankBoxState();
}

class _BangumiRankBoxState extends State<BangumiRankBox> {
  final ValueNotifier<bool> scoreUpdateNotifier = ValueNotifier<bool>(false);
  Timer? revealTimer;

  // 延迟输入以观察到动画
  @override
  void initState() {
    super.initState();
    revealTimer = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      scoreUpdateNotifier.value = true;
    });
  }

  @override
  void dispose() {
    revealTimer?.cancel();
    scoreUpdateNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final BangumiRating rating = widget.bangumiDetails.rating;
    final double score = rating.score;
    final int rank = rating.rank;
    final int totalVotes = rating.total;
    final List<int> countValues = [
      for (int i = 1; i <= 10; i++) rating.count['$i'] ?? 0,
    ];
    final String stdText =
      totalVotes > 0 ?
      convertRankBoxStandardDiffusion(totalVotes, countValues, score) :
      '0.000';
    final bool isDark = judgeDarknessMode(context);
    final int redChannel = (255 - (255 * (score / 10)).toInt()).clamp(0, 255);
    final int greenChannel = (255 * (score / 10).toInt()).clamp(0, 255);

    return Container(
      height: 150,
      width: widget.constraint.maxWidth,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0.4),
      ),
      child: Center(
        child: Theme(
          data: ThemeData(
            scrollbarTheme: const ScrollbarThemeData(
              thickness: WidgetStatePropertyAll(0.0),
            ),
            highlightColor: Colors.transparent,
          ),
          child: Stack(
            children: [
              Positioned(
                top: 12,
                width: widget.constraint.maxWidth,
                child: Padding(
                  padding: PaddingH12,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            spacing: 12,
                            children: [
                              ScalableText(
                                "$score",
                                style: TextStyle(
                                  color:
                                    isDark ?
                                    Colors.white :
                                    Color.fromRGBO(redChannel, greenChannel, 0, 1),
                                  fontWeight: FontWeight.bold,
                                  decoration: rank != 0 ? null : TextDecoration.lineThrough,
                                  decorationThickness: 5,
                                  decorationColor: Theme.of(context).scaffoldBackgroundColor,
                                ),
                              ),

                              ScalableText(
                                convertScoreRank(score),
                                style: const TextStyle(),
                              ),
                            ],
                          ),

                          Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: ScalableText(
                              rank != 0 ?
                                'Rank ${convertSubjectType(widget.bangumiDetails.type)} #$rank' :
                                "Rank ${convertSubjectType(widget.bangumiDetails.type)} #-",
                            ),
                          ),
                        ],
                      ),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          ScalableText("标准差 $stdText"),
                          ScalableText(
                            "$totalVotes vote(s)",
                            style: const TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: 10,
                  itemExtent: widget.constraint.maxWidth / 10,
                  physics: const NeverScrollableScrollPhysics(),
                  itemBuilder: (_, index) {
                    final int scoreVotes = rating.count['${index + 1}'] ?? 0;
                    final double currentRankRatio =
                      totalVotes > 0 ? scoreVotes / totalVotes : 0;

                    return Tooltip(
                      verticalOffset: -24,
                      triggerMode: TooltipTriggerMode.tap,
                      message: "$scoreVotes vote(s), ${(currentRankRatio * 100).toStringAsFixed(2)}%",
                      child: Padding(
                        padding: PaddingH6,
                        child: Stack(
                          alignment: Alignment.bottomCenter,
                          children: [
                            ValueListenableBuilder<bool>(
                              valueListenable: scoreUpdateNotifier,
                              builder: (_, updateFlag, _) {
                                return AnimatedContainer(
                                  duration: const Duration(milliseconds: 300),
                                  height: updateFlag ? (150 * currentRankRatio).clamp(0, 90).toDouble() : 0,
                                  color: Theme.of(context).scaffoldBackgroundColor,
                                );
                              },
                            ),

                            ScalableText(
                              "${index + 1}",
                              style: TextStyle(
                                fontSize: 10,
                                color: currentRankRatio > 0.2 ? Colors.white : Colors.black,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
