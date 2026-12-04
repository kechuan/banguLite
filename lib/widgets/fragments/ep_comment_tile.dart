import 'dart:math';

import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/custom_bbcode_tag.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/extension.dart';
import 'package:bangu_lite/internal/utils/extract.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/internal/utils/judge.dart';
import 'package:bangu_lite/models/informations/subjects/comment_details.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/custom_bbcode_text.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_comment_action_button.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_user_avatar.dart';
import 'package:bangu_lite/widgets/fragments/comment_reaction.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:bangu_lite/widgets/fragments/unvisible_response.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class const EpCommentTile({
  super.key,
  required final int contentID,
  required final EpCommentDetails epCommentData,
  required final PostCommentType? postCommentType,
  final Color? themeColor,
  final Color? readableThemeColor,
  final Function(String?)? onUpdateComment,
  final BangumiCommentAuthorType? authorType,
}) extends StatefulWidget {

  @override
  State<EpCommentTile> createState() => _EpCommentTileState();
}

class _EpCommentTileState extends State<EpCommentTile> {

  final GlobalKey<AnimatedListState> animatedTagsListKey = GlobalKey<AnimatedListState>();

  final ValueNotifier<int> reactDataLikeNotifier = ValueNotifier(-1);

  late final ValueNotifier<bool?> expandedReplyNotifier;

  @override
  void initState() {

    bool isCollapsable = false;

    if (widget.epCommentData.epCommentIndex != null) {

      if (
      widget.epCommentData.epCommentIndex != "1" && 
        widget.postCommentType != PostCommentType.replyTopic
      ) {
        if (extractBBCodeSelectableContent(widget.epCommentData.comment ?? "").length > 400) isCollapsable = true;
      }

    }

    expandedReplyNotifier = ValueNotifier(isCollapsable ? false : null);
    super.initState();
  }

  @override
  Widget build(BuildContext context) {

    DateTime commentStamp = DateTime.fromMillisecondsSinceEpoch((widget.epCommentData.commentTimeStamp ?? 0) * 1000);
    bool commentBlockStatus = false;

    if (
    widget.epCommentData.state != null && 
      (widget.epCommentData.state?.isContentNerf() ?? true)
    ) {
      commentBlockStatus = true;
    }

    return Padding(
      padding: Padding12,
      child: Column(

        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                spacing: 12,
                crossAxisAlignment: CrossAxisAlignment.center,

                children: [

                  BangumiUserAvatar(
                    size: 50,
                    userInformation: widget.epCommentData.userInformation,
                  ),

                  //可压缩信息 Expanded
                  Expanded(
                    flex: 2,
                    child: Row(
                      spacing: 6,
                      children: [

                        Expanded(
                          child: Row(
                            spacing: 16,
                            children: [

                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ScalableText(
                                    widget.epCommentData.userInformation?.nickName ?? widget.epCommentData.userInformation?.userName ?? "no data",
                                    style: TextStyle(
                                      color: 
                                      widget.themeColor == null ? null :
                                      widget.epCommentData.userInformation?.getName() == AccountModel.loginedUserInformations.userInformation?.getName()
                                        ? getCurrentThemeColor(context)
                                        : widget.readableThemeColor,
                                      fontSize: AppFontSize.s14,
                                      fontWeight: FontWeight.w600

                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),

                                  ScalableText(
                                    "@${widget.epCommentData.userInformation?.userName ?? "no data"}",
                                    style: TextStyle(
                                      fontSize: AppFontSize.s12,
                                      color: widget.readableThemeColor?.withValues(alpha: 0.5),
                                      fontWeight: FontWeight.w600
                                    )
                                  ),

                                ],
                              ),

                              if(commentBlockStatus) 
                              Transform(
                                transform: Matrix4.skewX(-0.2),
                                child: ScalableText("${widget.epCommentData.state?.reason}了楼层", style: const TextStyle(decoration: TextDecoration.underline))
                              )

                            ],
                          ),
                        ),

                        // (楼主/层主) 标识
                        if(widget.authorType?.typeName != null)
                        ScalableText(
                          "(${widget.authorType?.typeName})",
                          style: TextStyle(
                            color: Colors.grey,
                            fontWeight: FontWeight.bold,
                            fontSize: AppFontSize.s14
                          ),

                        ),

                      ],
                    ),
                  ),

                  //优先完整实现 size约束盒
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [

                      ScalableText(
                        widget.epCommentData.epCommentIndex == null ? "" : "#${widget.epCommentData.epCommentIndex}",
                        style: TextStyle(
                          //color: widget.readableThemeColor,
                          color: widget.themeColor == null ? null : widget.readableThemeColor,
                          fontSize: AppFontSize.s14,
                          fontWeight: FontWeight.w600
                        ),
                      ),

                      ScalableText(
                        covertDisplayRecordTime(commentStamp.millisecondsSinceEpoch ~/ 1000),
                        style: TextStyle(
                          fontSize: AppFontSize.s12,
                          color: widget.themeColor == null ? null : widget.readableThemeColor?.withValues(alpha: 0.5),
                          fontWeight: FontWeight.w600
                        )
                      ),
                    ],
                  ),

                  if(!commentBlockStatus)
                  BangumiCommentActionButton(
                    contentID: widget.contentID,
                    commentData: widget.epCommentData,
                    commentBlockStatus: commentBlockStatus,
                    postCommentType: widget.postCommentType,
                    onUpdateComment: widget.onUpdateComment,
                    onSticker: (datalikeIndex) {

                      int repeatIndex = unExistID;

                      widget.epCommentData.commentReactions?.let((commentReactions) {

                        bool isReactionExist = commentReactions.keys.every(
                          (currentDataLike) => currentDataLike == datalikeIndex
                        );

                        commentReactions.entries.any((userList) {
                          if (
                          userList.value.any((currentName) => currentName == (AccountModel.loginedUserInformations.userInformation?.getName() ?? ""))
                          ) {
                            repeatIndex = userList.key;
                            return true;
                          }

                          return false;
                        });

                        if (!isReactionExist) {

                          //如果已经存在，则删除然后等待后续重新 insert 以更新的 数值
                          if (repeatIndex != -1) {
                            commentReactions.remove(repeatIndex);

                            animatedTagsListKey.currentState?.removeItem(
                              repeatIndex == -1 ? max(0, commentReactions.length - 1) : 0,
                              (_, animation) => FadeTransition(opacity: animation, child: const SizedBox.shrink())
                            );
                          }

                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            animatedTagsListKey.currentState?.insertItem(
                              repeatIndex == -1 ? max(0, commentReactions.length - 1) : 0,
                              duration: const Duration(milliseconds: 300)
                            );
                          });

                        }

                        else {
                          if (repeatIndex == datalikeIndex) {
                            commentReactions[datalikeIndex]!.remove(AccountModel.loginedUserInformations.userInformation?.getName() ?? "");
                            reactDataLikeNotifier.value = unExistID;
                            return;
                          }
                        }

                        reactDataLikeNotifier.value = datalikeIndex;

                        commentReactions[datalikeIndex] = {
                          ...commentReactions[datalikeIndex] ?? {},
                          AccountModel.loginedUserInformations.userInformation?.getName() ?? ""
                        };

                      });

                    },
                  ),

                ],
              ),

              Builder(builder: (_) {
                if (
                commentBlockStatus ||
                  widget.epCommentData.userInformation?.sign == null || 
                  widget.epCommentData.userInformation!.sign!.isEmpty
                ) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: ScalableText(
                    "(${widget.epCommentData.userInformation?.sign})",
                    style: TextStyle(
                      color: widget.themeColor == null ? null : widget.readableThemeColor?.withValues(alpha: 0.8),
                      fontSize: AppFontSize.s14
                    )
                  ),
                );
              }),

            ],
          ),

          if(!commentBlockStatus)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [

              ValueListenableBuilder(
                valueListenable: expandedReplyNotifier,
                builder: (_, expandedStatus, commentBlockReasonChild) {

                  return Stack(
                    alignment: Alignment.bottomCenter,
                    children: [

                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: AnimatedContainer(
                          height: expandedStatus == false ? MediaQuery.sizeOf(context).height / 3 : null,
                          duration: const Duration(milliseconds: 300),
                          child: Column(
                            spacing: 6,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [

                              !commentBlockStatus && widget.epCommentData.comment?.isNotEmpty == true ? 
                              SizedBox(
                                height: expandedStatus == false ? (MediaQuery.sizeOf(context).height / 3) - (16 + 6) : null,
                                width: MediaQuery.sizeOf(context).width - 24,
                                child: Selector<IndexModel, Map<int, String>>(
                                  selector: (_, indexModel) => indexModel.userCommentMap,
                                  shouldRebuild: (previous, next) => previous != next,
                                  builder: (_, userCommentMap, child) {
                                    return AdapterBBCodeText(
                                      data: convertBangumiCommentSticker(userCommentMap[widget.epCommentData.commentID] ?? widget.epCommentData.comment ?? ""),
                                      stylesheet: appDefaultBBStyleSheet(context, selectableText: true),
                                      errorBuilder: (context, error, stackTrace) {
                                        debugPrint("renderError: ${widget.epCommentData.epCommentIndex} err:$error ");
                                        return ScalableText("${widget.epCommentData.comment}");
                                      },
                                    );
                                  }
                                ),
                              )
                                : commentBlockReasonChild!,

                              expandedStatus == true ?
                              Padding(
                                padding: PaddingV12,
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      border: Border.all(width: 1, color: Colors.green),
                                      borderRadius: BorderRadius.circular(24),

                                    ),
                                    child: TextButton(
                                      onPressed: () => expandedReplyNotifier.value = false, 
                                      child: const ScalableText("收起")
                                    ),
                                  )),
                              ) :
                              const SizedBox.shrink()

                            ]
                          ),
                        ),
                      ),

                      if(expandedStatus == false)
                      Positioned.fill(
                        bottom: 0,
                        child: UnVisibleResponse(
                          onTap: () => expandedReplyNotifier.value = true,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              gradient: LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: const Alignment(0, 0.15),
                                colors: [

                                  judgeDarknessMode(context) ? Colors.white : const Color.fromRGBO(162, 167, 146, 0.329),
                                  Colors.transparent
                                ]
                              )
                            ),
                          ),
                        ),
                      )

                    ],
                  );
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const ScalableText("发言已隐藏"),
                    ScalableText("原因: ${widget.epCommentData.state?.reason}")
                  ],
                ),
              ),

              //commentReaction Area
              Builder(
                builder: (_) {

                  int? commentIndex = int.tryParse(widget.epCommentData.epCommentIndex?.split('-').first ?? '');
                  int? replyIndex = int.tryParse(widget.epCommentData.epCommentIndex?.split('-').length == 1 ? '' : widget.epCommentData.epCommentIndex?.split('-').last ?? '');

                  return Row(
                    spacing: 12,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [

                      CommentReaction(
                        animatedReactionsListKey: animatedTagsListKey,
                        themeColor: widget.readableThemeColor,
                        postCommentType: widget.postCommentType,
                        commentID: widget.epCommentData.commentID,
                        commentIndex: commentIndex,
                        replyIndex: replyIndex,
                        commentReactions: widget.epCommentData.commentReactions,
                        reactDataLikeNotifier: reactDataLikeNotifier
                      ),

                    ],
                  );
                }
              ),

              //commentAction Area

              // 楼主: null 
              // 层主: 3
              // 回帖: 3-1(详情界面特供)
              ...?widget.epCommentData.epCommentIndex?.contains("-") ?? false ? 
              [

                Divider(
                  height: 1,
                  thickness: 0.5,
                  color: widget.readableThemeColor
                )
              ] :
              null,

            ],
          ),

        ],

      ),
    );

  }

}
