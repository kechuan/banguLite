import 'package:bangu_lite/internal/utils/convert.dart';

/// 结构化番剧筛选条件，统一 API 参数组装与顶部摘要胶囊展示。
class const SortFilterQuery({
  required final int startYear,
  required final int startMonth,
  required final int endYear,
  required final int endMonth,
  final int? minRank,
  final int? maxRank,
  final double minScore = 0.0,
  final double maxScore = 10.0,
  final List<String> tags = const [],
}) {
  static const int defaultMinRank = 2;
  static const int defaultMaxRank = 99999;

  List<String> get airDateRange => [
    '>=$startYear-${convertDigitNumString(startMonth)}-01',
    '<=$endYear-${convertDigitNumString(endMonth)}-01',
  ];

  List<String> get rankRange => [
    '>=${minRank ?? defaultMinRank}',
    '<${maxRank ?? defaultMaxRank}',
  ];

  List<String> get ratingRange => [
    '>=${minScore.toStringAsFixed(1)}',
    '<${maxScore.toStringAsFixed(1)}',
  ];

  Map<String, dynamic> toApiFilter() => {
    'rank': rankRange,
    'rating': ratingRange,
    'air_date': airDateRange,
    'tag': List<String>.of(tags),
  };

  List<String> get summaryPills {
    final List<String> pills = [
      '$startYear-${convertDigitNumString(startMonth)} ~ '
      '$endYear-${convertDigitNumString(endMonth)}',
    ];

    final int effectiveMinRank = minRank ?? defaultMinRank;
    final int effectiveMaxRank = maxRank ?? defaultMaxRank;
    if (effectiveMinRank != defaultMinRank || effectiveMaxRank != defaultMaxRank) {
      final String maxLabel =
        effectiveMaxRank == defaultMaxRank ? '∞' : '$effectiveMaxRank';
      pills.add('排名 #$effectiveMinRank~$maxLabel');
    }

    final String minScoreText = minScore.toStringAsFixed(1);
    final String maxScoreText = maxScore.toStringAsFixed(1);
    if (minScoreText != '0.0' || maxScoreText != '10.0') {
      pills.add('评分 $minScoreText~$maxScoreText');
    }

    for (final tag in tags) {
      pills.add('#$tag');
    }
    return pills;
  }
}
