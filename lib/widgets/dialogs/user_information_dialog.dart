import 'dart:math';

import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/models/informations/surf/timeline_details.dart';
import 'package:bangu_lite/models/informations/surf/user_details.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/user_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/user_information_panels.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class const UserInformationDialog({
  super.key,
  final UserInformation? userInformation,
}) extends StatefulWidget {
  @override
  State<UserInformationDialog> createState() => UserInformationDialogState();
}

class UserInformationDialogState extends State<UserInformationDialog> {
  Future<void>? userLoadFuture;

  @override
  void initState() {
    super.initState();
    final userModel = context.read<UserModel>();
    final String? userName = widget.userInformation?.userName;

    userLoadFuture = userModel
      .loadUserInfomation(userName, widget.userInformation)
      .then((_) => cacheTimelineChatEntries(userName));
  }

  /// 将已拉取的用户吐槽动态提前写入 UserModel 缓存，避免在 ListView.itemBuilder 期间产生副作用。
  void cacheTimelineChatEntries(String? userName) {
    final List<TimelineDetails> actions = UserModel.userData[userName]?.timelineActions ?? const [];
    for (final timeline in actions) {
      if (timeline.timelineID != null && timeline.commentDetails != null) {
        UserModel.timelineChatsData[timeline.timelineID!] = timeline.commentDetails!;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final bool isLoggedIn = context.watch<AccountModel>().isLogined();
    final Size viewportSize = MediaQuery.sizeOf(context);
    final bool isLandscape = viewportSize.width >= 600;

    final double dialogWidth =
      isLandscape ?
      min(540, viewportSize.width - 48) :
      max(300, viewportSize.width - 24);
    final double dialogHeight =
      isLandscape ?
      min(640, max(360, viewportSize.height * 0.78)) :
      min(620, max(340, viewportSize.height * 0.76));

    final bool disabledActions =
      !isLoggedIn ||
      AccountModel.loginedUserInformations.userInformation?.userName ==
        widget.userInformation?.userName;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: EdgeInsets.symmetric(
        horizontal: isLandscape ? 24 : 12,
        vertical: 24,
      ),
      child: Container(
        width: dialogWidth,
        height: dialogHeight,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.border),
          boxShadow: palette.sectionShadow,
        ),
        padding: isLandscape ? const EdgeInsets.all(18) : Padding12,
        child: FutureBuilder<void>(
          future: userLoadFuture,
          builder: (_, snapshot) {
            final userData = UserModel.userData[widget.userInformation?.userName];
            final UserInformation? resolvedUser = userData?.userInfomation ?? widget.userInformation;
            final bool isLoaded = snapshot.connectionState == ConnectionState.done;
            final List<TimelineDetails> timelineActions = userData?.timelineActions ?? const [];
            final List<int> statListData = convertSubjectStat(userData?.subjectStat)
              .map((value) => value is int ? value : (int.tryParse('$value') ?? 0))
              .toList();

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                UserDialogHeader(
                  userInformation: resolvedUser,
                  isLandscape: isLandscape,
                ),

                if (!isLoaded)
                  Expanded(
                    child: Center(
                      child: CircularProgressIndicator(
                        color: palette.accent,
                        strokeWidth: 2.5,
                      ),
                    ),
                  )
                else ...[
                  UserDialogRelationBar(
                    userInformation: resolvedUser,
                    isLandscape: isLandscape,
                    disabledActions: disabledActions,
                    latestTimelineCreatedAt:
                      timelineActions.isNotEmpty ?
                      timelineActions.first.timelineCreatedAt :
                      null,
                  ),

                  UserDialogStatsBar(
                    statCounts: statListData,
                    isLandscape: isLandscape,
                  ),

                  Expanded(
                    child: UserDialogActivityList(
                      timelineActions: timelineActions,
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

void showUserInfomationDialog(
  BuildContext context,
  UserInformation? userInformation,
) {
  showGeneralDialog(
    barrierDismissible: true,
    barrierLabel: '用户信息卡片',
    barrierColor: Colors.black.withValues(alpha: 0.42),
    context: context,
    transitionBuilder: (_, animation, _, child) => FadeTransition(
      opacity: animation,
      child: child,
    ),
    transitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (_, _, _) {
      return UserInformationDialog(userInformation: userInformation);
    },
  );
}
