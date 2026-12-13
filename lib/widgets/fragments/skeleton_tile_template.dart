import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';

const String largePadding = """
  你说的对 但是BangumiLite是一个我用于练手的项目, 你将扮演一个刚从GetX思维迁移过来的人。
  品尽由于 Provider依赖的inheritedWidget 所导致的多重rebuild问题
  导致你不得不在FutureLoader的处理上返回状态 而不是结果。
  直到后面才认知这个行为叫 SideEffect 附带效应 的故事
""";

const String smallPadding = """
  正经人谁写日记啊? 
  你写日记吗? 我不写 你写日记吗? 我也不写
""";

class SkeletonListTileTemplate extends StatelessWidget {
  const SkeletonListTileTemplate({
    super.key,
    this.scaleType = ScaleType.max

  });

  final ScaleType? scaleType;

  @override
  Widget build(BuildContext context) {

    List<Widget> skeletonSegments = [

    ];

    switch (scaleType){
      case ScaleType.max: {

        skeletonSegments = const[
          ScalableText(largePadding),

          ScalableText(smallPadding),

          ScalableText(smallPadding),

          ScalableText(smallPadding),

        ];

      }

      case ScaleType.medium: {

        skeletonSegments = [
          const ScalableText(largePadding),
        ];
      }

      case ScaleType.min: {

        skeletonSegments = [
          const ScalableText(smallPadding),
        ];

      }

      default: skeletonSegments = [const ScalableText(smallPadding)];

    }

    return ListTile(
      title: Row(
        spacing: 16,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          const Padding(
            padding: PaddingH6,
            child: Icon(
              Icons.circle,
              size: 48,
            ),
          ),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: skeletonSegments,
            ),
          ),
        ],
      ),

    );

  }
}
