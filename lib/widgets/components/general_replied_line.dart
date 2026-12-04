

import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/widgets/fragments/comment_filter.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';

class const GeneralRepliedLine({
  super.key,
  required final int repliedCount,
  required final ValueNotifier<BangumiCommentRelatedType> commentFilterTypeNotifier,
  final String? descHeadline,
  final Function(BangumiCommentRelatedType)? onCommentFilter,
  final bool isUserContent = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          
          Row(
            spacing: 12,
            children: [
              ScalableText(descHeadline ?? "回复",style: const TextStyle(fontSize: 24)),
              ScalableText("$repliedCount",style: const TextStyle(color: Colors.grey)),
            ],
          ),

          CommentFilter(
            commentSurfTypeNotifier: commentFilterTypeNotifier,
            onCommentFilter: onCommentFilter,
            isUserContent: isUserContent
          )
        ],
      ),
    );
  }
}