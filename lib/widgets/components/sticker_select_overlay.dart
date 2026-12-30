

import 'dart:math';

import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/internal/utils/judge.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';


class StickerSelectOverlay({
  required final BuildContext context,
  final LayerLink? buttonLayerLink,
  final PostCommentType? postCommentType,
  final Function(int)? onStick,
}) {

  final opacityListenable = ValueNotifier<double>(0.0);

  static const double overlayHeight = 150;

  OverlayEntry? currentEntry;
  bool isOverlayActived = false;

  bool measurePopUpDirection() {
    final renderBox = context.findRenderObject() as RenderBox;
    final offset = renderBox.localToGlobal(Offset.zero);

    //屏幕高度 - 按钮底部的 Y 坐标
    double spaceBelow = MediaQuery.sizeOf(context).height - (offset.dy + renderBox.size.height);

    return spaceBelow < overlayHeight;

  }

  void showStickerSelectOverlay(int? commentID) {

    if (commentID == null) return;

    if (isOverlayActived) {
      opacityListenable.value = 0.0;
    }

    else {

      OverlayState overlayState = Overlay.of(context); //refresh OverlayState?      
      overlayState.insert(currentEntry ?? createOverlay(commentID));

      isOverlayActived = true;
    }

  }

  void closeStickerSelectFieldOverlay() {

    if (isOverlayActived) {
      currentEntry?.remove();
      isOverlayActived = false;
    }

  }

  OverlayEntry createOverlay(
    int commentID
  ) {
    final palette = AppSurfacePalette.of(context);

    return currentEntry ??= OverlayEntry(

      builder: (_) {

        debugPrint("overlay rebuild");

        //perfect work.
        WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
          opacityListenable.value = 1.0;
        });

        return TapRegion(
          groupId: 'stickerSelectOverlay',
          consumeOutsideTaps: true,
          onTapOutside: (event) {
            opacityListenable.value = 0.0;
          },
          child: ValueListenableBuilder(
            valueListenable: opacityListenable,
            builder: (_, opacityDegree, child) {
              return AnimatedOpacity(

                opacity: opacityDegree,

                duration: const Duration(milliseconds: 300),
                child: child!,
                onEnd: () {
                  if (opacityDegree == 1.0) {
                    debugPrint("trigged stickerOverlay Show,hashCode:$hashCode");
                  }

                  else {
                    closeStickerSelectFieldOverlay();
                    debugPrint("trigged stickerOverlay Close");
                  }

                },
              );
            },

            child: Stack(
              children: [

                Positioned(
                  height: 150,
                  width: min(250, MediaQuery.sizeOf(context).width),
                  child: CompositedTransformFollower(
                    showWhenUnlinked: true,
                    offset: Offset(-250, measurePopUpDirection() ? -overlayHeight : 45),
                    //offset: Offset(-250,),
                    //offset:buttonLayerLink!.leaderSize!.topLeft( Offset.zero),
                    link: buttonLayerLink!,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: palette.surface,
                        border: Border.all(
                          color: judgeDarknessMode(context) ? Colors.white : palette.border,
                        ),
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: palette.sectionShadow,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Material(
                          color: Colors.transparent,
                          child: Column(
                            spacing: 6,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [

                                  const SizedBox.shrink(),

                                  const ScalableText("贴纸选择"),

                                  IconButton(
                                    icon: const Icon(Icons.close),
                                    onPressed: () => opacityListenable.value = 0.0,
                                  )
                                ]

                              ),

                              Expanded(
                                child: GridView(
                                  padding: PaddingH6,
                                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 4
                                  ),
                                  children: List.generate(
                                    12, ((index) {
                                      return GridTile(
                                        child: InkResponse(
                                          onTap: () {

                                            invokeRequestSnackBar({String? message, bool? requestStatus}) => showRequestSnackBar(
                                              message: message,
                                              requestStatus: requestStatus,
                                              backgroundColor: getCurrentThemeColor(context)
                                            );

                                            final accountModel = context.read<AccountModel>();

                                            debugPrint("dataIndex:${stickerDataLike[index]}, postCommentType:$postCommentType, subject:$commentID");

                                            invokeRequestSnackBar();

                                            accountModel.toggleCommentLike(
                                              commentID, 
                                              stickerDataLike[index],
                                              postCommentType,
                                              fallbackAction: (message) {
                                                invokeRequestSnackBar(message: message, requestStatus: false);
                                              }
                                            ).then((result) {
                                                //这里就没办法联动了。。毕竟是overlay
                                                if (result) {

                                                  onStick?.call(stickerDataLike[index]);

                                                  invokeRequestSnackBar(message: "贴条成功", requestStatus: true);

                                                }

                                              });

                                            opacityListenable.value = 0.0;

                                          },
                                          child: Image.asset(
                                            convertBangumiStickerPath(convertStickerDatalike(stickerDataLike[index])),
                                            scale: 0.8,
                                          ),
                                        )
                                      );
                                    })
                                  ),
                                ),
                              ),

                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              ]
            ),

          ),
        );

      }
    );
  }

}

