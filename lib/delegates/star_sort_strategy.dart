// 定义排序策略抽象类
import 'package:bangu_lite/internal/bangumi_define/content_status_const.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/informations/local/star_details.dart';

abstract class SortStrategy {
  const SortStrategy();

  num getSort(StarBangumiDetails details);
  String generateHeaderText(num counter);
  SortType get currentSort;
}

/// 计算按有序分组起点下标切分后的每组条目数量。
List<int> calculateGroupCounts(Map<String, int> groups, int total) {
  final List<int> indices = groups.values.toList()..add(total);
  return List.generate(groups.length, (i) => indices[i + 1] - indices[i]);
}

// 播出时间排序策略
class AirDateSortStrategy extends SortStrategy {
  const AirDateSortStrategy();

  @override
  int getSort(StarBangumiDetails details) => 
  convertDateTime(details.airDate).millisecondsSinceEpoch;

  @override
  String generateHeaderText(num airTimestamp) {

    final DateTime convertTime = DateTime.fromMillisecondsSinceEpoch(airTimestamp.toInt());

    final season = getSeasonRange(convertTime.month);

    return '${convertTime.year}年 ${season.seasonText}';
  }

  @override
  SortType get currentSort => SortType.airDate;
}

// 更新时间排序策略
class UpdateTimeSortStrategy extends SortStrategy {
  const UpdateTimeSortStrategy();

  @override
  int getSort(StarBangumiDetails details) {

    int resultWeekDate = 0;

    DateTime finishedTime = convertDateTime(details.finishedDate);

    //已完结
    if (DateTime.now().compareTo(finishedTime) > 0) return resultWeekDate;

    WeekDay.values.any((currentDay) {

      if (currentDay.dayText == details.airWeekday?.substring(2, 3)) {
        resultWeekDate = currentDay.dayIndex; //覆盖才有用 太奇怪了
        return true;
      }

      return false;

    });

    return resultWeekDate;

  }

  @override
  String generateHeaderText(num weekday) {

    String resultText = "";

    WeekDay.values.any((currentDay) {

      if (currentDay.dayIndex == weekday) {
        resultText = currentDay.dayText;
        return true;
      }

      return false;

    });

    return resultText.isEmpty ? '已完结' : '星期$resultText';
  }

  @override
  SortType get currentSort => SortType.updateTime;
}

// 收藏时间排序策略
class JoinTimeSortStrategy extends SortStrategy {
  const JoinTimeSortStrategy();

  @override
  int getSort(StarBangumiDetails details) => 
  convertDateTime(details.joinDate).millisecondsSinceEpoch;

  @override
  String generateHeaderText(num joinms) {

    final DateTime convertTime = DateTime.fromMillisecondsSinceEpoch(joinms.toInt());

    final season = getSeasonRange(convertTime.month, currentTime: true);
    return '${convertTime.year}年 ${season.seasonText}';
  }

  @override
  SortType get currentSort => SortType.joinTime;
}

//评分信息排序 
class ScoreSortStrategy extends SortStrategy {
  const ScoreSortStrategy();

  @override
  num getSort(StarBangumiDetails details) {
    return details.score ?? 0.0;
  }

  @override
  String generateHeaderText(num score) {
    double resultScore = score.toDouble();
    String resultRankText = convertScoreRank(resultScore);

    ScoreRank.values.any((currentRank) {
      if (currentRank.rankText == resultRankText) {
        resultScore = currentRank.score;
        return true;
      }

      return false;
    });

    return "$resultRankText $resultScore +";
  }

  @override
  SortType get currentSort => SortType.score;
}

//排名信息排序 
class RankSortStrategy extends SortStrategy {
  const RankSortStrategy();

  @override
  int getSort(StarBangumiDetails details) => details.rank ?? 0;

  @override
  String generateHeaderText(num rank) {
    if (rank <= 500) return "Rank 500 -";
    return "Rank ${rank ~/ 500 * 500} +";
  }

  @override
  SortType get currentSort => SortType.rank;
}

// 收藏时间排序策略
class SurfTimeSortStrategy extends SortStrategy {
  const SurfTimeSortStrategy();

  @override
  int getSort(StarBangumiDetails details) => 
  convertDateTime(details.joinDate).millisecondsSinceEpoch;

  @override
  String generateHeaderText(num joinms) {

    final DateTime convertTime = DateTime.fromMillisecondsSinceEpoch(joinms.toInt());

    return '${convertTime.year}-${convertTime.month}-${convertTime.day}';

  }

  @override
  SortType get currentSort => SortType.joinTime;
}
