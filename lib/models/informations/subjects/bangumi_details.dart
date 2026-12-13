
import 'dart:math';

import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/judge.dart';
import 'package:bangu_lite/models/informations/local/star_details.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

const excludeTagsList = [
  "日本", "TV", "WEB"
];

class const BangumiRating({
  final int total = 0,
  final double score = 0.0,
  final int rank = 0,
  final Map<String, int> count = const {},
});

class const BangumiAirInfo({
  final String? airDate,
  final String? airWeekday,
  final int? eps,
  final String? alias,
});

///打开 subjectID 之后对应的details信息返回
class BangumiDetails
{

  int? id;
  int? type;

  String? coverUrl;
  String? name;

  ///深详细信息独有的信息
  ///无论是 v0/v1 的 calendar 都没有 返回有效的summary信息
  ///因此作为深信息获取的评判标准
  String? summary;

  Map<String, dynamic> informationList = {};
  Map<String, int> tagsList = {};

  Map<String, dynamic> ratingList = 
    {
      "total": 0,
      "score": 0.0,
      "rank": 0,
      //""
      "count": {},
    };

  /// 强类型评分视图，避免直接对弱类型 Map 做隐式类型假设
  BangumiRating get rating 
  {
    final countData = ratingList["count"];
    final Map<String, int> countMap;

    if (countData is Map) {
      countMap = {
        for (final entry in countData.entries)
          if (entry.value is num) entry.key.toString(): (entry.value as num).toInt(),
      };

      if (countMap.isEmpty) {
        countMap.addAll({
          for(int i in List.generate(10, (x) => x+1)) "$i": 0
        });
      }
    }

    else if (countData is List) {
      countMap = {
        for (int index = 0; index < countData.length; index++)
          if (countData[index] is num) '${index + 1}': (countData[index] as num).toInt(),
      };
    }

    else {
      countMap = const {};
    }

    return BangumiRating(
      total: (ratingList["total"] as num?)?.toInt() ?? 0,
      score: (ratingList["score"] as num?)?.toDouble() ?? 0.0,
      rank: (ratingList["rank"] as num?)?.toInt() ?? 0,
      count: countMap,
    );
  }

  /// 强类型放送信息视图
  BangumiAirInfo get airInfo => BangumiAirInfo(
    airDate: informationList["air_date"]?.toString(),
    airWeekday: informationList["air_weekday"]?.toString(),
    eps: (informationList["eps"] as num?)?.toInt(),
    alias: informationList["alias"]?.toString(),
  );

}

Map<String, List<BangumiDetails>> loadCalendarData(Response bangumiCalendarResponse, {bool? animeFilter}) {

  Map<String, List<BangumiDetails>> weekCalender = {};
  List<BangumiDetails> popularInSeasonBangumis = [];

  if (bangumiCalendarResponse.data != null) {

    List<dynamic> calendarData = bangumiCalendarResponse.data;

    for (Map currentDayBangumis in calendarData){
      //debugPrint("timestamp: outside ${currentDayBangumis.runtimeType}");

      List<BangumiDetails> weekdayBangumis = [];

      List currentDayBangumiList = currentDayBangumis["items"];

      for (Map<String, dynamic> currentBangumi in currentDayBangumiList){

        if (animeFilter == true) {
          if (!animationFilter(currentBangumi)) continue;
        }

        final bangumiDetails = loadDetailsData(currentBangumi);

        //本季热番判定标准
        if (
        //应季
        judgeInSeasonBangumi(currentBangumi["air_date"]) &&
          //高分
          bangumiDetails.ratingList["score"] > 7.0 && 
          //样本量不必太低
          bangumiDetails.ratingList["total"] > (judgeTransitionalSeason() ? 10 : 25)
        ) {
          popularInSeasonBangumis.add(bangumiDetails);
        }

        weekdayBangumis.add(bangumiDetails);

      }

      //debugPrint("${currentDayBangumis["weekday"]["cn"]}: ${weekdayBangumis.length} ");

      weekCalender.addAll({
        currentDayBangumis["weekday"]["cn"]:weekdayBangumis //星期X: 当日番剧添加
      });

    }

    weekCalender.addAll({
      "最热门":popularInSeasonBangumis
    });

  }

  return weekCalender;
}


List<BangumiDetails> loadSearchData(Map<String, dynamic> bangumiData, {bool? animateFilter}) {
  final List<BangumiDetails> searchResult = [];
  final List<dynamic> bangumiList = (bangumiData["data"] as List<dynamic>?) ?? const [];

  for (final dynamic item in bangumiList) {
    if (item is! Map) continue;
    final Map<dynamic, dynamic> currentBangumi = item;

    if (animateFilter == true) {
      if (!animationFilter(currentBangumi)) {
        continue;
      }
    }

    final BangumiDetails bangumiDetail = BangumiDetails();
    final String nameCn = currentBangumi["name_cn"]?.toString() ?? "";
    final String rawName = currentBangumi["name"]?.toString() ?? "";

    bangumiDetail.name = convertAmpsSymbol(nameCn.isEmpty ? rawName : nameCn);
    bangumiDetail.id = (currentBangumi["id"] as num?)?.toInt();
    bangumiDetail.type = (currentBangumi["type"] as num?)?.toInt();
    bangumiDetail.coverUrl =
      currentBangumi["images"]?["large"]?.toString() ??
      currentBangumi["image"]?.toString();

    // 仅用于列表/预注入的 tag 展现（刻意保留 summary 为 null，确保进入详情页仍拉取完整条目数据）
    final List<dynamic> metaTags = (currentBangumi["meta_tags"] as List<dynamic>?) ?? const [];
    for (final dynamic currentTagName in metaTags) {
      final String tagName = currentTagName.toString();
      if (!excludeTagsList.contains(tagName)) {
        bangumiDetail.tagsList[tagName] = 0;
      }
    }

    final String airDate = currentBangumi["date"]?.toString() ?? "";
    String? airWeekday;
    final dynamic infobox = currentBangumi["infobox"];
    if (infobox is List) {
      for (final dynamic entry in infobox) {
        if (entry is Map && entry["key"] == "放送星期" && entry["value"] != null) {
          airWeekday = entry["value"].toString();
          break;
        }
      }
    }
    if (airWeekday == null && airDate.isNotEmpty) {
      final int? weekday = DateTime.tryParse(airDate)?.weekday;
      final String? dayText = weekday != null ?
        WeekDay.values.elementAtOrNull(weekday - 1)?.dayText :
        null;
      if (dayText != null) {
        airWeekday = '星期$dayText';
      }
    }

    bangumiDetail.informationList = {
      "air_date": airDate,
      "eps": currentBangumi["total_episodes"] ?? currentBangumi["eps"] ?? 0,
      "alias": nameCn.isNotEmpty ? rawName : "",
      "air_weekday": ?airWeekday,
    };

    final Map<dynamic, dynamic>? rawRating = currentBangumi["rating"] as Map<dynamic, dynamic>?;
    bangumiDetail.ratingList = {
      "total": rawRating?["total"] ?? 0,
      "score": rawRating?["score"] ?? 0.0,
      "rank": rawRating?["rank"] ?? 0,
      "count": convertRankList(rawRating?["count"] ?? const []),
    };

    searchResult.add(bangumiDetail);
  }

  return searchResult;
}

Map<String, List<BangumiDetails>> searchDataAdapter(
  List<BangumiDetails> bangumiSearchDetailsList,
) {

  final Map<String, List<BangumiDetails>> searchWeekList = 
    {
      "星期一":[],
      "星期二":[],
      "星期三":[],
      "星期四":[],
      "星期五":[],
      "星期六":[],
      "星期日":[],
      "最热门":[]
    };

  for (BangumiDetails currentBangumi in bangumiSearchDetailsList)
  {

    int weekday = DateTime.tryParse(currentBangumi.informationList["air_date"] ?? "")?.weekday ?? 0;

    if (weekday != 0) 
    {
      searchWeekList.values.elementAt(weekday - 1).add(currentBangumi);
    }

    if (
    currentBangumi.ratingList["score"] > 7.0 && 
      currentBangumi.ratingList["total"] > 500
    )
    {
      searchWeekList["最热门"]!.add(currentBangumi);
    }

  }

  return searchWeekList;

}

BangumiDetails loadDetailsData(Map<String, dynamic> bangumiData, {bool detailFlag = false}) {

  final BangumiDetails bangumiDetails = BangumiDetails();

  bangumiDetails.coverUrl = bangumiData["images"]?["large"];
  bangumiDetails.summary = bangumiData["summary"];

  bangumiDetails.name = convertAmpsSymbol(
    (bangumiData["nameCN"] ?? bangumiData["name_cn"]).isNotEmpty ? 
    (bangumiData["nameCN"] ?? bangumiData["name_cn"]) : 
    bangumiData["name"]
  );

  bangumiDetails.id = bangumiData["id"];
  bangumiDetails.type = bangumiData["type"];

  bangumiDetails.ratingList = 
  {
    "rank": bangumiData["rating"]?["rank"] ?? bangumiData["rank"] ?? 0, //返回的是一个数值0
    "total": bangumiData["rating"]?["total"] ?? 0,
    "score": bangumiData["rating"]?["score"] ?? 0.0,

    // v0 v1的数据返回不同 
    // v0(主页信息) 为倒序map v0 实际信息 却是正序map
    // v1(relation信息)则是正序List
    "count": convertRankList(bangumiData["rating"]?["count"] ?? [])

  };

  bangumiDetails.informationList = 
  {
    "air_date":bangumiData["air_date"],
    "air_weekday":'星期${WeekDay.values.elementAtOrNull((bangumiData["air_weekday"] ?? 1) - 1)?.dayText}',
    "alias":bangumiData["name"],
  };

  //info collect

  if (detailFlag) 
  {
    bangumiDetails.informationList = 
    {
      //"eps":bangumiData["eps"] == 0 ? bangumiData["total_episodes"] : bangumiData["eps"],
      "eps":bangumiData["total_episodes"],
      "alias":bangumiData["name_cn"].isNotEmpty ? bangumiData["name"] : "",
      "air_date": bangumiData["date"].toString()
    };

    for (Map currentInformation in bangumiData["infobox"])
    {

      if (
      currentInformation["key"] != "放送星期" &&
        currentInformation["key"] != "放送开始"
      ) 
      {
        continue;
      }

      switch (currentInformation["key"])
      {

        case "放送星期":
        {
          bangumiDetails.informationList.addAll(
          {
            "air_weekday": currentInformation["value"].toString()
          }
          );

          break;
        }
      }

      if (bangumiDetails.informationList["air_weekday"] != null) break;

    }

    debugPrint("${bangumiData["name_cn"]} => ${bangumiData["name"]}");

    for (int tagIndex = 0; tagIndex < min(8, bangumiData["tags"].length); tagIndex++)
    {
      bangumiDetails.tagsList.addAll(
      {
        bangumiData["tags"][tagIndex]["name"].toString():bangumiData["tags"][tagIndex]["count"]
      }
      );
    }
  }

  //debugPrint("bangumiDetails.informationList:${bangumiDetails.informationList}");

  //debugPrint("model parse done:${DateTime.now()}. reloadInformation");

  return bangumiDetails;
}

BangumiDetails loadRelationsData(Map<String, dynamic> bangumiData) {
  final BangumiDetails bangumiDetails = BangumiDetails();

  bangumiDetails.coverUrl = bangumiData["images"]?["large"];
  bangumiDetails.name = bangumiData["nameCN"].isNotEmpty ? bangumiData["nameCN"] : bangumiData["name"];
  bangumiDetails.id = bangumiData["id"];
  bangumiDetails.type = bangumiData["type"];

  bangumiDetails.ratingList = 
  {
    "total": bangumiData["rating"]?["total"] ?? 0,
    "score": bangumiData["rating"]?["score"] ?? 0.0,
    "rank": bangumiData["rating"]?["rank"] ?? 0, //返回的是一个数值0
    "count": convertRankList(bangumiData["rating"]?["count"] ?? [])
  };

  return bangumiDetails;
}

BangumiDetails loadStarDetailsData(StarBangumiDetails starBangumiData) {
  final BangumiDetails bangumiDetails = BangumiDetails();

  bangumiDetails
    ..id = starBangumiData.bangumiID
    ..name = starBangumiData.name
    ..coverUrl = starBangumiData.coverUrl

  ;

  bangumiDetails.ratingList = 
  {
    "total": 0,
    "score": starBangumiData.score ?? 0.0,
    "rank": starBangumiData.rank ?? 0,
    "count": <String, int>{},
  };

  bangumiDetails.informationList = 
  {
    "eps":starBangumiData.eps,
    "air_date": starBangumiData.airDate
  };

  return bangumiDetails;
}


bool animationFilter(Map currentBangumi) {

  //calendar 数据不包含 ["tags"]
  if (currentBangumi["tags"] == null) 
  {
    return true;
  }

  if (
  currentBangumi["name_cn"].isEmpty ||
    currentBangumi["tags"].any((currentTag) => notAnimeFilterTag.contains(currentTag["name"])) ||
    currentBangumi["tags"].length < 6
  ) 
  {
    //debugPrint("[Denied]: ${currentBangumi["name"]}");
    return false;
  }

  else 
  {
    //debugPrint("[Allow]: ${currentBangumi["name"]}");
    return true;
  }


}

