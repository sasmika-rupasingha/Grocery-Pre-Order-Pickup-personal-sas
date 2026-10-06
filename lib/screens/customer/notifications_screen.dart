import 'package:flutter/material.dart';

import '../../core/customer_theme.dart';
import '../../core/formatters.dart';
import '../../models/app_notification.dart';
import '../../services/customer_store.dart';
import 'customer_nav.dart';
import 'widgets/common.dart';

/// Notifications (FR-07): the messages a shop sends when it accepts an
/// order, when the order is ready, when it is collected, or when the shop
/// cannot accept it.
///
/// Tapping a message marks it read and opens the order. Swiping a message
/// left deletes it.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.nav});

  final CustomerNav nav;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  /// Messages swiped away. They leave the list at once, without waiting
  /// for the delete to reach the server.
  final Set<String> _swiped = <String>{};

  CustomerNav get nav => widget.nav;

  @override
  Widget build(BuildContext context) {
    final CustomerStore store = nav.store;

    return ListenableBuilder(
      listenable: store,
      builder: (context, child) {
        final notes = store.notifications
            ?.where((note) => !_swiped.contains(note.id))
            .toList();
        final unread = store.unreadNotificationCount;

        return Scaffold(
          backgroundColor: CColors.background,
          appBar: CAppBar(
            title: 'Notifications',
            actions: [
              if (unread > 0)
                TextButton(
                  onPressed: store.isBusy('notifications')
                      ? null
                      : () => nav.actions.markAllRead(context),
                  child: Text(
                    'Mark all read',
                    style: CText.poppins(
                      12,
                      FontWeight.w600,
                      color: CColors.primaryDark,
                    ),
                  ),
                ),
            ],
          ),
          body: notes == null
              ? const LoadingView()
              : notes.isEmpty
                  ? const EmptyState(
                      icon: Icons.notifications_none,
                      title: 'No notifications yet',
                      message: 'You will be told here when a shop accepts '
                          'your order and when it is ready to collect.',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: notes.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final note = notes[index];
                        return _NotificationTile(
                          key: ValueKey(note.id),
                          nav: nav,
                          note: note,
                          onSwiped: () {
                            setState(() => _swiped.add(note.id));
                            nav.actions.deleteNotification(context, note);
                          },
                        );
                      },
                    ),
        );
      },
    );
  }
}

class _Look {
  const _Look(this.icon, this.background, this.foreground);

  final IconData icon;
  final Color background;
  final Color foreground;

  static _Look of(String type) {
    switch (type) {
      case AppNotification.orderAccepted:
        return const _Look(
          Icons.inventory_2_outlined,
          CColors.infoTint,
          CColors.infoText,
        );
      case AppNotification.orderReady:
        return const _Look(
          Icons.shopping_bag_outlined,
          CColors.tint,
          CColors.deepGreen,
        );
      case AppNotification.orderCompleted:
        return const _Look(
          Icons.check_circle_outline,
          CColors.neutral,
          CColors.textSoft,
        );
      case AppNotification.orderCancelled:
        return const _Look(
          Icons.cancel_outlined,
          CColors.dangerTint,
          CColors.dangerDark,
        );
    }
    return const _Look(
      Icons.notifications_none,
      CColors.background,
      CColors.textSoft,
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    super.key,
    required this.nav,
    required this.note,
    required this.onSwiped,
  });

  final CustomerNav nav;
  final AppNotification note;

  /// Called when the message is swiped away.
  final VoidCallback onSwiped;

  void _open(BuildContext context) {
    nav.actions.markRead(note);
    if (note.orderId.isEmpty) return;
    if (nav.store.orderById(note.orderId) == null) return;
    nav.openOrder(context, note.orderId);
  }

  @override
  Widget build(BuildContext context) {
    final look = _Look.of(note.type);
    final created = note.createdAt;
    final shop = note.shopId.isEmpty ? '' : nav.store.shopName(note.shopId);

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Dismissible(
        key: ValueKey('note_${note.id}'),
        direction: DismissDirection.endToStart,
        background: Container(
          color: CColors.danger,
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: const Icon(Icons.delete_outline, color: Colors.white),
        ),
        onDismissed: (_) => onSwiped(),
        child: Material(
          color: note.isRead ? CColors.surface : CColors.tintSoft,
          child: InkWell(
            onTap: () => _open(context),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: look.background,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(look.icon, size: 20, color: look.foreground),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          note.title,
                          style: CText.poppins(
                            14,
                            note.isRead ? FontWeight.w500 : FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(note.body, style: CText.bodyGrey),
                        const SizedBox(height: 4),
                        Text(
                          '${created == null ? 'Just now' : timeAgo(created)}'
                          '${shop.isEmpty ? '' : ' · $shop'}',
                          style: CText.tiny.copyWith(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  if (!note.isRead)
                    Padding(
                      padding: const EdgeInsets.only(left: 8, top: 4),
                      child: Semantics(
                        label: 'Unread',
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(
                            color: CColors.primaryDark,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
