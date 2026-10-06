// Functional tests for the data flow between the customer side and the shop
// owner side. Run them with:
//
//   flutter test test/order_flow_test.dart
//
// They use the in-memory demo backend (the same one the app uses before
// Firebase is connected), so they need no internet and no Firebase project.
// Each test starts from fresh demo data: three shops, their products, and
// the demo customer Nimasha Perera.
//
// The imports point at the lib folder directly so the file works whatever
// the project is called in pubspec.yaml.

// ignore_for_file: avoid_relative_lib_imports

import 'package:flutter_test/flutter_test.dart';

import '../lib/models/app_notification.dart';
import '../lib/models/app_user.dart';
import '../lib/models/product.dart';
import '../lib/models/review.dart';
import '../lib/models/shop_order.dart';
import '../lib/models/shop_profile.dart';
import '../lib/services/app_session.dart';
import '../lib/services/auth_service.dart';
import '../lib/services/customer_store.dart';
import '../lib/services/demo_data.dart';
import '../lib/services/demo_database.dart';
import '../lib/services/mock_auth_service.dart';
import '../lib/services/mock_market_repository.dart';
import '../lib/services/mock_shop_repository.dart';
import '../lib/services/shop_store.dart';

const String _riceId = 'demo_shop_samba_rice';
const String _milkId = 'demo_shop_fresh_milk';
const String _carrotId = 'demo_shop_2_carrot';

/// Everything one test needs: the backend, the logged-in customer's live
/// data and Green Mart's owner's live data.
class _World {
  _World() : db = DemoDatabase() {
    auth = MockAuthService(db);
    market = MockMarketRepository(db);
    shops = MockShopRepository(db);
    customer = CustomerStore(
      repository: market,
      user: db.users[kDemoCustomerId]!,
    );
    owner = ShopStore(repository: shops, shopId: kDemoShopId);
  }

  final DemoDatabase db;
  late final MockAuthService auth;
  late final MockMarketRepository market;
  late final MockShopRepository shops;
  late final CustomerStore customer;
  late final ShopStore owner;

  ShopProfile get greenMart => customer.shopById(kDemoShopId)!;

  /// The first pickup time Green Mart still offers.
  DateTime firstSlot() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    for (var day = 0; day < 4; day++) {
      final slots = greenMart.bookableSlotsOn(
        today.add(Duration(days: day)),
        now: now,
      );
      if (slots.isNotEmpty) return slots.first;
    }
    throw StateError('Green Mart offers no pickup slots');
  }

  Future<ShopOrder> order(Map<String, int> quantities, {DateTime? slot}) {
    return market.placeOrder(
      customer: customer.user,
      shop: greenMart,
      quantities: quantities,
      pickupTime: slot ?? firstSlot(),
      paymentMethod: 'Cash on Pickup',
    );
  }

  void dispose() {
    customer.dispose();
    owner.dispose();
  }
}

/// Lets the live streams deliver their latest values.
Future<void> _settle() {
  return Future<void>.delayed(const Duration(milliseconds: 30));
}

Future<_World> _start() async {
  final world = _World();
  await _settle();
  return world;
}

void main() {
  group('FR-01 search', () {
    test('TC-01 finds a product by name in every shop that sells it',
        () async {
      final w = await _start();
      final hits = w.customer.searchProducts('fresh milk');
      expect(hits.length, 2);
      expect(hits.map((p) => p.shopId).toSet().length, 2);
      w.dispose();
    });

    test('TC-02 finds products and shops by shop name; no match is empty',
        () async {
      final w = await _start();
      expect(w.customer.searchProducts('city fresh'), isNotEmpty);
      expect(w.customer.searchShops('city').length, 1);
      expect(w.customer.searchProducts('zzzz'), isEmpty);
      w.dispose();
    });
  });

  group('FR-02 and FR-05 availability', () {
    test('TC-03 a product the owner adds appears for customers at once',
        () async {
      final w = await _start();
      await w.shops.saveProduct(
        const Product(
          id: '',
          shopId: kDemoShopId,
          name: 'Kithul Treacle',
          category: 'Snacks',
          unit: 'Bottle',
          price: 950,
          stock: 3,
        ),
      );
      await _settle();
      final found = w.customer.searchProducts('treacle');
      expect(found.length, 1);
      expect(found.single.stock, 3);
      expect(w.customer.shopName(found.single.shopId), 'Green Mart');
      w.dispose();
    });

    test('TC-04 out-of-stock products are shown as out of stock', () async {
      final w = await _start();
      final bread = w.customer.products
          .firstWhere((p) => p.name == 'Traditional White Bread 450g');
      expect(bread.isOutOfStock, isTrue);
      w.dispose();
    });

    test('TC-05 restocking and hiding a product reach the customer',
        () async {
      final w = await _start();
      final rice = w.customer.productById(_riceId)!;
      await w.shops.setStock(rice, 0);
      await _settle();
      expect(w.customer.productById(_riceId)!.isOutOfStock, isTrue);

      await w.shops.addStock(rice, 7);
      await _settle();
      expect(w.customer.productById(_riceId)!.stock, 7);

      await w.shops.saveProduct(
        w.customer.productById(_riceId)!.copyWith(isAvailable: false),
      );
      await _settle();
      expect(w.customer.products.any((p) => p.id == _riceId), isFalse);
      w.dispose();
    });

    test('TC-06 a deleted product leaves the catalog and the cart',
        () async {
      final w = await _start();
      final rice = w.customer.productById(_riceId)!;
      await w.customer.setCartQuantity(rice, 1);
      await w.shops.deleteProduct(rice);
      await _settle();
      expect(w.customer.productById(_riceId), isNull);
      expect(w.customer.cartLines, isEmpty);
      w.dispose();
    });
  });

  group('FR-03 cart', () {
    test('TC-07 add, change and remove, grouped by shop', () async {
      final w = await _start();
      final rice = w.customer.productById(_riceId)!;
      final carrot = w.customer.productById(_carrotId)!;

      await w.customer.setCartQuantity(rice, 2);
      await w.customer.setCartQuantity(carrot, 1);
      expect(w.customer.cartCount, 2);
      expect(w.customer.cartByShop.length, 2);
      expect(w.customer.cartTotalOf(kDemoShopId), 490);

      await w.customer.setCartQuantity(rice, 3);
      expect(w.customer.quantityInCart(_riceId), 3);

      await w.customer.removeFromCart(_riceId);
      expect(w.customer.quantityInCart(_riceId), 0);
      expect(w.customer.cartByShop.keys.single, 'demo_shop_2');
      w.dispose();
    });

    test('TC-08 the quantity cannot go above the stock', () async {
      final w = await _start();
      final rice = w.customer.productById(_riceId)!;
      await w.customer.setCartQuantity(rice, rice.stock + 50);
      expect(w.customer.quantityInCart(_riceId), rice.stock);
      w.dispose();
    });

    test('TC-09 the cart is saved for the customer', () async {
      final w = await _start();
      await w.customer.setCartQuantity(w.customer.productById(_milkId)!, 2);
      await _settle();
      expect(w.db.carts[kDemoCustomerId], {_milkId: 2});
      w.dispose();
    });
  });

  group('FR-03 and FR-04 placing an order', () {
    test('TC-10 the order reaches the shop and the stock goes down',
        () async {
      final w = await _start();
      final before = w.owner.orders!.length;
      final slot = w.firstSlot();

      final order = await w.order({_riceId: 2, _milkId: 1}, slot: slot);
      await _settle();

      expect(order.total, 2 * 245 + 450);
      expect(order.shopName, 'Green Mart');
      expect(w.customer.productById(_riceId)!.stock, 43);
      expect(w.customer.productById(_milkId)!.stock, 23);

      final received = w.owner.orderById(order.id)!;
      expect(w.owner.orders!.length, before + 1);
      expect(received.status, OrderStatus.newOrder);
      expect(received.customerName, 'Nimasha Perera');
      expect(received.pickupTime, slot);
      expect(received.items.length, 2);
      expect(w.customer.activeOrders.any((o) => o.id == order.id), isTrue);
      w.dispose();
    });

    test('TC-11 an order for more than the stock is refused', () async {
      final w = await _start();
      await expectLater(
        w.order({_riceId: 999}),
        throwsA(isA<OrderFailure>()),
      );
      await _settle();
      expect(w.customer.productById(_riceId)!.stock, 45);
      w.dispose();
    });

    test('TC-12 pickup times are in the future and inside opening hours',
        () async {
      final w = await _start();
      final now = DateTime.now();
      final tomorrow = DateTime(now.year, now.month, now.day + 1);
      final slots = w.greenMart.bookableSlotsOn(tomorrow, now: now);
      expect(slots, isNotEmpty);
      for (final slot in slots) {
        expect(slot.isAfter(now), isTrue);
        expect(w.greenMart.isOpenAt(slot), isTrue);
      }
      w.dispose();
    });

    test('TC-13 a pickup slot stops taking orders when it is full', () async {
      final w = await _start();
      final slot = w.firstSlot();
      for (var i = 0; i < w.greenMart.maxOrdersPerSlot; i++) {
        await w.order({_riceId: 1}, slot: slot);
      }
      await expectLater(
        w.order({_riceId: 1}, slot: slot),
        throwsA(isA<OrderFailure>()),
      );
      final counts = await w.market.watchSlotCounts(kDemoShopId).first;
      expect(counts.values.single, w.greenMart.maxOrdersPerSlot);
      w.dispose();
    });
  });

  group('FR-06 and FR-07 order status', () {
    test('TC-14 accepted, ready and collected reach the customer live',
        () async {
      final w = await _start();
      final order = await w.order({_riceId: 1});
      await _settle();
      final seen = <OrderStatus>[];
      final sub = w.customer.statusChanges.listen((o) => seen.add(o.status));

      for (final status in [
        OrderStatus.preparing,
        OrderStatus.ready,
        OrderStatus.completed,
      ]) {
        await w.shops.updateOrderStatus(w.owner.orderById(order.id)!, status);
        await _settle();
        expect(w.customer.orderById(order.id)!.status, status);
      }

      expect(seen, [
        OrderStatus.preparing,
        OrderStatus.ready,
        OrderStatus.completed,
      ]);
      final live = w.customer.orderById(order.id)!;
      expect(live.acceptedAt, isNotNull);
      expect(live.readyAt, isNotNull);
      expect(live.completedAt, isNotNull);
      await sub.cancel();
      w.dispose();
    });

    test('TC-15 the customer gets a notification for every step', () async {
      final w = await _start();
      final order = await w.order({_riceId: 1});
      await _settle();
      for (final status in [
        OrderStatus.preparing,
        OrderStatus.ready,
        OrderStatus.completed,
      ]) {
        await w.shops.updateOrderStatus(w.owner.orderById(order.id)!, status);
      }
      await _settle();

      final types = w.customer.notifications!
          .where((n) => n.orderId == order.id)
          .map((n) => n.type)
          .toSet();
      expect(types, {
        AppNotification.orderAccepted,
        AppNotification.orderReady,
        AppNotification.orderCompleted,
      });
      expect(
        w.customer.notifications!.first.type,
        AppNotification.orderCompleted,
      );
      w.dispose();
    });

    test('TC-16 rejecting tells the customer why and restores the stock',
        () async {
      final w = await _start();
      final order = await w.order({_riceId: 4});
      await _settle();
      expect(w.customer.productById(_riceId)!.stock, 41);

      await w.shops.updateOrderStatus(
        w.owner.orderById(order.id)!,
        OrderStatus.cancelled,
        cancelReason: 'An item is out of stock',
      );
      await _settle();

      expect(w.customer.orderById(order.id)!.status, OrderStatus.cancelled);
      expect(w.customer.productById(_riceId)!.stock, 45);
      final note = w.customer.notifications!
          .firstWhere((n) => n.orderId == order.id);
      expect(note.type, AppNotification.orderCancelled);
      expect(note.body.contains('An item is out of stock'), isTrue);
      w.dispose();
    });

    test('TC-17 the customer can cancel only before the shop accepts',
        () async {
      final w = await _start();
      final slot = w.firstSlot();
      final first = await w.order({_riceId: 2}, slot: slot);
      await _settle();

      await w.market.cancelOrder(
        w.customer.orderById(first.id)!,
        reason: 'Cancelled by the customer',
      );
      await _settle();
      expect(w.owner.orderById(first.id)!.status, OrderStatus.cancelled);
      expect(w.customer.productById(_riceId)!.stock, 45);
      final counts = await w.market.watchSlotCounts(kDemoShopId).first;
      expect(counts.values.single, 0);

      final second = await w.order({_riceId: 1}, slot: slot);
      await _settle();
      await w.shops.updateOrderStatus(
        w.owner.orderById(second.id)!,
        OrderStatus.preparing,
      );
      await _settle();
      await expectLater(
        w.market.cancelOrder(
          w.customer.orderById(second.id)!,
          reason: 'Cancelled by the customer',
        ),
        throwsA(isA<OrderFailure>()),
      );
      w.dispose();
    });

    test('TC-18 a collected order cannot be changed again', () async {
      final w = await _start();
      final order = await w.order({_riceId: 1});
      await _settle();
      await w.shops.updateOrderStatus(
        w.owner.orderById(order.id)!,
        OrderStatus.completed,
      );
      await _settle();
      await expectLater(
        w.shops.updateOrderStatus(
          w.owner.orderById(order.id)!,
          OrderStatus.preparing,
        ),
        throwsA(isA<OrderFailure>()),
      );
      w.dispose();
    });
  });

  group('FR-08 many shops', () {
    test('TC-19 an owner sees only their own shop', () async {
      final w = await _start();
      final other = ShopStore(repository: w.shops, shopId: 'demo_shop_2');
      await _settle();

      final order = await w.order({_riceId: 1});
      await _settle();

      expect(w.owner.orderById(order.id), isNotNull);
      expect(other.orderById(order.id), isNull);
      expect(other.products!.every((p) => p.shopId == 'demo_shop_2'), isTrue);
      expect(w.owner.products!.every((p) => p.shopId == kDemoShopId), isTrue);
      other.dispose();
      w.dispose();
    });

    test('TC-20 a newly registered shop appears once it has a product',
        () async {
      final w = await _start();
      final session = AppSession(w.auth);
      await session.register(
        const RegistrationDetails(
          role: UserRole.shopOwner,
          fullName: 'Test Owner',
          email: 'owner@corner.lk',
          phoneNumber: '0770000000',
          password: 'secret1',
          shopName: 'Corner Shop',
          shopAddress: '1 Lake Road',
        ),
      );
      final shopId = session.user!.shopId!;
      await _settle();
      expect(w.customer.activeShops.any((s) => s.id == shopId), isFalse);

      await w.shops.saveProduct(
        Product(
          id: '',
          shopId: shopId,
          name: 'Jaggery',
          category: 'Snacks',
          unit: 'Pack',
          price: 300,
          stock: 8,
        ),
      );
      await _settle();
      expect(w.customer.activeShops.any((s) => s.id == shopId), isTrue);
      final jaggery = w.customer.searchProducts('jaggery').single;
      expect(w.customer.shopName(jaggery.shopId), 'Corner Shop');
      expect(w.owner.products!.any((p) => p.name == 'Jaggery'), isFalse);
      session.dispose();
      w.dispose();
    });
  });

  group('Reviews and notifications', () {
    test('TC-21 create, edit and delete a review of a collected order',
        () async {
      final w = await _start();
      final order = w.customer.reviewableOrders(kDemoShopId).first;
      final before = w.customer.ratingOf(kDemoShopId).count;

      await w.market.saveReview(
        Review(
          id: '',
          shopId: kDemoShopId,
          orderId: order.id,
          orderNumber: order.orderNumber,
          userId: kDemoCustomerId,
          userName: 'Nimasha Perera',
          rating: 3,
          comment: 'Short wait',
        ),
      );
      await _settle();
      final created = w.customer.reviewOfOrder(order.id)!;
      expect(w.customer.ratingOf(kDemoShopId).count, before + 1);
      expect(
        w.customer.reviewableOrders(kDemoShopId).any((o) => o.id == order.id),
        isFalse,
      );

      await w.market.saveReview(created.copyWith(rating: 5, comment: 'Great'));
      await _settle();
      expect(w.customer.reviewOfOrder(order.id)!.rating, 5);

      await w.market.deleteReview(w.customer.reviewOfOrder(order.id)!);
      await _settle();
      expect(w.customer.reviewOfOrder(order.id), isNull);
      expect(w.customer.ratingOf(kDemoShopId).count, before);
      w.dispose();
    });

    test('TC-22 notifications can be marked read and deleted', () async {
      final w = await _start();
      expect(w.customer.unreadNotificationCount, 1);

      await w.market.markAllNotificationsRead(w.customer.notifications!);
      await _settle();
      expect(w.customer.unreadNotificationCount, 0);

      await w.market.deleteNotification(w.customer.notifications!.first);
      await _settle();
      expect(w.customer.notifications, isEmpty);
      w.dispose();
    });
  });

  group('NFR-03 login', () {
    test('TC-23 wrong password and wrong side are refused', () async {
      final w = await _start();
      final session = AppSession(w.auth);
      await expectLater(
        session.signIn(
          email: 'nimasha@gmail.com',
          password: 'wrong',
          role: UserRole.customer,
        ),
        throwsA(isA<AuthFailure>()),
      );
      await expectLater(
        session.signIn(
          email: 'nimasha@gmail.com',
          password: kDemoPassword,
          role: UserRole.shopOwner,
        ),
        throwsA(isA<AuthFailure>()),
      );
      expect(session.user, isNull);

      await session.signIn(
        email: 'nimasha@gmail.com',
        password: kDemoPassword,
        role: UserRole.customer,
      );
      expect(session.user!.id, kDemoCustomerId);
      session.dispose();
      w.dispose();
    });

    test('TC-24 register, duplicate email, change password, log in again',
        () async {
      final w = await _start();
      final session = AppSession(w.auth);
      const details = RegistrationDetails(
        role: UserRole.customer,
        fullName: 'New Customer',
        email: 'new@customer.lk',
        phoneNumber: '0771234567',
        password: 'first123',
      );
      await session.register(details);
      expect(session.user!.role, UserRole.customer);

      await expectLater(
        session.register(details),
        throwsA(isA<AuthFailure>()),
      );
      await expectLater(
        w.auth.changePassword(
          currentPassword: 'not-it',
          newPassword: 'second123',
        ),
        throwsA(isA<AuthFailure>()),
      );
      await w.auth.changePassword(
        currentPassword: 'first123',
        newPassword: 'second123',
      );

      await session.signOut();
      expect(session.user, isNull);
      await session.signIn(
        email: 'new@customer.lk',
        password: 'second123',
        role: UserRole.customer,
      );
      expect(session.user!.fullName, 'New Customer');
      session.dispose();
      w.dispose();
    });
  });

  group('Favourites and search history', () {
    test('TC-25 favourites toggle and search history has no duplicates',
        () async {
      final w = await _start();
      final rice = w.customer.productById(_riceId)!;
      expect(w.customer.toggleFavourite(rice), isTrue);
      expect(w.customer.favouriteProducts.single.id, _riceId);
      expect(w.customer.toggleFavourite(rice), isFalse);
      expect(w.customer.favouriteProducts, isEmpty);

      w.customer.rememberSearch('milk');
      w.customer.rememberSearch('Rice');
      w.customer.rememberSearch('MILK');
      expect(w.customer.user.searchHistory, ['MILK', 'Rice']);
      w.customer.clearSearchHistory();
      expect(w.customer.user.searchHistory, isEmpty);
      w.dispose();
    });
  });
}
