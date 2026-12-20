import 'dart:math';

import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/lifecycle.dart';
import 'package:bangu_lite/internal/mdi_extendsion_icons.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/extension.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/informations/subjects/base_info.dart';
import 'package:bangu_lite/models/providers/base_model.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_content_appbar.dart';
import 'package:bangu_lite/widgets/fragments/refresh_indicator.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// 组合式「更多长评 / 更多讨论」通用列表页，替代原有抽象 State 继承体系。
class const BangumiGeneralMoreContentView<
  M extends BaseModel<int, I, dynamic>,
  I extends ContentInfo
>({
  super.key,
  required final M contentModel,
  required final String title,
  required final Future<void> Function({int? offset}) onLoadMore,
  required final void Function(BuildContext context, int index) onTapItem,
  final PostCommentType? postCommentType,
  final Color? bangumiThemeColor,
  final String? webUrl,
  final void Function(BuildContext context, (String title, String message) postData)? onPostContent,
}) extends StatefulWidget {
  @override
  State<BangumiGeneralMoreContentView<M, I>> createState() =>
    _BangumiGeneralMoreContentViewState<M, I>();
}

class _BangumiGeneralMoreContentViewState<
  M extends BaseModel<int, I, dynamic>,
  I extends ContentInfo
> extends LifecycleRouteState<BangumiGeneralMoreContentView<M, I>> {
  final ScrollController scrollController = ScrollController();
  final ValueNotifier<int> listRevisionNotifier = ValueNotifier<int>(0);

  @override
  void dispose() {
    scrollController.dispose();
    listRevisionNotifier.dispose();
    super.dispose();
  }

  Future<void> handleLoadMore() async {
    final int initialLength = widget.contentModel.contentListData.length;
    await widget.onLoadMore(offset: initialLength);

    if (!mounted) return;

    final int receiveLength = max(
      0,
      widget.contentModel.contentListData.length - initialLength,
    );

    if (receiveLength == 0) {
      fadeToaster(
        color: getCurrentThemeColor(context),
        context: context,
        message: "没有更多内容了",
      );
      return;
    }

    listRevisionNotifier.value += 1;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !scrollController.hasClients) return;
      scrollController.animateTo(
        scrollController.offset + 3 * kToolbarHeight,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final M contentModel = widget.contentModel;
    final Color cardThemeColor = getDetailRenderColor(context, widget.bangumiThemeColor);

    return Theme(
      data: ThemeData(
        brightness: Theme.brightnessOf(context),
        colorSchemeSeed: cardThemeColor,
        fontFamilyFallback: convertSystemFontFamily(),
      ),
      child: Scaffold(
        appBar: AppBar(
          leadingWidth: 0,
          leading: const SizedBox.shrink(),
          title: BangumiContentAppbar(
            titleText: widget.title,
            contentID: contentModel.subjectID,
            postCommentType: widget.postCommentType,
            webUrl: widget.webUrl,
            onSendMessage: (content) {
              if (content.$2 case final (String, String) postData) {
                widget.onPostContent?.call(context, postData);
                listRevisionNotifier.value += 1;
              }
            },
          ),
        ),
        body: EasyRefresh(
          scrollController: scrollController,
          footer: const TextFooter(),
          onLoad: handleLoadMore,
          child: ChangeNotifierProvider<M>.value(
            value: contentModel,
            builder: (innerContext, _) {
              return ValueListenableBuilder<int>(
                valueListenable: listRevisionNotifier,
                builder: (_, _, _) {
                  return Selector<M, int>(
                    selector: (_, model) => model.contentListData.length,
                    shouldRebuild: (previous, next) => previous != next,
                    builder: (_, _, _) {
                      final List<I> contentList = contentModel.contentListData;

                      return ListView.builder(
                        controller: scrollController,
                        itemCount: contentList.length,
                        itemBuilder: (_, index) {
                          if (contentList.isEmpty || contentList.first.id == 0) {
                            return const SizedBox.shrink();
                          }

                          final I item = contentList[index];
                          final int? createdSeconds = item.createdTime;
                          final String timeText =
                            createdSeconds != null ?
                            convertDateTimeToString(
                              DateTime.fromMillisecondsSinceEpoch(createdSeconds * 1000),
                            ) :
                            '';
                          final bool isBrightCard = cardThemeColor.computeLuminance() >= 0.4;

                          return Card(
                            color: cardThemeColor,
                            child: ListTile(
                              onTap: () => widget.onTapItem(innerContext, index),
                              title: ScalableText(
                                item.contentTitle ?? '',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isBrightCard ? cardThemeColor.darken(amount: 0.5) : null,
                                ),
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Row(
                                  children: [
                                    ScalableText(
                                      item.userInformation?.nickName ?? '',
                                      style: TextStyle(
                                        color: isBrightCard ? cardThemeColor.darken(amount: 0.35) : null,
                                      ),
                                    ),

                                    const Spacer(),

                                    DefaultTextStyle(
                                      style: TextStyle(
                                        color: isBrightCard ? cardThemeColor.darken(amount: 0.35) : null,
                                      ),
                                      child: Wrap(
                                        spacing: 6,
                                        crossAxisAlignment: WrapCrossAlignment.center,
                                        children: [
                                          if (timeText.isNotEmpty) ScalableText(timeText),
                                          Wrap(
                                            crossAxisAlignment: WrapCrossAlignment.center,
                                            spacing: 3,
                                            children: [
                                              const Icon(MdiExtendsionIcons.chat, size: 12),
                                              ScalableText("${item.repliesCount ?? 0}"),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}
