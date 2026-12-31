import 'dart:io';

import 'package:animations/animations.dart';
import 'package:bangu_lite/routes/ios_swipe_back_route.dart';
import 'package:flutter/material.dart';

class const TransitionContainer({
  super.key,
  required final Widget next,
  required final CloseContainerBuilder builder,
  final ShapeBorder shape = const RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(12.0)),
  ),
  final ContainerTransitionType transitionType = ContainerTransitionType.fadeThrough,
  final Duration transitionDuration = const Duration(milliseconds: 360),
  final Color? closedColor,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    if (Platform.isIOS) {
      return Material(
        color: closedColor ?? Colors.transparent,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: builder(
          context,
          () {
            Navigator.of(context).push<void>(
              IosSwipeBackPageRoute<void>(
                builder: (_) => next,
              ),
            );
          },
        ),
      );
    }

    final theme = Theme.of(context);
    return OpenContainer(
      closedColor:
      closedColor ?? theme.scaffoldBackgroundColor.withValues(alpha: 0.0),
      openColor: theme.scaffoldBackgroundColor,
      openElevation: 0.0,
      closedElevation: 0.0,
      closedShape: shape,
      transitionType: transitionType,
      transitionDuration: transitionDuration,
      openBuilder: (_, _) => next,
      tappable: false,
      closedBuilder: (closedContext, action) => Material(
        type: MaterialType.transparency,
        child: builder(closedContext, action),
      ),
    );
  }
}
