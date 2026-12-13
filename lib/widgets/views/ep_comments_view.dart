import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/extension.dart';
import 'package:bangu_lite/models/informations/subjects/comment_details.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/fragments/ep_comment_tile.dart';
import 'package:bangu_lite/widgets/fragments/ep_replied_tile.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class const EpCommentView({
  super.key,
  final EpCommentDetails? commentData,
  final EpCommentViewConfig? viewConfig,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final EpCommentDetails epCommentData = commentData ?? context.read<EpCommentDetails>();
    final EpCommentViewConfig config = viewConfig ?? context.read<EpCommentViewConfig>();

    BangumiCommentAuthorType? authorType;

    epCommentData.userInformation?.let((it) {
      // 自身 大于 楼主 大于 层主
      if (it.userID == config.authorID) {
        authorType = BangumiCommentAuthorType.author;
      }

      if (it.userID == AccountModel.loginedUserInformations.userInformation?.userID) {
        authorType = BangumiCommentAuthorType.self;
      }
    });

    final Color? readableThemeColor =
      config.readableThemeColor ??
      (
        config.themeColor == null ?
        null :
        convertFineTuneColor(
          config.themeColor,
          darkMode: AppSurfacePalette.of(context).isDark,
          readableMode: true,
        )
      );

    return Column(
      children: [
        EpCommentTile(
          contentID: config.contentID,
          epCommentData: epCommentData,
          postCommentType: config.postCommentType,
          onUpdateComment: config.onUpdateComment,
          authorType: authorType,
          readableThemeColor: readableThemeColor,
        ),

        EpRepliedTile(
          contentID: config.contentID,
          epCommentData: epCommentData,
          postCommentType: config.postCommentType,
          floorHostUserID: config.authorID,
          readableThemeColor: readableThemeColor,
        ),
      ],
    );
  }
}

class const EpCommentViewConfig({
  required final int contentID,
  final PostCommentType? postCommentType,
  final Function(String?)? onUpdateComment,
  final int? authorID,
  final Color? themeColor,
  final Color? readableThemeColor,
});
