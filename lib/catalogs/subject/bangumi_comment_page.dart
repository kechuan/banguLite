import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/get.dart';
@FFAutoImport()
import 'package:bangu_lite/models/providers/comment_model.dart';
import 'package:bangu_lite/widgets/components/bangumi_comments.dart';
import 'package:bangu_lite/widgets/dialogs/warp_page_dialog.dart';
import 'package:bangu_lite/widgets/fragments/error_load_prompt.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:ff_annotation_route_core/ff_annotation_route_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

@FFRoute(name: '/subjectComment')
class const BangumiCommentPage({
  super.key,
  required final CommentModel commentModel,
  required final int subjectID,
  final Color? bangumiThemeColor,
  final String? name,
}) extends StatefulWidget {
  @override
  State<BangumiCommentPage> createState() => _BangumiCommentPageState();
}

class _BangumiCommentPageState extends State<BangumiCommentPage> {
  final PageController commentPageController = PageController();
  late Future<void> commentLengthFuture;

  @override
  void initState() {
    super.initState();
    commentLengthFuture = widget.commentModel.getCommentLength(widget.subjectID);
  }

  @override
  void dispose() {
    commentPageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 给每个番剧页面单独传递 CommentProvider，避免页面跳转间状态串扰
    return Theme(
      data: ThemeData(
        brightness: Theme.brightnessOf(context),
        colorSchemeSeed: getDetailRenderColor(context, widget.bangumiThemeColor),
        fontFamilyFallback: convertSystemFontFamily(),
      ),
      child: ChangeNotifierProvider.value(
        value: widget.commentModel,
        builder: (context, _) {
          return Scaffold(
            appBar: AppBar(
              title: ScalableText(widget.name ?? "comments Detail"),
              actions: [
                IconButton(
                  onPressed: () => showWrapPageDialog(context, commentPageController),
                  icon: const Icon(Icons.wrap_text_outlined),
                ),
              ],
            ),
            body: FutureBuilder<void>(
              future: commentLengthFuture,
              builder: (_, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: ErrorLoadPrompt(
                      message: snapshot.error,
                      onRetryAction: () {
                        setState(() {
                          commentLengthFuture =
                            widget.commentModel.getCommentLength(widget.subjectID);
                        });
                      },
                    ),
                  );
                }

                if (snapshot.connectionState == ConnectionState.done) {
                  return CommentView(
                    totalPageLength: convertTotalCommentPage(
                      widget.commentModel.commentLength,
                      10,
                    ),
                    commentPageController: commentPageController,
                    bangumiThemeColor: widget.bangumiThemeColor,
                    subjectID: widget.subjectID,
                  );
                }

                return const CommentLoading();
              },
            ),
          );
        },
      ),
    );
  }
}
