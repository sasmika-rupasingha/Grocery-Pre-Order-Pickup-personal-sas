import 'firestore_dates.dart';

/// A message for a customer about one of their orders, saved in
/// `notifications/{id}`. The shop side writes these when it accepts,
/// finishes, hands over or rejects an order (FR-07).
class AppNotification {
  const AppNotification({
    required this.id,
    required this.userId,
    required this.type,
    required this.title,
    required this.body,
    this.shopId = '',
    this.orderId = '',
    this.isRead = false,
    this.createdAt,
  });

  static const String orderAccepted = 'order_accepted';
  static const String orderReady = 'order_ready';
  static const String orderCompleted = 'order_completed';
  static const String orderCancelled = 'order_cancelled';

  final String id;

  /// The customer this message is for.
  final String userId;
  final String shopId;
  final String orderId;

  /// One of the `order_...` values above.
  final String type;
  final String title;
  final String body;
  final bool isRead;
  final DateTime? createdAt;

  AppNotification copyWith({bool? isRead}) {
    return AppNotification(
      id: id,
      userId: userId,
      shopId: shopId,
      orderId: orderId,
      type: type,
      title: title,
      body: body,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }

  factory AppNotification.fromMap(String id, Map<String, dynamic> map) {
    return AppNotification(
      id: id,
      userId: map['userId'] as String? ?? '',
      shopId: map['shopId'] as String? ?? '',
      orderId: map['orderId'] as String? ?? '',
      type: map['type'] as String? ?? '',
      title: map['title'] as String? ?? 'Order update',
      body: map['body'] as String? ?? '',
      isRead: map['isRead'] as bool? ?? false,
      createdAt: readDate(map['createdAt']),
    );
  }
}

/// The wording of the message a customer gets when their order changes.
/// Kept in one place so Firestore and the demo data say the same thing.
class OrderMessage {
  const OrderMessage(this.type, this.title, this.body);

  final String type;
  final String title;
  final String body;

  /// Null for a status that sends no message.
  static OrderMessage? forStatus(
    String statusValue, {
    required String orderNumber,
    required String shopName,
    String? cancelReason,
    bool cancelledByCustomer = false,
  }) {
    final shop = shopName.isEmpty ? 'The shop' : shopName;
    switch (statusValue) {
      case 'preparing':
        return OrderMessage(
          AppNotification.orderAccepted,
          'Order #$orderNumber accepted',
          '$shop accepted your order and is preparing it now.',
        );
      case 'ready':
        return OrderMessage(
          AppNotification.orderReady,
          'Order #$orderNumber is ready',
          'Your order is packed and ready for pickup at $shop.',
        );
      case 'completed':
        return OrderMessage(
          AppNotification.orderCompleted,
          'Order #$orderNumber collected',
          'Thank you for shopping with $shop. Tap to rate your experience.',
        );
      case 'cancelled':
        if (cancelledByCustomer) return null;
        final reason = cancelReason ?? '';
        return OrderMessage(
          AppNotification.orderCancelled,
          'Order #$orderNumber was cancelled',
          reason.isEmpty
              ? '$shop could not accept your order.'
              : '$shop could not accept your order: $reason',
        );
    }
    return null;
  }
}
