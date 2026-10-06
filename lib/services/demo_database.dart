import 'dart:async';

import '../models/app_notification.dart';
import '../models/app_user.dart';
import '../models/cart_line.dart';
import '../models/product.dart';
import '../models/review.dart';
import '../models/shop_order.dart';
import '../models/shop_profile.dart';
import 'demo_data.dart';

/// Thrown when an order cannot be placed or changed, with a message that is
/// safe to show to the person using the app.
class OrderFailure implements Exception {
  const OrderFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// In-memory stand-in for the whole Firestore database.
///
/// The demo versions of the login, customer and shop owner services all
/// share one of these, so an order placed as a customer shows up in the shop
/// owner's queue, and the status the owner sets shows up for the customer.
/// Everything is lost when the app restarts.
class DemoDatabase {
  DemoDatabase() {
    for (final account in demoAccounts()) {
      users[account.user.id] = account.user;
      passwords[account.user.id] = kDemoPassword;
      final shop = account.shop;
      if (shop != null) shops.add(shop);
    }
    products = demoMarketProducts();
    reviews = demoReviews();
    orders = [...demoOrders(kDemoShopId), ..._customerHistory()];
    notifications = [
      AppNotification(
        id: 'demo_note_1',
        userId: kDemoCustomerId,
        shopId: kDemoShopId,
        orderId: 'demo_LM1019',
        type: AppNotification.orderReady,
        title: 'Order #LM1019 is ready',
        body: 'Your order is packed and ready for pickup at Green Mart.',
        createdAt: DateTime.now().subtract(const Duration(minutes: 12)),
      ),
    ];
  }

  /// Small delay so loading spinners can be seen, like a real network call.
  static const Duration latency = Duration(milliseconds: 300);

  final Map<String, AppUser> users = <String, AppUser>{};
  final Map<String, String> passwords = <String, String>{};

  /// Who is logged in on this phone. Null when nobody is.
  String? signedInUserId;

  final List<ShopProfile> shops = <ShopProfile>[];
  List<Product> products = <Product>[];
  List<ShopOrder> orders = <ShopOrder>[];
  List<AppNotification> notifications = <AppNotification>[];
  List<Review> reviews = <Review>[];

  /// Cart of each customer: product id -> quantity.
  final Map<String, Map<String, int>> carts = <String, Map<String, int>>{};

  /// How many orders are booked for each pickup slot (see [pickupSlotId]).
  final Map<String, int> slotCounts = <String, int>{};

  final StreamController<void> _changes = StreamController<void>.broadcast();
  int _idCounter = 0;

  /// Call after changing any data so every screen that is watching reloads.
  void changed() => _changes.add(null);

  /// A live view of some data: sends the current value at once, and again
  /// after every change.
  Stream<T> watch<T>(T Function() read) {
    late final StreamController<T> controller;
    StreamSubscription<void>? subscription;
    controller = StreamController<T>(
      onListen: () {
        controller.add(read());
        subscription = _changes.stream.listen((_) => controller.add(read()));
      },
      onCancel: () => subscription?.cancel(),
    );
    return controller.stream;
  }

  String newId(String prefix) {
    _idCounter++;
    return '${prefix}_${DateTime.now().microsecondsSinceEpoch}_$_idCounter';
  }

  ShopProfile? shopById(String id) {
    for (final shop in shops) {
      if (shop.id == id) return shop;
    }
    return null;
  }

  Product? productById(String id) {
    for (final product in products) {
      if (product.id == id) return product;
    }
    return null;
  }

  void saveShop(ShopProfile shop) {
    final index = shops.indexWhere((existing) => existing.id == shop.id);
    if (index < 0) {
      shops.add(shop);
    } else {
      shops[index] = shop;
    }
    changed();
  }

  // ----------------------------------------------------------------- orders

  /// Places an order: checks the stock and the pickup slot, takes the items
  /// off the shelf and adds the order to the shop's queue.
  ShopOrder placeOrder({
    required AppUser customer,
    required ShopProfile shop,
    required Map<String, int> quantities,
    required DateTime pickupTime,
    required String paymentMethod,
  }) {
    final slotId = pickupSlotId(shop.id, pickupTime);
    final booked = slotCounts[slotId] ?? 0;
    if (booked >= shop.maxOrdersPerSlot) {
      throw const OrderFailure(
        'That pickup time has just filled up. Please choose another time.',
      );
    }

    final items = <OrderItem>[];
    final fresh = <Product>[];
    for (final entry in quantities.entries) {
      final product = productById(entry.key);
      if (product == null || !product.isAvailable) {
        throw const OrderFailure(
          'An item in your cart is no longer sold by this shop.',
        );
      }
      if (product.stock < entry.value) {
        throw OrderFailure(
          product.stock <= 0
              ? '${product.name} has just sold out.'
              : 'Only ${product.stock} of ${product.name} left in stock.',
        );
      }
      fresh.add(product);
      items.add(
        OrderItem(
          productId: product.id,
          name: product.name,
          quantity: entry.value,
          unit: product.unit,
          unitPrice: product.price,
        ),
      );
    }

    final now = DateTime.now();
    products = [
      for (final product in products)
        quantities.containsKey(product.id)
            ? product.copyWith(
                stock: product.stock - quantities[product.id]!,
                updatedAt: now,
              )
            : product,
    ];
    slotCounts[slotId] = booked + 1;

    final order = ShopOrder(
      id: newId('order'),
      orderNumber: newOrderNumber(now),
      shopId: shop.id,
      shopName: shop.name,
      customerId: customer.id,
      customerName: customer.fullName.isEmpty ? 'Customer' : customer.fullName,
      customerPhone: customer.phoneNumber,
      items: items,
      total: items.fold<double>(0, (sum, item) => sum + item.lineTotal),
      status: OrderStatus.newOrder,
      pickupTime: pickupTime,
      createdAt: now,
      paymentMethod: paymentMethod,
    );
    orders = [...orders, order];
    changed();
    return order;
  }

  /// Moves an order to another status, tells the customer, and puts the
  /// items back on the shelf when the order is cancelled.
  void setOrderStatus(
    String orderId,
    OrderStatus status, {
    String? cancelReason,
    bool byCustomer = false,
  }) {
    final index = orders.indexWhere((order) => order.id == orderId);
    if (index < 0) throw const OrderFailure('This order no longer exists.');
    final order = orders[index];

    if (order.status == OrderStatus.cancelled ||
        order.status == OrderStatus.completed) {
      throw OrderFailure(
        'Order #${order.orderNumber} is already ${order.status.label}.',
      );
    }
    if (byCustomer && order.status != OrderStatus.newOrder) {
      throw const OrderFailure(
        'The shop has already accepted this order, so it can no longer be '
        'cancelled here. Please call the shop.',
      );
    }

    final now = DateTime.now();
    final updated = [...orders];
    updated[index] = order.copyWith(
      status: status,
      cancelReason: status == OrderStatus.cancelled ? cancelReason : null,
      acceptedAt: status == OrderStatus.preparing ? now : null,
      readyAt: status == OrderStatus.ready ? now : null,
      completedAt: status == OrderStatus.completed ? now : null,
    );
    orders = updated;

    if (status == OrderStatus.cancelled) {
      final back = <String, num>{
        for (final item in order.items)
          if (item.productId.isNotEmpty) item.productId: item.quantity,
      };
      products = [
        for (final product in products)
          back.containsKey(product.id)
              ? product.copyWith(
                  stock: product.stock + back[product.id]!.toInt(),
                  updatedAt: now,
                )
              : product,
      ];
      final slotId = pickupSlotId(order.shopId, order.pickupTime);
      final booked = slotCounts[slotId] ?? 0;
      if (booked > 0) slotCounts[slotId] = booked - 1;
    }

    final shopName = shopById(order.shopId)?.name ?? order.shopName;
    final message = OrderMessage.forStatus(
      status.value,
      orderNumber: order.orderNumber,
      shopName: shopName,
      cancelReason: cancelReason,
      cancelledByCustomer: byCustomer,
    );
    if (message != null && order.customerId.isNotEmpty) {
      notifications = [
        ...notifications,
        AppNotification(
          id: newId('note'),
          userId: order.customerId,
          shopId: order.shopId,
          orderId: order.id,
          type: message.type,
          title: message.title,
          body: message.body,
          createdAt: now,
        ),
      ];
    }
    changed();
  }

  /// Two finished orders for the demo customer, so Order History and
  /// "Write a review" have something to show.
  List<ShopOrder> _customerHistory() {
    final now = DateTime.now();
    final customer = users[kDemoCustomerId];

    ShopOrder done(
      String number,
      String shopId,
      int daysAgo,
      List<OrderItem> items,
      String payment,
    ) {
      final collected = now.subtract(Duration(days: daysAgo, hours: 3));
      return ShopOrder(
        id: 'demo_$number',
        orderNumber: number,
        shopId: shopId,
        shopName: shopById(shopId)?.name ?? '',
        customerId: kDemoCustomerId,
        customerName: customer?.fullName ?? 'Nimasha Perera',
        customerPhone: customer?.phoneNumber ?? '',
        items: items,
        total: items.fold<double>(0, (sum, item) => sum + item.lineTotal),
        status: OrderStatus.completed,
        pickupTime: collected,
        createdAt: collected.subtract(const Duration(hours: 2)),
        acceptedAt: collected.subtract(const Duration(minutes: 100)),
        readyAt: collected.subtract(const Duration(minutes: 40)),
        completedAt: collected,
        paymentMethod: payment,
        packedIndexes: [for (var i = 0; i < items.length; i++) i],
      );
    }

    return [
      done(
        'LM0984',
        'demo_shop_3',
        2,
        const [
          OrderItem(
            productId: 'demo_shop_3_pineapple',
            name: 'Pineapple',
            quantity: 1,
            unit: 'Pcs',
            unitPrice: 350,
          ),
          OrderItem(
            productId: 'demo_shop_3_orange_juice',
            name: 'Orange Juice 1L',
            quantity: 2,
            unit: 'Bottle',
            unitPrice: 890,
          ),
        ],
        'Cash on Pickup',
      ),
      done(
        'LM0979',
        kDemoShopId,
        5,
        const [
          OrderItem(
            productId: 'demo_shop_samba_rice',
            name: 'Samba Rice',
            quantity: 2,
            unit: 'kg',
            unitPrice: 245,
          ),
          OrderItem(
            productId: 'demo_shop_brown_eggs',
            name: 'Brown Eggs (10 pk)',
            quantity: 1,
            unit: 'Pack',
            unitPrice: 355,
          ),
        ],
        'Card on Pickup',
      ),
    ];
  }
}

/// Short order number shown to people, for example "LM48213".
String newOrderNumber(DateTime now) {
  final digits = (now.millisecondsSinceEpoch ~/ 100) % 100000;
  return 'LM${digits.toString().padLeft(5, '0')}';
}
