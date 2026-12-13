import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/services/comment_composer_action.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/informations/subjects/comment_details.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/models/providers/user_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/bangumi_general_content_panels.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/fragments/ep_comment_tile.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:ff_annotation_route_core/ff_annotation_route_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// 当前页面仅限从用户动态与自身发帖时进入，正文强依赖 UserModel 缓存。
@FFRoute(name: '/TimelineChat')
class const BangumiTimelineChatPage({
  super.key,
  required final int timelineID,
  final String? message,
  final Function(int)? onDeleteAction,
  final Future? initialChatFuture,
}) extends StatefulWidget {
  @override
  State<BangumiTimelineChatPage> createState() => BangumiTimelineChatPageState();
}

class BangumiTimelineChatPageState extends State<BangumiTimelineChatPage> {
  Future<List<EpCommentDetails>>? repliesFuture;
  final List<EpCommentDetails> appendedReplies = [];

  @override
  void initState() {
    super.initState();
    initRepliesFuture();
  }

  @override
  void didUpdateWidget(covariant BangumiTimelineChatPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (
      oldWidget.timelineID != widget.timelineID ||
      oldWidget.initialChatFuture != widget.initialChatFuture
    ) {
      appendedReplies.clear();
      initRepliesFuture();
    }
  }

  void initRepliesFuture() {
    if (widget.timelineID == 0) {
      repliesFuture = null;
      return;
    }

    final Future<dynamic> rawFuture =
      widget.initialChatFuture ??
      HttpApiClient.client.get(BangumiAPIUrls.timelineReply(widget.timelineID));

    repliesFuture = rawFuture.then((response) {
      final dynamic responseData = response?.data;
      if (responseData is! List) return const <EpCommentDetails>[];

      final List<EpCommentDetails> parsed = loadEpCommentDetails(responseData);
      for (int i = 0; i < parsed.length; i++) {
        parsed[i].epCommentIndex = '${i + 2}';
      }
      return parsed;
    });
  }

  EpCommentDetails resolveAuthorCommentDetails() {
    final CommentDetails currentCommentDetail;

    if (widget.message != null) {
      currentCommentDetail = CommentDetails()
        ..comment = widget.message
        ..userInformation = AccountModel.loginedUserInformations.userInformation
        ..commentTimeStamp = DateTime.now().millisecondsSinceEpoch ~/ 1000
        ..commentReactions = {};
    } else {
      currentCommentDetail = UserModel.timelineChatsData[widget.timelineID] ?? CommentDetails();
    }

    return EpCommentDetails(commentID: widget.timelineID)
      ..epCommentIndex = '1'
      ..comment = currentCommentDetail.comment
      ..userInformation = currentCommentDetail.userInformation
      ..commentTimeStamp = currentCommentDetail.commentTimeStamp
      ..commentReactions = currentCommentDetail.commentReactions;
  }

  void handleOpenReplyComposer() {
    openCommentComposerAction(
      context,
      contentID: widget.timelineID,
      titleText: '时间线 #${widget.timelineID}',
      postCommentType: PostCommentType.replyTimeline,
      onSendMessage: (message) {
        if (!mounted || message.$2 is! String) return;
        setState(() {
          appendedReplies.add(
            EpCommentDetails()
              ..userInformation = AccountModel.loginedUserInformations.userInformation
              ..commentID = message.$1
              ..comment = message.$2 as String
              ..commentTimeStamp = DateTime.now().millisecondsSinceEpoch ~/ 1000,
          );
        });
      },
    );
  }

  void handleDeleteTimeline(String? content) {
    if (content != null) return;

    final accountModel = context.read<AccountModel>();
    final Color themeColor = getCurrentThemeColor(context);

    accountModel.postContent(
      subjectID: widget.timelineID,
      postContentType: PostCommentType.postTimeline,
      actionType: UserContentActionType.delete,
      fallbackAction: (message) {
        showRequestSnackBar(
          message: message,
          requestStatus: false,
          backgroundColor: themeColor,
        );
      },
    ).then((resultID) {
      if (!mounted || resultID == 0) return;
      debugPrint('timelineID: $resultID 删除成功');
      widget.onDeleteAction?.call(resultID);
      Navigator.pop(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final bool isLandscape = MediaQuery.sizeOf(context).width >= kGeneralContentLandscapeBreakpoint;

    if (widget.timelineID == 0) {
      return Scaffold(
        backgroundColor: palette.canvas,
        body: Column(
          children: [
            SafeArea(
              bottom: false,
              child: GeneralContentHeaderBar(
                titleText: '时间线ID错误',
                isLandscape: isLandscape,
              ),
            ),

            Expanded(
              child: Center(
                child: Padding(
                  padding: Padding24,
                  child: AppSurfaceCard(
                    radius: 16,
                    padding: Padding24,
                    elevated: true,
                    child: ScalableText(
                      '时间线ID无效或已失效',
                      style: TextStyle(
                        fontSize: AppFontSize.s15,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final EpCommentDetails authorCommentDetails = resolveAuthorCommentDetails();
    final String webUrl = BangumiWebUrls.timelineReplies('user', widget.timelineID);

    final Widget mainScrollView = SingleChildScrollView(
      padding: EdgeInsets.only(
        top: isLandscape ? 18 : 12,
        bottom: MediaQuery.paddingOf(context).bottom + 24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          TimelineChatAuthorContentCard(
            timelineID: widget.timelineID,
            authorCommentData: authorCommentDetails,
            isLandscape: isLandscape,
            onUpdateComment: handleDeleteTimeline,
          ),

          TimelineChatRepliesCard(
            timelineID: widget.timelineID,
            repliesFuture: repliesFuture!,
            appendedReplies: appendedReplies,
            isLandscape: isLandscape,
          ),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: palette.canvas,
      body: Column(
        children: [
          SafeArea(
            bottom: false,
            child: GeneralContentHeaderBar(
              titleText: '时间线 #${widget.timelineID}',
              isLandscape: isLandscape,
              webUrl: webUrl,
              onReplyTap: handleOpenReplyComposer,
            ),
          ),

          Expanded(
            child: GeneralContentTwoColumnLayout(
              isLandscape: isLandscape,
              mainScrollView: mainScrollView,
              sidebarChildren: [
                GeneralContentAuthorInformationCard(
                  authorUser: authorCommentDetails.userInformation,
                ),

                TimelineChatActionPanel(onReplyTap: handleOpenReplyComposer),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 时间线吐槽主楼作者内容卡片（#1）：顶部类型标签 + EpCommentTile 正文。
class const TimelineChatAuthorContentCard({
  super.key,
  required final int timelineID,
  required final EpCommentDetails authorCommentData,
  required final bool isLandscape,
  required final Function(String?) onUpdateComment,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final postTypeBadge = resolvePostTypeBadgeColor(PostCommentType.postTimeline, palette);

    return AppSurfaceCard(
      radius: isLandscape ? 18 : 12,
      padding: EdgeInsets.zero,
      elevated: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isLandscape ? 18 : 12,
              vertical: 12,
            ),
            child: Row(
              spacing: 6,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(
                    color: postTypeBadge.backgroundColor,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: ScalableText(
                    postTypeBadge.label,
                    style: TextStyle(
                      fontSize: AppFontSize.s12,
                      color: postTypeBadge.foregroundColor,
                    ),
                  ),
                ),

                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(
                    color: palette.accentSoft,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: ScalableText(
                    '#$timelineID',
                    style: TextStyle(
                      fontSize: AppFontSize.s12,
                      color: palette.accent,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SocialHubDivider(),

          EpCommentTile(
            contentID: timelineID,
            epCommentData: authorCommentData,
            postCommentType: PostCommentType.postTimeline,
            contentPadding: isLandscape ? const EdgeInsets.all(18) : Padding12,
            onUpdateComment: onUpdateComment,
          ),
        ],
      ),
    );
  }
}

/// 时间线吐槽回复列表卡片。
class const TimelineChatRepliesCard({
  super.key,
  required final int timelineID,
  required final Future<List<EpCommentDetails>> repliesFuture,
  required final List<EpCommentDetails> appendedReplies,
  required final bool isLandscape,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return AppSurfaceCard(
      radius: isLandscape ? 18 : 12,
      padding: EdgeInsets.zero,
      elevated: true,
      child: FutureBuilder<List<EpCommentDetails>>(
        future: repliesFuture,
        builder: (_, snapshot) {
          final bool isDone = snapshot.connectionState == ConnectionState.done;
          final List<EpCommentDetails> serverReplies =
            (isDone && !snapshot.hasError && snapshot.data != null) ?
            snapshot.data! :
            const [];
          final int totalCount = serverReplies.length + appendedReplies.length;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isLandscape ? 18 : 12,
                  vertical: 12,
                ),
                child: Row(
                  spacing: 6,
                  children: [
                    ScalableText(
                      '回复',
                      style: TextStyle(
                        fontSize: AppFontSize.s16,
                        color: palette.textPrimary,
                      ),
                    ),

                    if (isDone)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: palette.subtle,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: ScalableText(
                          '$totalCount',
                          style: TextStyle(
                            fontSize: AppFontSize.s12,
                            color: palette.textSecondary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              const SocialHubDivider(),

              if (!isDone)
                Padding(
                  padding: Padding24,
                  child: Center(
                    child: CircularProgressIndicator(
                      color: palette.accent,
                      strokeWidth: 2.5,
                    ),
                  ),
                )
              else if (totalCount == 0)
                Padding(
                  padding: Padding24,
                  child: Center(
                    child: ScalableText(
                      '该时间线吐槽暂无回复...',
                      style: TextStyle(
                        fontSize: AppFontSize.s14,
                        color: palette.textTertiary,
                      ),
                    ),
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: totalCount,
                  separatorBuilder: (_, _) => const SocialHubDivider(),
                  itemBuilder: (_, index) {
                    final EpCommentDetails replyData =
                      index < serverReplies.length ?
                      serverReplies[index] :
                      (appendedReplies[index - serverReplies.length]..epCommentIndex = '${index + 2}');

                    return EpCommentTile(
                      contentID: timelineID,
                      postCommentType: PostCommentType.replyTimeline,
                      epCommentData: replyData,
                      contentPadding: isLandscape ? const EdgeInsets.all(18) : Padding12,
                    );
                  },
                ),
            ],
          );
        },
      ),
    );
  }
}

/// 桌面右侧栏操作卡片：独立时间线吐槽说明与「回复本条吐槽」扁平按钮。
class const TimelineChatActionPanel({
  super.key,
  required final VoidCallback onReplyTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final bool isLogined = context.watch<AccountModel>().isLogined();

    return AppSurfaceCard(
      radius: 16,
      padding: Padding16,
      elevated: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              ScalableText(
                '时间线吐槽',
                style: TextStyle(
                  fontSize: AppFontSize.s16,
                  color: palette.textPrimary,
                ),
              ),

              ScalableText(
                '浏览该条时间线下的班友互动回复',
                style: TextStyle(
                  fontSize: AppFontSize.s12,
                  color: palette.textTertiary,
                ),
              ),
            ],
          ),

          const SocialHubDivider(),

          SocialHubPrimaryButton(
            label: '回复本条吐槽',
            icon: Icons.edit_outlined,
            expand: true,
            useDisabledStyle: !isLogined,
            onTap: onReplyTap,
          ),
        ],
      ),
    );
  }
}
