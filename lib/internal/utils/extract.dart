import 'dart:io';

import 'package:bangu_lite/internal/bangumi_define/timeline_const.dart';
import 'package:bangu_lite/internal/request_task_information.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/models/informations/subjects/comment_details.dart';
import 'package:dio/dio.dart';

String extractNameCNData(Map datafield) {
  if (datafield["nameCN"] == null) return datafield["name"];
  return datafield["nameCN"].isEmpty ? datafield["name"] : datafield["nameCN"];
}

Map<String, dynamic> extractBaseFields(Map<String, dynamic> data) {
  final resultFields = <String, dynamic>{};

  Set<dynamic> objectIDSet = {};
  Set<String> objectNameSet = {};
  Map<int, Set<String>>? commentReactions = {};

  void recursiveExtract(Map<String, dynamic> map) {
    for (final entry in map.entries) {
      final key = entry.key;
      final value = entry.value;

      if (detectNameList.contains(key)) {

        if (key == 'nickname') {
          //更改昵称 "nickname": {"before": "123","after": "456"}
          if (value is Map) {
            objectNameSet.add(value["after"]);
            continue;
          }
        }

        if (key == 'name' || key == 'nameCN') {

          //Group 特化 跳转id由 idList 提供 name 直接抛弃,
          //example : {"name": "zyzl","title": "自娱自乐",...}

          //Unhandled Exception: type 'String' is not a subtype of type 'Iterable<dynamic>'

          // 因为API只接收 groupName 跳转 从而一己之力把 objectIDSet 的存储类型 从 int 更改为 dynamic
          if (map['name'] != null && map['title'] != null && map['icon'] != null) {
            objectNameSet.add(map["title"]);
            objectIDSet.clear();
            objectIDSet.add(map['name']);
            continue;
          }

          String resultText = "";

          if (map['nameCN'] != null) {
            resultText = 
            map["name"].isEmpty ? 'ep.${map["sort"]}' : 
            map["nameCN"].isEmpty ? map["name"] : map["nameCN"]
            ;
          }

          else {
            resultText = map["name"];
          }

          objectNameSet.addAll({resultText});
        }

        else {
          objectNameSet.addAll({value});
        }
      }

      else if (detectIDList.contains(key)) {
        int resultID = map[key];
        objectIDSet.addAll({resultID});

      }

      else if (detectPropList.contains(key)) {

        switch (key) {

          case 'comment' || 'tsukkomi' || 'sign':{
            // [subject]"comment": 56, & "comment":"real user Comment"
            if (value is String && value.isNotEmpty) {
              resultFields['comment'] = value;
            }

          }

          case 'reactions':{
            commentReactions = loadReactionDetails(value);
            resultFields[key] = commentReactions;
          }

          default:{
            resultFields[key] = value;
          }

        }

      }

      else if (value is Map<String, dynamic>) {
        recursiveExtract(value);
      } 

      else if (value is List) {
        for (final item in value) {
          if (item is Map<String, dynamic>) {
            recursiveExtract(item);
          }
        }
      }
    }

    resultFields['objectIDSet'] = objectIDSet;
    resultFields['objectNameSet'] = objectNameSet;

  }

  recursiveExtract(data);
  return resultFields;
}

RequestByteInformation extractPictureRequest(Response response, String imageUrl) {
  final contentRangeHeader = response.headers.value(HttpHeaders.contentRangeHeader);
  final parsedRangeLength = contentRangeByteParse(contentRangeHeader);
  final parsedContentLength = int.tryParse(
    response.headers.value(HttpHeaders.contentLengthHeader) ?? '',
  );

  return RequestByteInformation()
    ..contentLink = imageUrl
    ..fileName = response.headers.value("name")
    ..contentType = response.headers.value(HttpHeaders.contentTypeHeader)
    ..contentLength = parsedRangeLength ?? parsedContentLength ?? 0
    ..statusMessage = response.statusMessage
  ;
}

//String extractBBCodeSelectableContent(List<InlineSpan> spans) {
//  StringBuffer content = StringBuffer();

//  for (InlineSpan span in spans) {
//    if (span is TextSpan) {

//      if (span.text != null) {
//        content.write(span.text);
//      }

//      //递归计算子节点长度
//      if (span.children != null) {
//        for (final child in span.children!) {
//          content.write(extractBBCodeSelectableContent([child]));
//        }
//      }

//    } 
//}

//  return content.toString();
//}

String extractBBCodeSelectableContent(String text) {
  return text.replaceAll(bbcodeRegexp, '');
}

