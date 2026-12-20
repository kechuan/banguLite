import 'package:bangu_lite/delegates/search_delegates.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';

class const BuildTags({
  super.key,
  required final Map<String, int> tagsList,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    if (tagsList.isEmpty) {
      return const ScalableText("暂无Tags信息");
    }

    return Wrap(
      spacing: 16,
      runSpacing: 16,
      children: tagsList.entries.map((entry) {
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              width: 1,
              color: const Color.fromARGB(255, 219, 190, 213),
            ),
          ),
          child: TextButton(
            child: ScalableText(
              "${entry.key} ${entry.value}",
              style: TextStyle(color: Theme.of(context).scaffoldBackgroundColor),
            ),
            onPressed: () {
              showSearch(
                context: context,
                delegate: CustomSearchDelegate(),
                query: entry.key,
              );
            },
          ),
        );
      }).toList(),
    );
  }
}
