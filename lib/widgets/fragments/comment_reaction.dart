import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// 统一更新评论贴条集合：切换或取消当前用户贴条，自动移除空计数分组并返回新的选中贴条 ID。
int applyCommentReactionToggle({
  required Map<int, Set<String>> reactions,
  required int targetDataLike,
  required String currentUserName,
}) {
  if (currentUserName.isEmpty) return unExistID;

  int? previousKey;
  for (final entry in reactions.entries) {
    if (entry.value.contains(currentUserName)) {
      previousKey = entry.key;
      break;
    }
  }

  if (previousKey != null) {
    final Set<String>? previousUsers = reactions[previousKey];
    previousUsers?.remove(currentUserName);
    if (previousUsers == null || previousUsers.isEmpty) {
      reactions.remove(previousKey);
    }
    if (previousKey == targetDataLike) {
      return unExistID;
    }
  }

  if (targetDataLike == unExistID) return unExistID;

  (reactions[targetDataLike] ??= {}).add(currentUserName);
  return targetDataLike;
}

/// 评论贴条展示与快捷切换条（使用 Wrap 自适应多条与大数字，避免固定宽裁剪与 AnimatedList 索引错位）。
class const CommentReaction({
  super.key,
  final int? commentID,
  final Map<int, Set<String>>? commentReactions,
  final PostCommentType? postCommentType,
  final Color? themeColor,
  required final ValueNotifier<int> reactDataLikeNotifier,
}) extends StatefulWidget {
  @override
  State<CommentReaction> createState() => CommentReactionState();
}

class CommentReactionState extends State<CommentReaction> {
  void handleReactionChanged() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    widget.reactDataLikeNotifier.addListener(handleReactionChanged);
  }

  @override
  void didUpdateWidget(covariant CommentReaction oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reactDataLikeNotifier != widget.reactDataLikeNotifier) {
      oldWidget.reactDataLikeNotifier.removeListener(handleReactionChanged);
      widget.reactDataLikeNotifier.addListener(handleReactionChanged);
    }
  }

  @override
  void dispose() {
    widget.reactDataLikeNotifier.removeListener(handleReactionChanged);
    super.dispose();
  }

  Future<void> handleChipTap({
    required BuildContext context,
    required int dataLikeIndex,
    required bool isReactedByMe,
    required Map<int, Set<String>> reactions,
  }) async {
    final accountModel = context.read<AccountModel>();
    if (!accountModel.isLogined() || widget.commentID == null) return;

    final bool isBottomSheet = ModalRoute.of(context) is ModalBottomSheetRoute;
    final Color currentThemeColor = getCurrentThemeColor(context);

    void showFeedback(String message, {bool? requestStatus}) {
      if (isBottomSheet) {
        if (!mounted) return;
        fadeToaster(
          color: currentThemeColor,
          context: context,
          message: message,
        );
      } else {
        showRequestSnackBar(
          message: message,
          requestStatus: requestStatus,
          backgroundColor: currentThemeColor,
        );
      }
    }

    if (!isBottomSheet) {
      showRequestSnackBar(backgroundColor: currentThemeColor);
    }

    final bool result = await accountModel.toggleCommentLike(
      widget.commentID,
      dataLikeIndex,
      widget.postCommentType,
      actionType:
        isReactedByMe ?
        UserContentActionType.delete :
        UserContentActionType.post,
      fallbackAction: (message) => showFeedback(message, requestStatus: false),
    );

    if (!mounted || !result) return;

    final String currentUserName =
      AccountModel.loginedUserInformations.userInformation?.getName() ?? '';
    final int nextSelected = applyCommentReactionToggle(
      reactions: reactions,
      targetDataLike: dataLikeIndex,
      currentUserName: currentUserName,
    );

    if (widget.reactDataLikeNotifier.value != nextSelected) {
      widget.reactDataLikeNotifier.value = nextSelected;
    } else {
      setState(() {});
    }

    showFeedback(
      isReactedByMe ? '已取消贴条' : '贴条成功',
      requestStatus: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final Map<int, Set<String>>? reactions = widget.commentReactions;
    if (reactions == null || reactions.isEmpty) {
      return const SizedBox.shrink();
    }

    final List<MapEntry<int, Set<String>>> nonEmptyEntries = reactions.entries
      .where((entry) => entry.value.isNotEmpty)
      .toList();
    if (nonEmptyEntries.isEmpty) {
      return const SizedBox.shrink();
    }

    final palette = AppSurfacePalette.of(context);
    final Color activeColor = palette.resolveReadableColor(widget.themeColor);
    final String currentUserName =
      AccountModel.loginedUserInformations.userInformation?.getName() ?? '';

    return Wrap(
      alignment: WrapAlignment.end,
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final entry in nonEmptyEntries)
          Builder(
            builder: (_) {
              final int dataLikeIndex = entry.key;
              final Set<String> users = entry.value;
              final int stickerIndex = convertStickerDatalike(dataLikeIndex);
              final bool isReactedByMe =
                currentUserName.isNotEmpty && users.contains(currentUserName);

              return Tooltip(
                message: '${users.take(6).join('、')}等${users.length}人',
                textStyle: TextStyle(
                  color: palette.isDark ? Colors.black : Colors.white,
                ),
                child: Material(
                  color: isReactedByMe ? palette.accentSoft : palette.postInset,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color:
                        isReactedByMe ?
                        activeColor.withValues(alpha: 0.65) :
                        palette.border,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => handleChipTap(
                      context: context,
                      dataLikeIndex: dataLikeIndex,
                      isReactedByMe: isReactedByMe,
                      reactions: reactions,
                    ),
                    child: SizedBox(
                      height: 30,
                      child: Padding(
                        padding: PaddingH12,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          spacing: 6,
                          children: [
                            Image.asset(
                              convertBangumiStickerPath(stickerIndex),
                              scale: 1,
                            ),
                            ScalableText(
                              '${users.length}',
                              style: TextStyle(
                                fontSize: AppFontSize.s12,
                                color: isReactedByMe ? activeColor : palette.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}
