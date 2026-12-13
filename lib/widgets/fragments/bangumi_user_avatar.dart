import 'package:bangu_lite/models/informations/surf/user_details.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/dialogs/user_information_dialog.dart';
import 'package:bangu_lite/widgets/fragments/cached_image_loader.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:bangu_lite/widgets/fragments/unvisible_response.dart';
import 'package:flutter/material.dart';

class const BangumiUserAvatar({
  super.key,
  final double? size,
  final UserInformation? userInformation,
  final Color? borderColor,
  final bool enabledTap = true,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final double resolvedSize = size ?? 42;
    final String? avatarUrl = userInformation?.avatarUrl;
    final bool hasAvatar = avatarUrl != null && avatarUrl.trim().isNotEmpty;
    final Color resolvedBorder = borderColor ?? palette.border;
    final String fallbackLabel =
      (userInformation?.getName().trim().isNotEmpty == true) ?
      userInformation!.getName().trim().characters.first.toUpperCase() :
      '?';

    final Widget avatarContent =
      hasAvatar ?
      SizedBox(
        height: resolvedSize,
        width: resolvedSize,
        child: CachedImageLoader(
          imageUrl: avatarUrl,
          borderDecoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: resolvedBorder, width: 1.2),
          ),
        ),
      ) :
      Container(
        height: resolvedSize,
        width: resolvedSize,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: palette.accentSoft,
          border: Border.all(color: resolvedBorder, width: 1.2),
        ),
        child: ScalableText(
          fallbackLabel,
          style: TextStyle(
            fontSize: (resolvedSize * 0.40).clamp(12, 22),
            fontWeight: FontWeight.bold,
            color: palette.accent,
          ),
        ),
      );

    if (!enabledTap) return avatarContent;

    return UnVisibleResponse(
      onTap: () {
        if (userInformation?.userName == null) return;
        showUserInfomationDialog(context, userInformation);
      },
      child: avatarContent,
    );
  }
}