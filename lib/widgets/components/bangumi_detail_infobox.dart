import 'package:bangu_lite/internal/bangumi_define/content_status_const.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';

class const BuildInfoBox({
  super.key,
  required final Map<String, dynamic> informationList,
  final int? type = 2,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final String airDate = informationList["air_date"]?.toString() ?? '-';
    final String eps = informationList["eps"]?.toString() ?? '-';
    final String airWeekday = informationList["air_weekday"]?.toString() ?? '-';

    return Padding(
      padding: const EdgeInsets.all(12),
      child:
        type == SubjectType.anime.subjectType ?
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ScalableText(
              "放送日期: $airDate",
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            ScalableText(
              "总集数: $eps",
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            ScalableText(
              "更新日期: $airWeekday",
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ) :
        null,
    );
  }
}
