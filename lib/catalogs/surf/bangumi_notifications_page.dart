import 'package:bangu_lite/internal/bangumi_define/bangumi_social_hub.dart';
import 'package:bangu_lite/internal/bangumi_define/content_status_const.dart';
import 'package:bangu_lite/internal/custom_bbcode_tag.dart';
import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/event_bus.dart';
import 'package:bangu_lite/internal/request_client.dart';
import 'package:bangu_lite/internal/utils/convert.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/informations/surf/user_notification_details.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/widgets/components/custom_bbcode_text.dart';
import 'package:bangu_lite/widgets/dialogs/general_transition_dialog.dart';
import 'package:bangu_lite/widgets/fragments/bangumi_user_avatar.dart';
import 'package:bangu_lite/widgets/fragments/refresh_indicator.dart';
import 'package:bangu_lite/widgets/fragments/scalable_text.dart';
import 'package:easy_refresh/easy_refresh.dart';
import 'package:ff_annotation_route_library/ff_annotation_route_library.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

({String link, String content}) resolveNotificationTarget(UserNotification notification) {
  final int sourceID = notification.sourceID ?? 0;
  final String title = notification.contentTitle ?? '';
  String referenceLink = "";
  String referenceContent = "";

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
      if (title == "吐槽") {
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
      referenceLink += "${separator}sourceTitle=${BangumiPrivateHubType.email.typeName}";
      referenceLink += '#post_${notification.relatedID}';
    }

    referenceContent = '[url=$referenceLink]$title[/url]';
  }

  return (link: referenceLink, content: referenceContent);
}

String buildNotificationMessageBBCode(
  UserNotification notification,
  String referenceContent,
) {
  final bool isFriendNotice =
    notification.notificationType == NotificationType.requestFriend ||
    notification.notificationType == NotificationType.acceptFriend;
  final String suffix =
    isFriendNotice ?
    '' :
    (notification.notificationType?.isCall == true ? '中提及了你' : '中回复了你');

  return '[url=${BangumiWebUrls.user('${notification.userInformation?.userName}')}]${notification.userInformation?.getName()}[/url] '
      '${notification.notificationType?.notificationTypeName ?? ''} '
      '$referenceContent '
      '$suffix';
}

@FFRoute(name: '/notificationsPage')
class const BangumiNotificationsPage({super.key}) extends StatefulWidget {
  @override
  State<BangumiNotificationsPage> createState() => _BangumiNotificationsPageState();
}

class _BangumiNotificationsPageState extends State<BangumiNotificationsPage> {
  final ValueNotifier<int> updateNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> clearNotifier = ValueNotifier<int>(0);

  Future<bool>? notificationFuture;

  @override
  void dispose() {
    updateNotifier.dispose();
    clearNotifier.dispose();
    super.dispose();
  }

  void showSafeErrorToaster(String message) {
    if (!mounted) return;
    fadeToaster(
      color: getCurrentThemeColor(context),
      context: context,
      message: message,
    );
  }

  Future<void> clearAllNotifications(AccountModel accountModel) async {
    final bool cleared = await accountModel.clearNotifications(
      fallbackAction: showSafeErrorToaster,
    );
    if (mounted && cleared) {
      updateNotifier.value += 1;
    }
  }

  Future<void> clearSingleNotification(
    AccountModel accountModel,
    UserNotification notification,
  ) async {
    final bool cleared = await accountModel.clearNotifications(
      notificationIDList: [notification.notificationID ?? 0],
      fallbackAction: showSafeErrorToaster,
    );
    if (mounted && cleared) {
      clearNotifier.value += 1;
    }
  }

  Future<void> acceptFriendNotification(
    AccountModel accountModel,
    UserNotification notification,
  ) async {
    final bool accepted = await accountModel.userRelationAction(
      notification.userInformation?.userName,
      fallbackAction: showSafeErrorToaster,
    );
    if (!mounted || !accepted) return;

    await clearSingleNotification(accountModel, notification);
  }

  Future<void> handleRefresh(AccountModel accountModel) async {
    final Future<bool> future = accountModel.getNotifications(
      limit: 40,
      unread: accountModel.currentUserNotifications.isNotEmpty,
      fallbackAction: showSafeErrorToaster,
    );
    notificationFuture = future;
    updateNotifier.value += 1;
    await future;
  }

  @override
  Widget build(BuildContext context) {
    final accountModel = context.read<AccountModel>();

    return Scaffold(
      appBar: AppBar(
        title: const ScalableText('信息通知'),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_off),
            onPressed: () {
              showTransitionAlertDialog(
                context,
                title: "一键已读",
                content: "即将把所有通知标为已阅",
                confirmAction: () => clearAllNotifications(accountModel),
              );
            },
          ),
        ],
      ),
      body: EasyRefresh(
        header: const TextHeader(),
        refreshOnStart: accountModel.currentUserNotifications.isEmpty,
        onRefresh: () => handleRefresh(accountModel),
        child: ValueListenableBuilder<int>(
          valueListenable: updateNotifier,
          builder: (_, _, _) {
            return FutureBuilder<bool>(
              future: notificationFuture,
              builder: (_, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final List<UserNotification> notificationList =
                  accountModel.currentUserNotifications.toList()
                    ..sort(
                      (prev, next) =>
                        (next.createdTime ?? 0).compareTo(prev.createdTime ?? 0),
                    );

                return ListView.separated(
                  itemCount: notificationList.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (_, index) {
                    final UserNotification notification = notificationList[index];

                    return ValueListenableBuilder<int>(
                      valueListenable: clearNotifier,
                      builder: (_, _, _) {
                        return NotificationListTile(
                          notification: notification,
                          onOpenTarget: (targetLink) {
                            bus.emitAppRoute(targetLink);
                            if (notification.isUnRead == true) {
                              clearSingleNotification(accountModel, notification);
                            }
                          },
                          onAcceptFriend: () =>
                            acceptFriendNotification(accountModel, notification),
                          onRejectFriend: () =>
                            clearSingleNotification(accountModel, notification),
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
    );
  }
}

class const NotificationListTile({
  super.key,
  required final UserNotification notification,
  required final ValueChanged<String> onOpenTarget,
  required final VoidCallback onAcceptFriend,
  required final VoidCallback onRejectFriend,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final target = resolveNotificationTarget(notification);
    final bool isUnread = notification.isUnRead == true;
    final bool isNavigable =
      notification.notificationType != NotificationType.acceptFriend &&
      notification.notificationType != NotificationType.requestFriend &&
      notification.notificationType != NotificationType.unknown;

    return Opacity(
      opacity: isUnread ? 1.0 : 0.65,
      child: ListTile(
        onTap: () {
          if (isNavigable && target.link.isNotEmpty) {
            onOpenTarget(target.link);
          }
        },
        title: Row(
          spacing: 12,
          children: [
            BangumiUserAvatar(
              size: 50,
              userInformation: notification.userInformation,
            ),

            Expanded(
              child: AdapterBBCodeText(
                data: buildNotificationMessageBBCode(notification, target.content),
                stylesheet: appDefaultBBStyleSheet(context, fontSize: 16),
              ),
            ),

            if (
              notification.notificationType == NotificationType.requestFriend &&
              isUnread
            )
              Row(
                children: [
                  IconButton(
                    onPressed: onAcceptFriend,
                    icon: const Icon(Icons.done),
                  ),
                  IconButton(
                    onPressed: onRejectFriend,
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),

            ScalableText(covertDisplayRecordTime(notification.createdTime)),
          ],
        ),
      ),
    );
  }
}
