import 'package:bangu_lite/internal/custom_toaster.dart';
import 'package:bangu_lite/internal/event_bus.dart';
import 'package:bangu_lite/internal/utils/get.dart';
import 'package:bangu_lite/models/informations/surf/user_notification_details.dart';
import 'package:bangu_lite/models/providers/account_model.dart';
import 'package:bangu_lite/widgets/components/app_surface_palette.dart';
import 'package:bangu_lite/widgets/components/lite_page_header.dart';
import 'package:bangu_lite/widgets/components/notifications_panels.dart';
import 'package:bangu_lite/widgets/dialogs/general_transition_dialog.dart';
import 'package:ff_annotation_route_library/ff_annotation_route_library.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

export 'package:bangu_lite/widgets/components/notifications_panels.dart';

@FFRoute(name: '/notificationsPage')
class const BangumiNotificationsPage({super.key}) extends StatefulWidget {
  @override
  State<BangumiNotificationsPage> createState() => BangumiNotificationsPageState();
}

class BangumiNotificationsPageState extends State<BangumiNotificationsPage> {
  final ValueNotifier<int> updateNotifier = ValueNotifier<int>(0);
  final ScrollController messageScrollController = ScrollController();
  final ScrollController friendScrollController = ScrollController();

  NotificationFilterTab activeTab = NotificationFilterTab.all;
  Future<bool>? notificationFuture;

  @override
  void dispose() {
    updateNotifier.dispose();
    messageScrollController.dispose();
    friendScrollController.dispose();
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
      updateNotifier.value += 1;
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

  void openMarkAllReadDialog(AccountModel accountModel) {
    showTransitionAlertDialog(
      context,
      title: '一键已读',
      content: '即将把所有通知标为已阅',
      confirmAction: () => clearAllNotifications(accountModel),
    );
  }

  void handleOpenNotificationTarget(
    AccountModel accountModel,
    UserNotification notification,
    String targetLink,
  ) {
    bus.emitAppRoute(targetLink);
    if (notification.isUnRead == true) {
      clearSingleNotification(accountModel, notification);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppSurfacePalette.of(context);
    final accountModel = context.read<AccountModel>();
    final double viewportWidth = MediaQuery.sizeOf(context).width;
    final bool isLandscape = viewportWidth >= kNotificationsLandscapeBreakpoint;

    return Scaffold(
      backgroundColor: palette.canvas,
      body: Column(
        children: [
          LitePageHeaderBar(
            title: '消息通知',
            isLandscape: isLandscape,
          ),

          Expanded(
            child: ValueListenableBuilder<int>(
              valueListenable: updateNotifier,
              builder: (_, _, _) {
                return FutureBuilder<bool>(
                  future: notificationFuture,
                  builder: (_, snapshot) {
                    final bool isLoading =
                      snapshot.connectionState == ConnectionState.waiting;
                    final Set<UserNotification> allNotifications =
                      accountModel.currentUserNotifications;

                    final List<UserNotification> allMessageItems =
                      filterNotificationsByTab(
                        allNotifications,
                        NotificationFilterTab.all,
                      );
                    final List<UserNotification> mentionItems =
                      filterNotificationsByTab(
                        allNotifications,
                        NotificationFilterTab.mention,
                      );
                    final List<UserNotification> friendItems =
                      filterNotificationsByTab(
                        allNotifications,
                        NotificationFilterTab.friend,
                      );

                    final List<UserNotification> activeMessageItems =
                      activeTab == NotificationFilterTab.mention ?
                      mentionItems :
                      allMessageItems;

                    final Map<NotificationFilterTab, int> totalTabCounts = {
                      NotificationFilterTab.all: allMessageItems.length,
                      NotificationFilterTab.mention: mentionItems.length,
                      NotificationFilterTab.friend: friendItems.length,
                    };

                    final Map<NotificationFilterTab, int> unreadTabCounts =
                      countUnreadNotificationsByTab(allNotifications);

                    final bool hasUnreadFriend =
                      hasUnreadFriendNotification(allNotifications);
                    final bool hasAnyUnread =
                      hasAnyUnreadNotification(allNotifications);

                    final Widget feedStack = IndexedStack(
                      index: activeTab == NotificationFilterTab.friend ? 1 : 0,
                      children: [
                        NotificationsFeedList(
                          key: const ValueKey('notifications_messages_feed'),
                          scrollController: messageScrollController,
                          items: activeMessageItems,
                          isLoading: isLoading,
                          refreshOnStart: allNotifications.isEmpty,
                          emptyLabel:
                            activeTab == NotificationFilterTab.mention ?
                            NotificationFilterTab.mention.emptyLabel :
                            NotificationFilterTab.all.emptyLabel,
                          onRefresh: () => handleRefresh(accountModel),
                          onOpenTarget: (item, link) =>
                            handleOpenNotificationTarget(accountModel, item, link),
                          onAcceptFriend: (item) =>
                            acceptFriendNotification(accountModel, item),
                          onRejectFriend: (item) =>
                            clearSingleNotification(accountModel, item),
                        ),

                        NotificationsFeedList(
                          key: const ValueKey('notifications_friends_feed'),
                          scrollController: friendScrollController,
                          items: friendItems,
                          isLoading: isLoading,
                          refreshOnStart: false,
                          emptyLabel: NotificationFilterTab.friend.emptyLabel,
                          onRefresh: () => handleRefresh(accountModel),
                          onOpenTarget: (item, link) =>
                            handleOpenNotificationTarget(accountModel, item, link),
                          onAcceptFriend: (item) =>
                            acceptFriendNotification(accountModel, item),
                          onRejectFriend: (item) =>
                            clearSingleNotification(accountModel, item),
                        ),
                      ],
                    );

                    void handleSelectTab(NotificationFilterTab tab) {
                      if (activeTab == tab) return;
                      setState(() => activeTab = tab);
                    }

                    if (isLandscape) {
                      return NotificationsLandscapeView(
                        viewportWidth: viewportWidth,
                        activeTab: activeTab,
                        activeItemCount: totalTabCounts[activeTab] ?? 0,
                        unreadTabCounts: unreadTabCounts,
                        hasUnreadFriend: hasUnreadFriend,
                        hasAnyUnread: hasAnyUnread,
                        onSelectTab: handleSelectTab,
                        onMarkAllRead: () => openMarkAllReadDialog(accountModel),
                        feedStack: feedStack,
                      );
                    }

                    return NotificationsPortraitView(
                      activeTab: activeTab,
                      hasUnreadFriend: hasUnreadFriend,
                      hasAnyUnread: hasAnyUnread,
                      onSelectTab: handleSelectTab,
                      onMarkAllRead: () => openMarkAllReadDialog(accountModel),
                      feedStack: feedStack,
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
