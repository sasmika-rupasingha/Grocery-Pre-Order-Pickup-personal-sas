import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_notification.dart';
import '../models/cart_line.dart';
import '../models/owner_profile.dart';
import '../models/product.dart';
import '../models/shop_order.dart';
import '../models/shop_profile.dart';
import 'demo_data.dart';
import 'shop_repository.dart';

/// Real backend. Collections used:
///
///   users/{userId}           see OwnerProfile.toMap
///   shops/{shopId}           see ShopProfile.toMap
///   orders/{orderId}         see ShopOrder.toMap
///   products/{productId}     see Product.toMap
///   notifications/{id}       messages for customers (FR-07)
///   pickupSlots/{slotId}     orders booked per pickup slot
///
/// The order and product queries filter on `shopId` only and the screens sort
/// on the phone, so no composite Firestore index is needed.
class FirestoreShopRepository implements ShopRepository {
  FirestoreShopRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  CollectionReference<Map<String, dynamic>> get _shops =>
      _db.collection('shops');

  CollectionReference<Map<String, dynamic>> get _orders =>
      _db.collection('orders');

  CollectionReference<Map<String, dynamic>> get _products =>
      _db.collection('products');

  CollectionReference<Map<String, dynamic>> get _notifications =>
      _db.collection('notifications');

  CollectionReference<Map<String, dynamic>> get _slots =>
      _db.collection('pickupSlots');

  @override
  bool get isDemo => false;

  @override
  Stream<List<ShopOrder>> watchOrders(String shopId) {
    return _orders.where('shopId', isEqualTo: shopId).snapshots().map(
          (snapshot) => snapshot.docs
              .map((doc) => ShopOrder.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  @override
  Stream<List<Product>> watchProducts(String shopId) {
    return _products.where('shopId', isEqualTo: shopId).snapshots().map(
          (snapshot) => snapshot.docs
              .map((doc) => Product.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  @override
  Stream<ShopProfile> watchShop(String shopId) {
    // A shop with no document yet simply shows the default settings.
    return _shops.doc(shopId).snapshots().map(
          (doc) => ShopProfile.fromMap(
            doc.id,
            doc.data() ?? const <String, dynamic>{},
          ),
        );
  }

  @override
  Future<void> updateOrderStatus(
    ShopOrder order,
    OrderStatus status, {
    String? cancelReason,
  }) {
    final orderRef = _orders.doc(order.id);
    final slotRef = _slots.doc(pickupSlotId(order.shopId, order.pickupTime));
    final cancelling = status == OrderStatus.cancelled;

    // Items to put back on the shelf when the shop rejects the order.
    final back = <String, num>{
      if (cancelling)
        for (final item in order.items)
          if (item.productId.isNotEmpty) item.productId: item.quantity,
    };

    // A transaction, so the shop and the customer cannot change the same
    // order at the same moment (for example the customer cancelling while
    // the shop accepts).
    return _db.runTransaction<void>((transaction) async {
      // All reads come first: Firestore requires that in a transaction.
      final current = await transaction.get(orderRef);
      final shop = await transaction.get(_shops.doc(order.shopId));
      final slot = cancelling ? await transaction.get(slotRef) : null;
      final products = [
        for (final id in back.keys) await transaction.get(_products.doc(id)),
      ];

      if (!current.exists) {
        throw StateError('Order ${order.orderNumber} no longer exists.');
      }
      final currentStatus = OrderStatus.fromValue(
        current.data()?['status'] as String?,
      );
      if (currentStatus == OrderStatus.cancelled ||
          currentStatus == OrderStatus.completed) {
        throw StateError(
          'Order ${order.orderNumber} is already ${currentStatus.label}.',
        );
      }

      final changes = <String, dynamic>{
        'status': status.value,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      switch (status) {
        case OrderStatus.preparing:
          changes['acceptedAt'] = FieldValue.serverTimestamp();
        case OrderStatus.ready:
          changes['readyAt'] = FieldValue.serverTimestamp();
        case OrderStatus.completed:
          changes['completedAt'] = FieldValue.serverTimestamp();
        case OrderStatus.cancelled:
          changes['cancelReason'] = cancelReason ?? '';
        case OrderStatus.newOrder:
          break;
      }
      transaction.update(orderRef, changes);

      if (cancelling) {
        for (final product in products) {
          // A product deleted since the order was placed is skipped.
          if (!product.exists) continue;
          transaction.update(product.reference, <String, dynamic>{
            'stock': FieldValue.increment(back[product.id] ?? 0),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
        // Free the pickup slot for another customer.
        final booked = (slot?.data()?['count'] as num?)?.toInt() ?? 0;
        if (booked > 0) {
          transaction.update(slotRef, <String, dynamic>{'count': booked - 1});
        }
      }

      // FR-07: tell the customer about every step. The customer app reads
      // this collection filtered by `userId`.
      final shopName = shop.data()?['name'] as String? ?? order.shopName;
      final message = OrderMessage.forStatus(
        status.value,
        orderNumber: order.orderNumber,
        shopName: shopName,
        cancelReason: cancelReason,
      );
      if (message != null && order.customerId.isNotEmpty) {
        transaction.set(_notifications.doc(), <String, dynamic>{
          'userId': order.customerId,
          'shopId': order.shopId,
          'orderId': order.id,
          'type': message.type,
          'title': message.title,
          'body': message.body,
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
    }, timeout: const Duration(seconds: 15));
  }

  @override
  Future<void> setPackedItems(ShopOrder order, List<int> packedIndexes) {
    return _orders.doc(order.id).update(<String, dynamic>{
      'packedIndexes': packedIndexes,
    });
  }

  @override
  Future<void> addStock(Product product, int quantity) {
    return _products.doc(product.id).update(<String, dynamic>{
      'stock': FieldValue.increment(quantity),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> setStock(Product product, int stock) {
    return _products.doc(product.id).update(<String, dynamic>{
      'stock': stock,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> saveProduct(Product product) async {
    final data = product.toMap();
    data['updatedAt'] = FieldValue.serverTimestamp();
    if (product.id.isEmpty) {
      await _products.add(data);
    } else {
      await _products.doc(product.id).set(data, SetOptions(merge: true));
    }
  }

  @override
  Future<void> deleteProduct(Product product) {
    return _products.doc(product.id).delete();
  }

  @override
  Future<void> saveShop(ShopProfile shop) {
    return _shops.doc(shop.id).set(shop.toMap(), SetOptions(merge: true));
  }

  @override
  Stream<OwnerProfile> watchOwner(String userId) {
    // A user with no document yet simply shows an empty profile.
    return _users.doc(userId).snapshots().map(
          (doc) => OwnerProfile.fromMap(
            doc.id,
            doc.data() ?? const <String, dynamic>{},
          ),
        );
  }

  @override
  Future<void> saveOwner(OwnerProfile owner) {
    final data = owner.toMap();
    // One owner has one shop, and the shop uses the owner's id.
    data['role'] = 'shop_owner';
    data['shopId'] = owner.id;
    data['updatedAt'] = FieldValue.serverTimestamp();
    // merge: true keeps any other fields the login part saved on this user.
    return _users.doc(owner.id).set(data, SetOptions(merge: true));
  }

  @override
  Future<void> seedDemoData(String shopId) {
    // Only sample products are added. The shop and its owner were created
    // when the owner registered, and orders come from real customers.
    final batch = _db.batch();
    for (final product in demoProducts(shopId)) {
      final data = product.toMap();
      data['updatedAt'] = FieldValue.serverTimestamp();
      batch.set(_products.doc(product.id), data);
    }
    return batch.commit();
  }
}
