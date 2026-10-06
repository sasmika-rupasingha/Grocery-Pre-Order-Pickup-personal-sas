import 'dart:async';

import '../models/app_user.dart';
import '../models/owner_profile.dart';
import '../models/product.dart';
import '../models/shop_order.dart';
import '../models/shop_profile.dart';
import 'demo_data.dart';
import 'demo_database.dart';
import 'shop_repository.dart';

/// In-memory stand-in for Firestore. Used automatically when Firebase is not
/// configured yet, so the whole app can be tried on a phone first.
/// Changes are lost when the app restarts.
///
/// It works on the shared [DemoDatabase], so orders placed on the customer
/// side arrive here, and status changes made here reach the customer.
class MockShopRepository implements ShopRepository {
  MockShopRepository(this._db);

  final DemoDatabase _db;

  @override
  bool get isDemo => true;

  @override
  Stream<List<ShopOrder>> watchOrders(String shopId) {
    return _db.watch(
      () => _db.orders
          .where((order) => order.shopId == shopId)
          .toList(growable: false),
    );
  }

  @override
  Stream<List<Product>> watchProducts(String shopId) {
    return _db.watch(
      () => _db.products
          .where((product) => product.shopId == shopId)
          .toList(growable: false),
    );
  }

  @override
  Stream<ShopProfile> watchShop(String shopId) {
    return _db.watch(() => _db.shopById(shopId) ?? ShopProfile(id: shopId));
  }

  @override
  Stream<OwnerProfile> watchOwner(String userId) {
    return _db.watch(() {
      final user = _db.users[userId];
      if (user == null) return OwnerProfile(id: userId);
      return OwnerProfile(
        id: user.id,
        fullName: user.fullName,
        email: user.email,
        phoneNumber: user.phoneNumber,
        photoUrl: user.photoUrl,
      );
    });
  }

  void _replaceOrder(String id, ShopOrder Function(ShopOrder) change) {
    _db.orders = [
      for (final order in _db.orders) order.id == id ? change(order) : order,
    ];
    _db.changed();
  }

  void _replaceProduct(String id, Product Function(Product) change) {
    _db.products = [
      for (final product in _db.products)
        product.id == id ? change(product) : product,
    ];
    _db.changed();
  }

  @override
  Future<void> updateOrderStatus(
    ShopOrder order,
    OrderStatus status, {
    String? cancelReason,
  }) async {
    await Future<void>.delayed(DemoDatabase.latency);
    _db.setOrderStatus(order.id, status, cancelReason: cancelReason);
  }

  @override
  Future<void> setPackedItems(ShopOrder order, List<int> packedIndexes) async {
    _replaceOrder(
      order.id,
      (existing) => existing.copyWith(packedIndexes: packedIndexes),
    );
  }

  @override
  Future<void> addStock(Product product, int quantity) async {
    await Future<void>.delayed(DemoDatabase.latency);
    _replaceProduct(
      product.id,
      (existing) => existing.copyWith(
        stock: existing.stock + quantity,
        updatedAt: DateTime.now(),
      ),
    );
  }

  @override
  Future<void> setStock(Product product, int stock) async {
    await Future<void>.delayed(DemoDatabase.latency);
    _replaceProduct(
      product.id,
      (existing) => existing.copyWith(stock: stock, updatedAt: DateTime.now()),
    );
  }

  @override
  Future<void> saveProduct(Product product) async {
    await Future<void>.delayed(DemoDatabase.latency);
    final now = DateTime.now();
    if (product.id.isEmpty) {
      _db.products = [
        ..._db.products,
        product.copyWith(id: _db.newId('product'), updatedAt: now),
      ];
      _db.changed();
    } else {
      _replaceProduct(product.id, (_) => product.copyWith(updatedAt: now));
    }
  }

  @override
  Future<void> deleteProduct(Product product) async {
    await Future<void>.delayed(DemoDatabase.latency);
    _db.products = [
      for (final existing in _db.products)
        if (existing.id != product.id) existing,
    ];
    _db.changed();
  }

  @override
  Future<void> saveShop(ShopProfile shop) async {
    _db.saveShop(shop);
  }

  @override
  Future<void> saveOwner(OwnerProfile owner) async {
    await Future<void>.delayed(DemoDatabase.latency);
    final user =
        _db.users[owner.id] ?? AppUser(id: owner.id, role: UserRole.shopOwner);
    _db.users[owner.id] = user.copyWith(
      fullName: owner.fullName,
      email: owner.email,
      phoneNumber: owner.phoneNumber,
      photoUrl: owner.photoUrl,
      removePhoto: !owner.hasPhoto,
    );
    _db.changed();
  }

  @override
  Future<void> seedDemoData(String shopId) async {
    // Gives a shop registered during the demo the sample products.
    final hasProducts = _db.products.any((p) => p.shopId == shopId);
    if (hasProducts) return;
    _db.products = [..._db.products, ...demoProducts(shopId)];
    _db.changed();
  }
}
