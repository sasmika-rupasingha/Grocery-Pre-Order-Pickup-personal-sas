import '../core/formatters.dart';
import 'firestore_dates.dart';

/// The stages an order moves through. [value] is what is saved in Firestore,
/// so the customer app must use the same words.
enum OrderStatus {
  newOrder('new', 'New'),
  preparing('preparing', 'Preparing'),
  ready('ready', 'Ready'),
  completed('completed', 'Completed'),
  cancelled('cancelled', 'Cancelled');

  const OrderStatus(this.value, this.label);

  final String value;
  final String label;

  static OrderStatus fromValue(String? value) {
    return OrderStatus.values.firstWhere(
      (status) => status.value == value,
      orElse: () => OrderStatus.newOrder,
    );
  }
}

class OrderItem {
  const OrderItem({
    required this.name,
    required this.quantity,
    required this.unitPrice,
    this.productId = '',
    this.unit = '',
  });

  final String productId;
  final String name;
  final num quantity;
  final String unit;
  final double unitPrice;

  double get lineTotal => unitPrice * quantity;

  /// "2 kg", or "x 2" when there is no unit.
  String get quantityLabel {
    final amount = formatQuantity(quantity);
    return unit.isEmpty ? 'x $amount' : '$amount $unit';
  }

  factory OrderItem.fromMap(Map<String, dynamic> map) {
    return OrderItem(
      productId: map['productId'] as String? ?? '',
      name: map['name'] as String? ?? 'Item',
      quantity: map['quantity'] as num? ?? 1,
      unit: map['unit'] as String? ?? '',
      unitPrice: (map['unitPrice'] as num?)?.toDouble() ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'productId': productId,
      'name': name,
      'quantity': quantity,
      'unit': unit,
      'unitPrice': unitPrice,
    };
  }
}

class ShopOrder {
  const ShopOrder({
    required this.id,
    required this.orderNumber,
    required this.shopId,
    required this.customerId,
    required this.customerName,
    required this.customerPhone,
    required this.items,
    required this.total,
    required this.status,
    required this.pickupTime,
    required this.createdAt,
    this.paymentMethod = 'Pay on Counter Pickup',
    this.packedIndexes = const <int>[],
    this.cancelReason,
    this.completedAt,
    this.shopName = '',
    this.acceptedAt,
    this.readyAt,
  });

  /// Firestore document id.
  final String id;

  /// Short number shown to people, for example "LM1024".
  final String orderNumber;
  final String shopId;
  final String customerId;
  final String customerName;
  final String customerPhone;
  final List<OrderItem> items;
  final double total;
  final OrderStatus status;
  final DateTime pickupTime;
  final DateTime createdAt;
  final String paymentMethod;

  /// Positions in [items] that are already ticked on the packing checklist.
  final List<int> packedIndexes;

  /// Why the shop rejected the order. Only set for cancelled orders.
  final String? cancelReason;

  /// When the customer collected the order.
  final DateTime? completedAt;

  /// Name of the shop, copied onto the order so the customer's order list
  /// can show it even if the shop is renamed later.
  final String shopName;

  /// When the shop accepted the order and started preparing it.
  final DateTime? acceptedAt;

  /// When the shop marked the order ready for pickup.
  final DateTime? readyAt;

  /// New, Preparing and Ready orders are still on their way to the customer.
  bool get isActive =>
      status == OrderStatus.newOrder ||
      status == OrderStatus.preparing ||
      status == OrderStatus.ready;

  /// A customer can cancel only before the shop accepts the order.
  bool get canCustomerCancel => status == OrderStatus.newOrder;

  /// How many units were ordered in total, for "5 items" style labels.
  num get unitCount =>
      items.fold<num>(0, (total, item) => total + item.quantity);

  int get itemCount => items.length;

  String get itemCountLabel => itemCount == 1 ? '1 item' : '$itemCount items';

  /// New and Preparing orders are the ones the shop still has to work on.
  bool get needsAction =>
      status == OrderStatus.newOrder || status == OrderStatus.preparing;

  /// How many checklist items are ticked.
  int get packedCount =>
      packedIndexes.where((index) => index >= 0 && index < itemCount).length;

  /// The day a completed order counts towards in the sales summary.
  DateTime get saleDate => completedAt ?? pickupTime;

  ShopOrder copyWith({
    OrderStatus? status,
    List<int>? packedIndexes,
    String? cancelReason,
    DateTime? completedAt,
    DateTime? acceptedAt,
    DateTime? readyAt,
  }) {
    return ShopOrder(
      id: id,
      orderNumber: orderNumber,
      shopId: shopId,
      customerId: customerId,
      customerName: customerName,
      customerPhone: customerPhone,
      items: items,
      total: total,
      status: status ?? this.status,
      pickupTime: pickupTime,
      createdAt: createdAt,
      paymentMethod: paymentMethod,
      packedIndexes: packedIndexes ?? this.packedIndexes,
      cancelReason: cancelReason ?? this.cancelReason,
      completedAt: completedAt ?? this.completedAt,
      shopName: shopName,
      acceptedAt: acceptedAt ?? this.acceptedAt,
      readyAt: readyAt ?? this.readyAt,
    );
  }

  factory ShopOrder.fromMap(String id, Map<String, dynamic> map) {
    final now = DateTime.now();
    final rawItems = map['items'] as List<dynamic>? ?? const <dynamic>[];
    final rawPacked =
        map['packedIndexes'] as List<dynamic>? ?? const <dynamic>[];

    return ShopOrder(
      id: id,
      orderNumber: map['orderNumber'] as String? ?? id,
      shopId: map['shopId'] as String? ?? '',
      customerId: map['customerId'] as String? ?? '',
      customerName: map['customerName'] as String? ?? 'Customer',
      customerPhone: map['customerPhone'] as String? ?? '',
      items: rawItems
          .whereType<Map<dynamic, dynamic>>()
          .map((item) => OrderItem.fromMap(Map<String, dynamic>.from(item)))
          .toList(),
      total: (map['total'] as num?)?.toDouble() ?? 0,
      status: OrderStatus.fromValue(map['status'] as String?),
      pickupTime: readDate(map['pickupTime']) ?? now,
      createdAt: readDate(map['createdAt']) ?? now,
      paymentMethod:
          map['paymentMethod'] as String? ?? 'Pay on Counter Pickup',
      packedIndexes:
          rawPacked.whereType<num>().map((n) => n.toInt()).toList(),
      cancelReason: map['cancelReason'] as String?,
      completedAt: readDate(map['completedAt']),
      shopName: map['shopName'] as String? ?? '',
      acceptedAt: readDate(map['acceptedAt']),
      readyAt: readDate(map['readyAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'orderNumber': orderNumber,
      'shopId': shopId,
      'customerId': customerId,
      'customerName': customerName,
      'customerPhone': customerPhone,
      'items': items.map((item) => item.toMap()).toList(),
      'itemCount': itemCount,
      'total': total,
      'status': status.value,
      'pickupTime': writeDate(pickupTime),
      'createdAt': writeDate(createdAt),
      'paymentMethod': paymentMethod,
      'packedIndexes': packedIndexes,
      'cancelReason': cancelReason,
      'completedAt': writeDate(completedAt),
      'shopName': shopName,
      'acceptedAt': writeDate(acceptedAt),
      'readyAt': writeDate(readyAt),
    };
  }
}
