import 'package:bangu_lite/models/informations/surf/user_details.dart';
import 'package:bangu_lite/widgets/dialogs/user_information_dialog.dart';
import 'package:bangu_lite/widgets/fragments/cached_image_loader.dart';
import 'package:bangu_lite/widgets/fragments/unvisible_response.dart';
import 'package:flutter/material.dart';

class const BangumiUserAvatar({
  super.key,
  final double? size,
  final UserInformation? userInformation,
}) extends StatelessWidget {

  @override
  Widget build(BuildContext context) {
    return UnVisibleResponse(
      onTap: () {
        if(userInformation?.userName == null) return;
        showUserInfomationDialog(context, userInformation);
      },
      child: SizedBox(
        height: size,
        width: size,
        child: CachedImageLoader(imageUrl: userInformation?.avatarUrl)
      ),
    );
  }
}