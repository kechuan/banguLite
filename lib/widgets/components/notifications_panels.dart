import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/bangumi_define/content_status_const.dart';
import 'package:bangu_lite/internal/custom_bbcode_tag.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/const.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/models/informations/surf/user_notification_details.dart';
import 'package:bangu_lite/models/providers/index_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/custom_bbcode_text.dart';
import 'package:bangu_lite/widgets/components/social_hub_scaffold.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_user_avatar.dart';
import 'package:bangu_lite/widgets/fragments/refresh_indicator.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';

/// 消息通知页宽窄屏切换断点。
const double kNotificationsLandscapeBreakpoint = 860;

/// 消息通知页桌面端右侧筛选栏固定宽度。
const double kNotificationsSidebarWidth = 316;

/// 消息通知分类：全部与提及仅包含非好友互动消息，好友独立分页展示。
enum NotificationFilterTab(
  final String label,
  final String sectionTitle,
  final String emptyLabel,
) {
  all('全部', '全部消息', '暂无消息通知'),
  mention('提及', '提及消息', '暂无提及消息'),
  friend('好友', '好友通知', '暂无好友通知');
}

/// 判断通知是否属于好友关系类通知（请求/通过）。
bool isFriendNotification(UserNotification notification) {
  return notification.notificationType == NotificationType.requestFriend ||
    notification.notificationType == NotificationType.acceptFriend;
}

/// 按所选分类过滤并按时间倒序排列通知列表。
List<UserNotification> filterNotificationsByTab(
  Iterable<UserNotification> notifications,
  NotificationFilterTab tab,
) {
  final List<UserNotification> filtered = notifications.where((item) {
    return switch (tab) {
      NotificationFilterTab.all => !isFriendNotification(item),
      NotificationFilterTab.mention =>
        !isFriendNotification(item) && item.notificationType?.isCall == true,
      NotificationFilterTab.friend => isFriendNotification(item),
    };
  }).toList()
    ..sort(
      (prev, next) => (next.createdTime ?? 0).compareTo(prev.createdTime ?? 0),
    );

  return filtered;
}

/// 是否存在未读好友通知（用于驱动「好友」标签右上角小红点）。
bool hasUnreadFriendNotification(Iterable<UserNotification> notifications) {
  return notifications.any(
    (item) => isFriendNotification(item) && item.isUnRead == true,
  );
}

/// 按分类统计各标签下未读通知数（仅计未读，避免已读数量产生有新消息的歧义）。
Map<NotificationFilterTab, int> countUnreadNotificationsByTab(
  Iterable<UserNotification> notifications,
) {
  int allUnread = 0;
  int mentionUnread = 0;
  int friendUnread = 0;

  for (final item in notifications) {
    if (item.isUnRead != true) continue;

    if (isFriendNotification(item)) {
      friendUnread += 1;
    } else {
      allUnread += 1;
      if (item.notificationType?.isCall == true) {
        mentionUnread += 1;
      }
    }
  }

  return {
    NotificationFilterTab.all: allUnread,
    NotificationFilterTab.mention: mentionUnread,
    NotificationFilterTab.friend: friendUnread,
  };
}

/// 是否存在任意未读通知（用于驱动「一键已读」按钮启用态）。
bool hasAnyUnreadNotification(Iterable<UserNotification> notifications) {
  return notifications.any((item) => item.isUnRead == true);
}

/// 解析通知目标跳转链接与 BBCode 引用文本。
({String link, String content}) resolveNotificationTarget(UserNotification notification) {
  final int sourceID = notification.sourceID ?? 0;
  final String title = notification.contentTitle ?? '';
  String referenceLink = '';
  String referenceContent = '';

  switch (notification.notificationType) {
    case NotificationType.groupTopicReply:
    case NotificationType.groupPostReply:
    case NotificationType.groupTopicCall:
      referenceLink = BangumiWebUrls.groupTopic(sourceID);

    case NotificationType.indexCommentPost:
    case NotificationType.indexCommentReply:
      referenceLink = BangumiWebUrls.indexComment(sourceID);

    case NotificationType.characterTopicReply:
    case NotificationType.characterPostReply:
    case NotificationType.characterTopicCall:
      referenceLink = BangumiWebUrls.character(sourceID);

    case NotificationType.subjectTopicReply:
    case NotificationType.subjectTopicPostReply:
    case NotificationType.subjectTopicCall:
      referenceLink = BangumiWebUrls.subjectTopic(sourceID);

    case NotificationType.blogReply:
    case NotificationType.blogPostReply:
    case NotificationType.blogPostCall:
      referenceLink = BangumiWebUrls.userBlog(sourceID);

    case NotificationType.subjectEPPost:
    case NotificationType.subjectEPPostReply:
    case NotificationType.subjectEPPostCall:
      referenceLink = BangumiWebUrls.ep(sourceID);

    case NotificationType.timelineReply:
    case NotificationType.indexTimelineCall:
      if (title == '吐槽') {
        referenceLink = '${BangumiAPIUrls.timelineReply(sourceID)}?timelineID=$sourceID';
      } else {
        referenceLink = BangumiWebUrls.indexComment(sourceID);
      }

    case NotificationType.requestFriend:
    case NotificationType.acceptFriend:
      break;

    default:
      referenceContent = '$title id:$sourceID';
  }

  if (referenceLink.isNotEmpty) {
    if (notification.relatedID != null && notification.relatedID != 0) {
      final String separator = referenceLink.contains('?') ? '&' : '?';
      referenceLink += '${separator}sourceTitle=${BangumiPrivateHubType.email.typeName}';
      referenceLink += '#post_${notification.relatedID}';
    }

    referenceContent = '[url=$referenceLink]$title[/url]';
  }

  return (link: referenceLink, content: referenceContent);
}

/// 组装单条通知展示用的 BBCode 正文。
String buildNotificationMessageBBCode(
  UserNotification notification,
  String referenceContent,
) {
  final bool isFriendNotice = isFriendNotification(notification);
  final String suffix =
    isFriendNotice ?
    '' :
    (notification.notificationType?.isCall == true ? '中提及了你' : '中回复了你');

  return '[url=${BangumiWebUrls.user('${notification.userInformation?.userName}')}]${notification.userInformation?.getName()}[/url] '
    '${notification.notificationType?.notificationTypeName ?? ''} '
    '$referenceContent '
    '$suffix';
}

/// 根据通知类型解析语义标签文案与配色对。
({String label, Color backgroundColor, Color foregroundColor}) resolveNotificationTypeBadge(
  NotificationType? type,
  AppSurfacePalette palette,
) {
  if (type?.isCall == true) {
    return (label: '@提及', backgroundColor: palette.rubySoft, foregroundColor: palette.rubyFg);
  }

  return switch (type) {
    NotificationType.groupTopicReply || NotificationType.groupPostReply => (
      label: '小组回复',
      backgroundColor: palette.seaSoft,
      foregroundColor: palette.seaFg,
    ),
    NotificationType.subjectEPPost || NotificationType.subjectEPPostReply => (
      label: '章节回复',
      backgroundColor: palette.amberSoft,
      foregroundColor: palette.amberFg,
    ),
    NotificationType.blogReply || NotificationType.blogPostReply => (
      label: '日志回复',
      backgroundColor: palette.amberSoft,
      foregroundColor: palette.amberFg,
    ),
    NotificationType.subjectTopicReply ||
    NotificationType.subjectTopicPostReply ||
    NotificationType.characterTopicReply ||
    NotificationType.characterPostReply ||
    NotificationType.indexCommentPost ||
    NotificationType.indexCommentReply => (
      label: '条目评论',
      backgroundColor: palette.amberSoft,
      foregroundColor: palette.amberFg,
    ),
    NotificationType.timelineReply => (
      label: '时间线',
      backgroundColor: palette.subtle,
      foregroundColor: palette.textSecondary,
    ),
    NotificationType.requestFriend => (
      label: '好友请求',
      backgroundColor: palette.machaSoft,
      foregroundColor: palette.machaFg,
    ),
    NotificationType.acceptFriend => (
      label: '好友动态',
      backgroundColor: palette.machaSoft,
      foregroundColor: palette.machaFg,
    ),
    _ => (
      label: '系统通知',
      backgroundColor: palette.subtle,
      foregroundColor: palette.textSecondary,
    ),
  };
}

/// 桌面端消息通知主视图：左侧流体卡片列表 + 右侧分类侧栏与等宽「一键已读」按钮。
class const NotificationsLandscapeView({
  super.key,
  required final double viewportWidth,
  required final NotificationFilterTab activeTab,
  required final int activeItemCount,
  required final Map<NotificationFilterTab, int> unreadTabCounts,
  required final bool hasUnreadFriend,
  required final bool hasAnyUnread,
  required final ValueChanged<NotificationFilterTab> onSelectTab,
  required final VoidCallback onMarkAllRead,
  required final Widget feedStack,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final double horizontalPadding = indexHorizontalPadding(viewportWidth);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        18,
        horizontalPadding,
        MediaQuery.paddingOf(context).bottom + 18,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 18,
        children: [
          Expanded(
            child: AppSurfaceCard(
              radius: 18,
              padding: Padding12,
              elevated: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: Padding6,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        ScalableText(
                          activeTab.sectionTitle,
                          style: TextStyle(
                            fontSize: AppFontSize.s14,
                            color: palette.textSecondary,
                          ),
                        ),
                        ScalableText(
                          '共 $activeItemCount 条',
                          style: TextStyle(
                            fontSize: AppFontSize.s12,
                            color: palette.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const Padding(
                    padding: PaddingV6,
                    child: SocialHubDivider(),
                  ),

                  Expanded(child: feedStack),
                ],
              ),
            ),
          ),

          SizedBox(
            width: kNotificationsSidebarWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 18,
              children: [
                NotificationsFilterSidebarCard(
                  activeTab: activeTab,
                  unreadTabCounts: unreadTabCounts,
                  hasUnreadFriend: hasUnreadFriend,
                  onSelectTab: onSelectTab,
                ),

                NotificationsMarkAllReadButton(
                  enabled: hasAnyUnread,
                  onTap: onMarkAllRead,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 桌面端右侧分类筛选卡。
class const NotificationsFilterSidebarCard({
  super.key,
  required final NotificationFilterTab activeTab,
  required final Map<NotificationFilterTab, int> unreadTabCounts,
  required final bool hasUnreadFriend,
  required final ValueChanged<NotificationFilterTab> onSelectTab,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return AppSurfaceCard(
      radius: 18,
      padding: Padding12,
      elevated: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          Padding(
            padding: Padding6,
            child: ScalableText(
              '通知分类',
              style: TextStyle(
                fontSize: AppFontSize.s14,
                color: palette.textSecondary,
              ),
            ),
          ),

          for (final tab in NotificationFilterTab.values)
            NotificationsSidebarFilterRow(
              tab: tab,
              unreadCount: unreadTabCounts[tab] ?? 0,
              selected: tab == activeTab,
              showRedDot: tab == NotificationFilterTab.friend && hasUnreadFriend,
              onTap: () => onSelectTab(tab),
            ),

          const Padding(
            padding: PaddingV6,
            child: SocialHubDivider(),
          ),

          Padding(
            padding: Padding6,
            child: ScalableText(
              '「全部」与「提及」展示帖子、条目与时间线互动；「好友」独立展示好友请求与通过动态。',
              style: TextStyle(
                fontSize: AppFontSize.s12,
                color: palette.textTertiary,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 桌面端右侧单个分类筛选项（仅在存在未读消息时展示未读数字徽章）。
class const NotificationsSidebarFilterRow({
  super.key,
  required final NotificationFilterTab tab,
  required final int unreadCount,
  required final bool selected,
  required final bool showRedDot,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Material(
      color: selected ? palette.accentSoft : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        hoverColor: palette.subtle.withValues(alpha: 0.65),
        child: Padding(
          padding: PaddingH12V6,
          child: SizedBox(
            height: 30,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              spacing: 12,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ScalableText(
                      tab.label,
                      style: TextStyle(
                        fontSize: AppFontSize.s14,
                        fontWeight: selected ? FontWeight.bold : null,
                        color: selected ? palette.accent : palette.textPrimary,
                      ),
                    ),

                    if (showRedDot)
                      Padding(
                        padding: const EdgeInsets.only(left: 2, top: 2),
                        child: Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: palette.danger,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),

                if (unreadCount > 0)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: selected ? palette.surface : palette.subtle,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      child: ScalableText(
                        '$unreadCount',
                        style: TextStyle(
                          fontSize: AppFontSize.s12,
                          fontWeight: FontWeight.bold,
                          color: selected ? palette.accent : palette.textSecondary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 桌面端右侧等宽「一键已读」扁平主按钮（纯文案，不含勾选图标）。
class const NotificationsMarkAllReadButton({
  super.key,
  required final bool enabled,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: enabled ? null : Border.all(color: palette.border),
        boxShadow: enabled ? palette.buttonShadow : null,
      ),
      child: Material(
        color: enabled ? palette.accent : palette.subtle,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onTap : null,
          child: SizedBox(
            height: 48,
            width: double.infinity,
            child: Center(
              child: ScalableText(
                '一键已读',
                style: TextStyle(
                  fontSize: AppFontSize.s15,
                  color: enabled ? palette.onAccent : palette.textDisabled,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 移动端消息通知主视图：同行分类胶囊 + 右置「一键已读」 + 单卡片列表流。
class const NotificationsPortraitView({
  super.key,
  required final NotificationFilterTab activeTab,
  required final bool hasUnreadFriend,
  required final bool hasAnyUnread,
  required final ValueChanged<NotificationFilterTab> onSelectTab,
  required final VoidCallback onMarkAllRead,
  required final Widget feedStack,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        12,
        12,
        12,
        MediaQuery.paddingOf(context).bottom + 12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            spacing: 6,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  for (final tab in NotificationFilterTab.values)
                    NotificationsMobileFilterPill(
                      label: tab.label,
                      selected: tab == activeTab,
                      showRedDot:
                        tab == NotificationFilterTab.friend && hasUnreadFriend,
                      onTap: () => onSelectTab(tab),
                    ),
                ],
              ),

              Material(
                color: hasAnyUnread ? palette.accentSoft : palette.subtle,
                borderRadius: BorderRadius.circular(12),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: hasAnyUnread ? onMarkAllRead : null,
                  child: SizedBox(
                    height: 30,
                    child: Padding(
                      padding: PaddingH12,
                      child: Center(
                        child: ScalableText(
                          '一键已读',
                          style: TextStyle(
                            fontSize: AppFontSize.s13,
                            color:
                              hasAnyUnread ? palette.accent : palette.textDisabled,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),

          Expanded(
            child: AppSurfaceCard(
              radius: 18,
              padding: Padding12,
              elevated: true,
              child: feedStack,
            ),
          ),
        ],
      ),
    );
  }
}

/// 移动端顶部分类胶囊（「好友」红点紧贴胶囊右上内侧，不外飘）。
class const NotificationsMobileFilterPill({
  super.key,
  required final String label,
  required final bool selected,
  required final bool showRedDot,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return Material(
      color: selected ? palette.accentSoft : palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color:
            selected ?
            palette.accent.withValues(alpha: 0.35) :
            palette.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 30,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Padding(
                padding: PaddingH12,
                child: ScalableText(
                  label,
                  style: TextStyle(
                    fontSize: AppFontSize.s13,
                    fontWeight: selected ? FontWeight.bold : null,
                    color: selected ? palette.accent : palette.textSecondary,
                  ),
                ),
              ),

              if (showRedDot)
                Positioned(
                  top: 4,
                  right: 4,
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: palette.danger,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 独立可下拉刷新的通知列表容器（互动消息流与好友消息流各自持有独立 ListView）。
class const NotificationsFeedList({
  super.key,
  required final ScrollController scrollController,
  required final List<UserNotification> items,
  required final bool isLoading,
  required final bool refreshOnStart,
  required final String emptyLabel,
  required final Future<void> Function() onRefresh,
  required final void Function(UserNotification notification, String targetLink) onOpenTarget,
  required final ValueChanged<UserNotification> onAcceptFriend,
  required final ValueChanged<UserNotification> onRejectFriend,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);

    return EasyRefresh(
      scrollController: scrollController,
      header: const TextHeader(),
      callRefreshOverOffset: 6,
      refreshOnStart: refreshOnStart,
      onRefresh: onRefresh,
      child:
        (isLoading && items.isEmpty) ?
        ListView(
          controller: scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(
              height: 180,
              child: Center(child: CircularProgressIndicator()),
            ),
          ],
        ) :
        ListView.separated(
          controller: scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 12),
          itemCount: items.isEmpty ? 1 : items.length,
          separatorBuilder: (_, _) => const SizedBox(height: 6),
          itemBuilder: (_, index) {
            if (items.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 48),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      ScalableText(
                        '¯\\_(ツ)_/¯',
                        style: TextStyle(
                          fontSize: AppFontSize.s16,
                          color: palette.textSecondary,
                        ),
                      ),
                      ScalableText(
                        emptyLabel,
                        style: TextStyle(
                          fontSize: AppFontSize.s12,
                          color: palette.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            final UserNotification notification = items[index];

            return NotificationListTile(
              notification: notification,
              onOpenTarget: (targetLink) => onOpenTarget(notification, targetLink),
              onAcceptFriend: () => onAcceptFriend(notification),
              onRejectFriend: () => onRejectFriend(notification),
            );
          },
        ),
    );
  }
}

/// 单条通知卡片（未读白/亮底主题细框 + 已读柔和 postInset 底，替代模糊半透明 Opacity）。
class const NotificationListTile({
  super.key,
  required final UserNotification notification,
  required final ValueChanged<String> onOpenTarget,
  required final VoidCallback onAcceptFriend,
  required final VoidCallback onRejectFriend,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final target = resolveNotificationTarget(notification);
    final bool isUnread = notification.isUnRead == true;
    final bool isNavigable =
      !isFriendNotification(notification) &&
      notification.notificationType != NotificationType.unknown &&
      target.link.isNotEmpty;
    final bool showFriendRequestActions =
      notification.notificationType == NotificationType.requestFriend && isUnread;
    final typeBadge = resolveNotificationTypeBadge(
      notification.notificationType,
      palette,
    );

    return Material(
      color: isUnread ? palette.surface : palette.postInset,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color:
            isUnread ?
            palette.accent.withValues(alpha: 0.40) :
            palette.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: isNavigable ? () => onOpenTarget(target.link) : null,
        child: Padding(
          padding: Padding12,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              BangumiUserAvatar(
                size: 42,
                userInformation: notification.userInformation,
              ),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 6,
                  children: [
                    Row(
                      spacing: 6,
                      children: [
                        if (isUnread)
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: palette.accent,
                              shape: BoxShape.circle,
                            ),
                          ),

                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: typeBadge.backgroundColor,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            child: ScalableText(
                              typeBadge.label,
                              style: TextStyle(
                                fontSize: AppFontSize.s12,
                                color: typeBadge.foregroundColor,
                              ),
                            ),
                          ),
                        ),

                        const Spacer(),

                        ScalableText(
                          covertDisplayRecordTime(notification.createdTime),
                          style: TextStyle(
                            fontSize: AppFontSize.s12,
                            color: isUnread ? palette.accent : palette.textTertiary,
                          ),
                        ),
                      ],
                    ),

                    AdapterBBCodeText(
                      data: buildNotificationMessageBBCode(notification, target.content),
                      stylesheet: appDefaultBBStyleSheet(
                        context,
                        fontSize: AppFontSize.s14,
                        lineHeight: 1.45,
                        textColor: isUnread ? palette.textPrimary : palette.textSecondary,
                        linkColor: palette.resolveReadableColor(null),
                        underlineLinks: false,
                      ),
                    ),

                    if (showFriendRequestActions)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          spacing: 6,
                          children: [
                            Material(
                              color: palette.subtle,
                              borderRadius: BorderRadius.circular(12),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: onRejectFriend,
                                child: SizedBox(
                                  height: 30,
                                  child: Padding(
                                    padding: PaddingH12,
                                    child: Center(
                                      child: ScalableText(
                                        '忽略',
                                        style: TextStyle(
                                          fontSize: AppFontSize.s13,
                                          color: palette.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            Material(
                              color: palette.accent,
                              borderRadius: BorderRadius.circular(12),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: onAcceptFriend,
                                child: SizedBox(
                                  height: 30,
                                  child: Padding(
                                    padding: PaddingH12,
                                    child: Center(
                                      child: ScalableText(
                                        '同意',
                                        style: TextStyle(
                                          fontSize: AppFontSize.s13,
                                          color: palette.onAccent,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),

              if (isNavigable)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: palette.textTertiary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
