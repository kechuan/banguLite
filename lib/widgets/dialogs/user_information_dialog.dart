import 'dart:math';

import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/models/informations/surf/timeline_details.dart';
import 'package:bangu_lite/models/informations/surf/user_details.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/user_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/user_information_panels.dart';
import 'package:easy_refresh/easy_refresh.dart';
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
    userLoadFuture = userModel.loadUserInfomation(
      widget.userInformation?.userName,
      widget.userInformation,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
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
      AccountModel.loginedUserInformations.accessToken == null ||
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
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: palette.border),
          boxShadow: palette.sectionShadow,
        ),
        padding: isLandscape ? const EdgeInsets.all(18) : Padding12,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            UserDialogHeader(
              userInformation: widget.userInformation,
              isLandscape: isLandscape,
            ),

            Expanded(
              child: EasyRefresh(
                child: FutureBuilder<void>(
                  future: userLoadFuture,
                  builder: (_, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return Center(
                        child: CircularProgressIndicator(
                          color: palette.accent,
                          strokeWidth: 2.5,
                        ),
                      );
                    }

                    final userData = UserModel.userData[widget.userInformation?.userName];
                    final List<TimelineDetails> timelineActions =
                      userData?.timelineActions ?? const [];
                    final List<int> statListData = convertSubjectStat(userData?.subjectStat)
                      .map((value) => int.tryParse('$value') ?? 0)
                      .toList();

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 12,
                      children: [
                        UserDialogRelationBar(
                          userInformation: widget.userInformation,
                          isLandscape: isLandscape,
                          disabledActions: disabledActions,
                          latestTimelineCreatedAt:
                            timelineActions.isNotEmpty ?
                            timelineActions.first.timelineCreatedAt :
                            null,
                        ),

                        UserDialogStatsStrip(
                          statCounts: statListData,
                          isLandscape: isLandscape,
                        ),

                        Expanded(
                          child: UserDialogActivityList(
                            timelineActions: timelineActions,
                            isLandscape: isLandscape,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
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
    barrierLabel: "'!barrierDismissible || barrierLabel != null' is not true",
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
