
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/internal/utils/judge.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Row.End排序 Horizion无约束
class const CommentReaction({
  super.key,
  final int? commentID,
  final Map<int, Set<String>>? commentReactions,
  //1 / 1-1 这种 commentIndex
  final int? commentIndex,
  final int? replyIndex,
  final PostCommentType? postCommentType,

  final Color? themeColor,

  final GlobalKey<AnimatedListState>? animatedReactionsListKey,
  required final ValueNotifier<int> reactDataLikeNotifier,
}) extends StatefulWidget {

  @override
  State<CommentReaction> createState() => _CommentReactionState();
}

class _CommentReactionState extends State<CommentReaction> {

  Map<int, Set<String>> localCommentReactions = {};

  int selectedRecordDataLike = unExistID;

  int reactionStickerGroupCount = 0;

  void handleReactionChanged() {
    updateReactionList();
    reactionStickerGroupCount = localCommentReactions.length;
  }

  void syncLocalCommentReactions() {
    localCommentReactions = widget.commentReactions ?? {};
    selectedRecordDataLike = unExistID;

    localCommentReactions.entries.any((userList) {
      if (userList.value.contains(AccountModel.loginedUserInformations.userInformation?.getName())) {
        widget.reactDataLikeNotifier.value = userList.key;
        selectedRecordDataLike = userList.key;
        return true;
      }

      return false;
    });

    reactionStickerGroupCount = localCommentReactions.length;
  }

  @override
  void initState() {
    syncLocalCommentReactions();
    widget.reactDataLikeNotifier.addListener(handleReactionChanged);

    super.initState();
  }

  @override
  void didUpdateWidget(covariant CommentReaction oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.reactDataLikeNotifier != widget.reactDataLikeNotifier) {
      oldWidget.reactDataLikeNotifier.removeListener(handleReactionChanged);
      widget.reactDataLikeNotifier.addListener(handleReactionChanged);
    }

    if (oldWidget.commentReactions != widget.commentReactions) {
      syncLocalCommentReactions();
    }
  }

  @override
  void dispose() {
    widget.reactDataLikeNotifier.removeListener(handleReactionChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accountModel = context.read<AccountModel>();
    bool isAllowReact = accountModel.isLogined() && widget.commentID != null;

    final ModalRoute<dynamic>? currentRoute = ModalRoute.of(context);

    if (localCommentReactions.isEmpty) {
      return const SizedBox.shrink();
    }

    final palette = AppSurfacePalette.of(context);
    final Color activeColor = palette.resolveReadableColor(widget.themeColor);

    const double chipWidth = 66;
    const double chipHeight = 30;
    const double separatorWidth = 6;

    return LayoutBuilder(
      builder: (_, constraints) {
        final double maxWidth =
          constraints.hasBoundedWidth && constraints.maxWidth.isFinite ?
          constraints.maxWidth :
          (MediaQuery.sizeOf(context).width - 48).clamp(chipWidth, 720);

        final double contentWidth =
          reactionStickerGroupCount * chipWidth +
          ((reactionStickerGroupCount - 1).clamp(0, 999)) * separatorWidth;

        return SizedBox(
          height: chipHeight,
          width: contentWidth.clamp(0, maxWidth),
          child: AnimatedList.separated(
            key: widget.animatedReactionsListKey,
            scrollDirection: Axis.horizontal,
            physics: const ClampingScrollPhysics(),
            initialItemCount: localCommentReactions.length,
            separatorBuilder: (_, _, _) => const SizedBox(width: separatorWidth),
            removedSeparatorBuilder: (_, _, _) => const SizedBox.shrink(),
            itemBuilder: (_, index, animation) {
              if (localCommentReactions.isEmpty && widget.reactDataLikeNotifier.value == -1) {
                return const SizedBox.shrink();
              }
              if (index >= localCommentReactions.length) {
                return const SizedBox.shrink();
              }

              final int dataLikeIndex = localCommentReactions.keys.elementAt(index);
              final int stickerIndex = convertStickerDatalike(dataLikeIndex);
              final bool isReactedByMe =
                selectedRecordDataLike == dataLikeIndex ||
                widget.reactDataLikeNotifier.value == dataLikeIndex;

              return SlideTransition(
                position: animation.drive(Tween<Offset>(begin: const Offset(-1, 0), end: Offset.zero)),
                child: FadeTransition(
                  opacity: animation,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      color: isReactedByMe ? palette.accentSoft : palette.postInset,
                      border: Border.all(
                        color: isReactedByMe ? activeColor.withValues(alpha: 0.65) : palette.border,
                      ),
                    ),
                    width: chipWidth,
                    child: TextButton(
                      style: const ButtonStyle(
                        padding: WidgetStatePropertyAll(EdgeInsets.zero),
                        shape: WidgetStatePropertyAll(StadiumBorder()),
                      ),
                      onPressed: () {
                        debugPrint("dataLikeIndex:$dataLikeIndex, stickerIndex:$stickerIndex");

                        if (!isAllowReact) return;

                        invokeRequestSnackBar({String? message, bool? requestStatus}) => showRequestSnackBar(
                          message: message,
                          requestStatus: requestStatus,
                          backgroundColor: getCurrentThemeColor(context),
                        );

                        invokeToaster({String? message}) => fadeToaster(
                          color: getCurrentThemeColor(context),
                          context: context,
                          message: message ?? "贴条失败",
                        );

                        invokeRequestSnackBar();

                        accountModel.toggleCommentLike(
                          widget.commentID,
                          dataLikeIndex,
                          widget.postCommentType,
                          actionType:
                            widget.reactDataLikeNotifier.value == dataLikeIndex ?
                            UserContentActionType.delete :
                            UserContentActionType.post,
                          fallbackAction: (message) {
                            if (currentRoute is ModalBottomSheetRoute) {
                              invokeToaster(message: message);
                            } else {
                              invokeRequestSnackBar(message: message, requestStatus: false);
                            }
                          },
                        ).then((result) {
                          if (result) {
                            if (widget.reactDataLikeNotifier.value == dataLikeIndex) {
                              widget.reactDataLikeNotifier.value = unExistID;
                            } else {
                              widget.reactDataLikeNotifier.value = dataLikeIndex;
                            }

                            if (currentRoute is ModalBottomSheetRoute) {
                              invokeToaster(message: "贴条成功");
                            } else {
                              invokeRequestSnackBar(message: "贴条成功", requestStatus: true);
                            }
                          }
                        });
                      },
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: 6,
                        children: [
                          Image.asset(
                            convertBangumiStickerPath(stickerIndex),
                            scale: 1,
                          ),

                          Tooltip(
                            triggerMode: TooltipTriggerMode.tap,
                            message:
                              "${localCommentReactions[dataLikeIndex]?.take(6).join("、")}等"
                              "${(localCommentReactions[dataLikeIndex]?.length ?? 0)}人",
                            textStyle: TextStyle(
                              color: judgeDarknessMode(context) ? Colors.black : Colors.white,
                            ),
                            child: ScalableText(
                              "${localCommentReactions[dataLikeIndex]?.length ?? 0}",
                              style: TextStyle(
                                fontSize: AppFontSize.s12,
                                
                                color: isReactedByMe ? activeColor : palette.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  void updateReactionList() {
    if (selectedRecordDataLike == widget.reactDataLikeNotifier.value) return;

    if (selectedRecordDataLike != -1) {

      if (localCommentReactions[selectedRecordDataLike] != null) {
        localCommentReactions[selectedRecordDataLike]!.remove(
          AccountModel.loginedUserInformations.userInformation!.getName()
        );
      }

      if (widget.reactDataLikeNotifier.value != -1) {
        localCommentReactions[widget.reactDataLikeNotifier.value]!.add(
          AccountModel.loginedUserInformations.userInformation!.getName()
        );
      }

    }

    else {

      localCommentReactions[widget.reactDataLikeNotifier.value] ??= {};

      localCommentReactions[widget.reactDataLikeNotifier.value]!.add(
        AccountModel.loginedUserInformations.userInformation!.getName()
      );
    }

    selectedRecordDataLike = widget.reactDataLikeNotifier.value;

    setState(()  {});
  }
}
