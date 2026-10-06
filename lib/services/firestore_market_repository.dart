import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/app_notification.dart';
import '../models/app_user.dart';
import '../models/cart_line.dart';
import '../models/product.dart';
import '../models/review.dart';
import '../models/shop_order.dart';
import '../models/shop_profile.dart';
import 'demo_database.dart' show newOrderNumber;
import 'market_repository.dart';

/// The customer side on Firestore. Collections used:
///
///   shops/{shopId}            read: every shop
///   products/{productId}      read: every shop's products; stock is reduced
///                             when an order is placed
///   orders/{orderId}          created here, then updated by the shop
///   pickupSlots/{slotId}      how many orders are booked for a pickup slot
///   notifications/{id}        written by the shop, read and deleted here
///   reviews/{reviewId}        created, edited and deleted here
///   carts/{userId}            the customer's cart
///   users/{userId}            profile, favourites and search history
///
/// The queries filter on one field only and the screens sort on the phone,
/// so no composite Firestore index is needed.
class FirestoreMarketRepository implements MarketRepository {
  FirestoreMarketRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  CollectionReference<Map<String, dynamic>> get _shops =>
      _db.collection('shops');

  CollectionReference<Map<String, dynamic>> get _products =>
      _db.collection('products');

  CollectionReference<Map<String, dynamic>> get _orders =>
      _db.collection('orders');

  CollectionReference<Map<String, dynamic>> get _slots =>
      _db.collection('pickupSlots');

  CollectionReference<Map<String, dynamic>> get _notifications =>
      _db.collection('notifications');

  CollectionReference<Map<String, dynamic>> get _reviews =>
      _db.collection('reviews');

  CollectionReference<Map<String, dynamic>> get _carts =>
      _db.collection('carts');

  /// How long Firestore keeps trying a transaction. Firestore's own timeout
  /// is used (not a timer in the app), so when it reports a failure nothing
  /// was saved and the customer can safely try again.
  static const Duration _transactionTimeout = Duration(seconds: 15);

  @override
  bool get isDemo => false;

  @override
  Stream<List<ShopProfile>> watchShops() {
    return _shops.snapshots().map(
          (snapshot) => snapshot.docs
              .map((doc) => ShopProfile.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  @override
  Stream<List<Product>> watchCatalog() {
    return _products.snapshots().map(
          (snapshot) => snapshot.docs
              .map((doc) => Product.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  @override
  Stream<List<ShopOrder>> watchOrders(String customerId) {
    return _orders.where('customerId', isEqualTo: customerId).snapshots().map(
          (snapshot) => snapshot.docs
              .map((doc) => ShopOrder.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  @override
  Stream<List<AppNotification>> watchNotifications(String userId) {
    return _notifications.where('userId', isEqualTo: userId).snapshots().map(
          (snapshot) => snapshot.docs
              .map((doc) => AppNotification.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  @override
  Stream<List<Review>> watchReviews() {
    return _reviews.snapshots().map(
          (snapshot) => snapshot.docs
              .map((doc) => Review.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  @override
  Stream<AppUser> watchUser(AppUser current) {
    return _users.doc(current.id).snapshots().map((doc) {
      final data = doc.data();
      return data == null ? current : AppUser.fromMap(doc.id, data);
    });
  }

  @override
  Stream<Map<String, int>> watchCart(String userId) {
    return _carts.doc(userId).snapshots().map((doc) {
      final raw = doc.data()?['items'];
      if (raw is! Map) return const <String, int>{};
      return <String, int>{
        for (final entry in raw.entries)
          if (entry.key is String && entry.value is num && entry.value > 0)
            entry.key as String: (entry.value as num).toInt(),
      };
    });
  }

  @override
  Stream<Map<String, int>> watchSlotCounts(String shopId) {
    return _slots.where('shopId', isEqualTo: shopId).snapshots().map(
          (snapshot) => <String, int>{
            for (final doc in snapshot.docs)
              doc.id: (doc.data()['count'] as num?)?.toInt() ?? 0,
          },
        );
  }

  @override
  Future<void> saveCart(String userId, Map<String, int> items) {
    // Not merged: a product removed from the cart must disappear.
    return _carts.doc(userId).set(<String, dynamic>{
      'items': items,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<ShopOrder> placeOrder({
    required AppUser customer,
    required ShopProfile shop,
    required Map<String, int> quantities,
    required DateTime pickupTime,
    required String paymentMethod,
  }) async {
    final orderRef = _orders.doc();
    final slotRef = _slots.doc(pickupSlotId(shop.id, pickupTime));
    final productIds = quantities.keys.toList();

    try {
      // A transaction makes "check the stock, reduce it, create the order"
      // one step. If another customer buys the same item at the same moment
      // Firestore runs this again with the new stock.
      return await _db.runTransaction<ShopOrder>((transaction) async {
        // All reads come first: Firestore requires that in a transaction.
        final slot = await transaction.get(slotRef);
        final booked = (slot.data()?['count'] as num?)?.toInt() ?? 0;
        final snapshots = [
          for (final id in productIds) await transaction.get(_products.doc(id)),
        ];

        if (booked >= shop.maxOrdersPerSlot) {
          throw const OrderFailure(
            'That pickup time has just filled up. Please choose another '
            'time.',
          );
        }

        final items = <OrderItem>[];
        final remaining = <String, int>{};
        for (final snapshot in snapshots) {
          final data = snapshot.data();
          final product =
              data == null ? null : Product.fromMap(snapshot.id, data);
          if (product == null ||
              !product.isAvailable ||
              product.shopId != shop.id) {
            throw const OrderFailure(
              'An item in your cart is no longer sold by this shop.',
            );
          }
          final wanted = quantities[product.id] ?? 0;
          if (wanted <= 0) continue;
          if (product.stock < wanted) {
            throw OrderFailure(
              product.stock <= 0
                  ? '${product.name} has just sold out.'
                  : 'Only ${product.stock} of ${product.name} left in '
                      'stock.',
            );
          }
          remaining[product.id] = product.stock - wanted;
          items.add(
            OrderItem(
              productId: product.id,
              name: product.name,
              quantity: wanted,
              unit: product.unit,
              unitPrice: product.price,
            ),
          );
        }
        if (items.isEmpty) {
          throw const OrderFailure('Your cart is empty.');
        }

        final now = DateTime.now();
        final order = ShopOrder(
          id: orderRef.id,
          orderNumber: newOrderNumber(now),
          shopId: shop.id,
          shopName: shop.name,
          customerId: customer.id,
          customerName:
              customer.fullName.isEmpty ? 'Customer' : customer.fullName,
          customerPhone: customer.phoneNumber,
          items: items,
          total: items.fold<double>(0, (total, item) => total + item.lineTotal),
          status: OrderStatus.newOrder,
          pickupTime: pickupTime,
          createdAt: now,
          paymentMethod: paymentMethod,
        );

        for (final entry in remaining.entries) {
          transaction.update(_products.doc(entry.key), <String, dynamic>{
            'stock': entry.value,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
        transaction.set(
          slotRef,
          <String, dynamic>{
            'shopId': shop.id,
            'start': Timestamp.fromDate(pickupTime),
            'count': booked + 1,
          },
          SetOptions(merge: true),
        );
        transaction.set(orderRef, order.toMap());
        return order;
      }, timeout: _transactionTimeout);
    } on OrderFailure {
      rethrow;
    } catch (error) {
      debugPrint('placeOrder failed: $error');
      throw OrderFailure(_reason(error, 'Could not place the order.'));
    }
  }

  @override
  Future<void> cancelOrder(ShopOrder order, {required String reason}) async {
    final orderRef = _orders.doc(order.id);
    final slotRef = _slots.doc(pickupSlotId(order.shopId, order.pickupTime));
    final back = <String, num>{
      for (final item in order.items)
        if (item.productId.isNotEmpty) item.productId: item.quantity,
    };

    try {
      await _db.runTransaction<void>((transaction) async {
        final current = await transaction.get(orderRef);
        final slot = await transaction.get(slotRef);
        final products = [
          for (final id in back.keys) await transaction.get(_products.doc(id)),
        ];

        final status = OrderStatus.fromValue(
          current.data()?['status'] as String?,
        );
        if (!current.exists || status != OrderStatus.newOrder) {
          throw const OrderFailure(
            'The shop has already accepted this order, so it can no longer '
            'be cancelled here. Please call the shop.',
          );
        }

        transaction.update(orderRef, <String, dynamic>{
          'status': OrderStatus.cancelled.value,
          'cancelReason': reason,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        // Put the items back on the shelf. A product the shop has deleted
        // in the meantime is skipped.
        for (final product in products) {
          if (!product.exists) continue;
          transaction.update(product.reference, <String, dynamic>{
            'stock': FieldValue.increment(back[product.id] ?? 0),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
        final booked = (slot.data()?['count'] as num?)?.toInt() ?? 0;
        if (booked > 0) {
          transaction.update(slotRef, <String, dynamic>{'count': booked - 1});
        }
      }, timeout: _transactionTimeout);
    } on OrderFailure {
      rethrow;
    } catch (error) {
      debugPrint('cancelOrder failed: $error');
      throw OrderFailure(_reason(error, 'Could not cancel the order.'));
    }
  }

  /// A sentence for the customer explaining why Firestore refused.
  String _reason(Object error, String what) {
    if (error is FirebaseException && error.code == 'permission-denied') {
      // Seen during development when the Firestore rules are too strict or
      // the test mode rules have expired.
      return '$what The database rules did not allow it (see '
          'firestore.rules in the setup guide).';
    }
    return '$what Check your internet connection and try again.';
  }

  @override
  Future<void> setNotificationRead(AppNotification notification, bool isRead) {
    return _notifications
        .doc(notification.id)
        .update(<String, dynamic>{'isRead': isRead});
  }

  @override
  Future<void> markAllNotificationsRead(List<AppNotification> notifications) {
    final batch = _db.batch();
    for (final note in notifications) {
      batch.update(_notifications.doc(note.id), <String, dynamic>{
        'isRead': true,
      });
    }
    return batch.commit();
  }

  @override
  Future<void> deleteNotification(AppNotification notification) {
    return _notifications.doc(notification.id).delete();
  }

  @override
  Future<void> saveReview(Review review) async {
    final data = review.toMap();
    data['updatedAt'] = FieldValue.serverTimestamp();
    if (review.id.isEmpty) {
      data['createdAt'] = FieldValue.serverTimestamp();
      await _reviews.add(data);
    } else {
      await _reviews.doc(review.id).set(data, SetOptions(merge: true));
    }
  }

  @override
  Future<void> deleteReview(Review review) {
    return _reviews.doc(review.id).delete();
  }

  @override
  Future<void> saveProfile(AppUser user) {
    final data = user.toProfileMap();
    data['updatedAt'] = FieldValue.serverTimestamp();
    return _users.doc(user.id).set(data, SetOptions(merge: true));
  }

  @override
  Future<void> saveFavourites(String userId, List<String> productIds) {
    return _users.doc(userId).set(
      <String, dynamic>{'favourites': productIds},
      SetOptions(merge: true),
    );
  }

  @override
  Future<void> saveSearchHistory(String userId, List<String> terms) {
    return _users.doc(userId).set(
      <String, dynamic>{'searchHistory': terms},
      SetOptions(merge: true),
    );
  }
}
