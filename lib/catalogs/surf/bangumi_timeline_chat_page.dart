import 'package:bangu_lite/internal/bangumi_define/logined_user_action_const.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/informations/subjects/comment_details.dart';
import 'package:bangu_lite/models/informations/surf/user_details.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/models/providers/user_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/bangumi_general_content_panels.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/fragments/animated/animated_transition.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_content_appbar.dart';
import 'package:bangu_lite/widgets/fragments/ep_comment_tile.dart';
import 'package:bangu_lite/widgets/fragments/request_snack_bar.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:easy_refresh/easy_refresh.dart';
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
  Future? timelineChatFuture;

  final GlobalKey<AnimatedListState> animatedListKey = GlobalKey();
  final Map<int, String> userCommentMap = {};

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
        setState(() {
          userCommentMap.addAll({userCommentMap.length: message.$2 as String});
        });
        animatedListKey.currentState?.insertItem(0);
      },
    );
  }

  void handleDeleteTimeline(String? content) {
    if (content != null) return;

    final accountModel = context.read<AccountModel>();
    void invokePopout() => Navigator.pop(context);

    accountModel.postContent(
      subjectID: widget.timelineID,
      postContentType: PostCommentType.postTimeline,
      actionType: UserContentActionType.delete,
      fallbackAction: (message) {
        showRequestSnackBar(
          message: message,
          requestStatus: false,
          backgroundColor: getCurrentThemeColor(context),
        );
      },
    ).then((resultID) {
      if (resultID != 0) {
        debugPrint("timelineID: $resultID 删除成功");
        widget.onDeleteAction?.call(resultID);
        invokePopout();
      }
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

    timelineChatFuture ??=
      widget.initialChatFuture ??
      HttpApiClient.client.get(BangumiAPIUrls.timelineReply(widget.timelineID));

    final EpCommentDetails authorCommentDetails = resolveAuthorCommentDetails();
    final String webUrl = BangumiWebUrls.timelineReplies('user', widget.timelineID);

    final Widget mainScrollView = EasyRefresh(
      child: SingleChildScrollView(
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
              timelineChatFuture: timelineChatFuture!,
              animatedListKey: animatedListKey,
              userCommentMap: userCommentMap,
              isLandscape: isLandscape,
            ),
          ],
        ),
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
            child:
              isLandscape ?
              TimelineChatLandscape(
                mainScrollView: mainScrollView,
                authorUser: authorCommentDetails.userInformation,
                onReplyTap: handleOpenReplyComposer,
              ) :
              GeneralContentPortrait(mainScrollView: mainScrollView),
          ),
        ],
      ),
    );
  }
}

/// 独立时间线吐槽桌面宽屏双栏布局：左侧主楼与回复流，右侧楼主卡片与快捷回复卡片。
class const TimelineChatLandscape({
  super.key,
  required final Widget mainScrollView,
  required final UserInformation? authorUser,
  required final VoidCallback onReplyTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 18,
        children: [
          Expanded(child: mainScrollView),

          SizedBox(
            width: kGeneralContentSidebarWidth,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(top: 18, bottom: 24),
              child: Column(
                spacing: 12,
                children: [
                  GeneralContentAuthorInformationCard(authorUser: authorUser),

                  TimelineChatActionPanel(onReplyTap: onReplyTap),
                ],
              ),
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
  required final Future timelineChatFuture,
  required final GlobalKey<AnimatedListState> animatedListKey,
  required final Map<int, String> userCommentMap,
  required final bool isLandscape,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return AppSurfaceCard(
      radius: isLandscape ? 18 : 12,
      padding: EdgeInsets.zero,
      elevated: true,
      child: FutureBuilder(
        future: timelineChatFuture,
        builder: (_, snapshot) {
          final bool isDone = snapshot.connectionState == ConnectionState.done;
          final dynamic responseData = isDone && !snapshot.hasError ? snapshot.data?.data : null;
          final List<EpCommentDetails> timelineChatData =
            responseData is List ? loadEpCommentDetails(responseData) : const [];
          final int totalCount = timelineChatData.length + userCommentMap.length;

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
              else if (timelineChatData.isEmpty && userCommentMap.isEmpty)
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
                AnimatedList.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  key: animatedListKey,
                  initialItemCount: totalCount,
                  separatorBuilder: (_, _, _) => const SocialHubDivider(),
                  removedSeparatorBuilder: (_, _, _) => const SocialHubDivider(),
                  itemBuilder: (_, contentCommentIndex, animation) {
                    if (contentCommentIndex >= timelineChatData.length) {
                      final currentEpCommentDetails = EpCommentDetails()
                        ..userInformation = AccountModel.loginedUserInformations.userInformation
                        ..commentID = null
                        ..comment = userCommentMap[contentCommentIndex - timelineChatData.length]
                        ..epCommentIndex = '${contentCommentIndex + 2}'
                        ..commentTimeStamp = DateTime.now().millisecondsSinceEpoch ~/ 1000;

                      return fadeSizeTransition(
                        animation: animation,
                        child: EpCommentTile(
                          postCommentType: PostCommentType.replyTimeline,
                          contentID: timelineID,
                          epCommentData: currentEpCommentDetails,
                          contentPadding: isLandscape ? const EdgeInsets.all(18) : Padding12,
                        ),
                      );
                    }

                    return EpCommentTile(
                      contentID: timelineID,
                      postCommentType: PostCommentType.replyTimeline,
                      epCommentData:
                        timelineChatData[contentCommentIndex]
                          ..epCommentIndex = '${contentCommentIndex + 2}',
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
