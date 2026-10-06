import '../models/app_notification.dart';
import '../models/app_user.dart';
import '../models/product.dart';
import '../models/review.dart';
import '../models/shop_order.dart';
import '../models/shop_profile.dart';
import 'demo_database.dart';
import 'market_repository.dart';

/// The customer side on in-memory demo data. Used automatically while
/// Firebase is not connected.
class MockMarketRepository implements MarketRepository {
  MockMarketRepository(this._db);

  final DemoDatabase _db;

  @override
  bool get isDemo => true;

  @override
  Stream<List<ShopProfile>> watchShops() {
    return _db.watch(() => List<ShopProfile>.unmodifiable(_db.shops));
  }

  @override
  Stream<List<Product>> watchCatalog() {
    return _db.watch(() => List<Product>.unmodifiable(_db.products));
  }

  @override
  Stream<List<ShopOrder>> watchOrders(String customerId) {
    return _db.watch(
      () => _db.orders
          .where((order) => order.customerId == customerId)
          .toList(growable: false),
    );
  }

  @override
  Stream<List<AppNotification>> watchNotifications(String userId) {
    return _db.watch(
      () => _db.notifications
          .where((note) => note.userId == userId)
          .toList(growable: false),
    );
  }

  @override
  Stream<List<Review>> watchReviews() {
    return _db.watch(() => List<Review>.unmodifiable(_db.reviews));
  }

  @override
  Stream<AppUser> watchUser(AppUser current) {
    return _db.watch(() => _db.users[current.id] ?? current);
  }

  @override
  Stream<Map<String, int>> watchCart(String userId) {
    return _db.watch(
      () => Map<String, int>.unmodifiable(
        _db.carts[userId] ?? const <String, int>{},
      ),
    );
  }

  @override
  Stream<Map<String, int>> watchSlotCounts(String shopId) {
    return _db.watch(
      () => <String, int>{
        for (final entry in _db.slotCounts.entries)
          if (entry.key.startsWith('${shopId}_')) entry.key: entry.value,
      },
    );
  }

  @override
  Future<void> saveCart(String userId, Map<String, int> items) async {
    _db.carts[userId] = Map<String, int>.of(items);
    _db.changed();
  }

  @override
  Future<ShopOrder> placeOrder({
    required AppUser customer,
    required ShopProfile shop,
    required Map<String, int> quantities,
    required DateTime pickupTime,
    required String paymentMethod,
  }) async {
    await Future<void>.delayed(DemoDatabase.latency);
    return _db.placeOrder(
      customer: customer,
      shop: shop,
      quantities: quantities,
      pickupTime: pickupTime,
      paymentMethod: paymentMethod,
    );
  }

  @override
  Future<void> cancelOrder(ShopOrder order, {required String reason}) async {
    await Future<void>.delayed(DemoDatabase.latency);
    _db.setOrderStatus(
      order.id,
      OrderStatus.cancelled,
      cancelReason: reason,
      byCustomer: true,
    );
  }

  @override
  Future<void> setNotificationRead(
    AppNotification notification,
    bool isRead,
  ) async {
    _db.notifications = [
      for (final note in _db.notifications)
        note.id == notification.id ? note.copyWith(isRead: isRead) : note,
    ];
    _db.changed();
  }

  @override
  Future<void> markAllNotificationsRead(
    List<AppNotification> notifications,
  ) async {
    final ids = notifications.map((note) => note.id).toSet();
    _db.notifications = [
      for (final note in _db.notifications)
        ids.contains(note.id) ? note.copyWith(isRead: true) : note,
    ];
    _db.changed();
  }

  @override
  Future<void> deleteNotification(AppNotification notification) async {
    _db.notifications = [
      for (final note in _db.notifications)
        if (note.id != notification.id) note,
    ];
    _db.changed();
  }

  @override
  Future<void> saveReview(Review review) async {
    await Future<void>.delayed(DemoDatabase.latency);
    final now = DateTime.now();
    if (review.id.isEmpty) {
      _db.reviews = [
        ..._db.reviews,
        review.copyWith(
            id: _db.newId('review'), createdAt: now, updatedAt: now),
      ];
    } else {
      _db.reviews = [
        for (final existing in _db.reviews)
          existing.id == review.id
              ? review.copyWith(createdAt: existing.createdAt, updatedAt: now)
              : existing,
      ];
    }
    _db.changed();
  }

  @override
  Future<void> deleteReview(Review review) async {
    await Future<void>.delayed(DemoDatabase.latency);
    _db.reviews = [
      for (final existing in _db.reviews)
        if (existing.id != review.id) existing,
    ];
    _db.changed();
  }

  void _updateUser(String userId, AppUser Function(AppUser) change) {
    final user = _db.users[userId];
    if (user == null) return;
    _db.users[userId] = change(user);
    _db.changed();
  }

  @override
  Future<void> saveProfile(AppUser user) async {
    await Future<void>.delayed(DemoDatabase.latency);
    _updateUser(
      user.id,
      (existing) => existing.copyWith(
        fullName: user.fullName,
        phoneNumber: user.phoneNumber,
        photoUrl: user.photoUrl,
        removePhoto: user.photoUrl == null,
      ),
    );
  }

  @override
  Future<void> saveFavourites(String userId, List<String> productIds) async {
    _updateUser(userId, (user) => user.copyWith(favourites: productIds));
  }

  @override
  Future<void> saveSearchHistory(String userId, List<String> terms) async {
    _updateUser(userId, (user) => user.copyWith(searchHistory: terms));
  }
}
