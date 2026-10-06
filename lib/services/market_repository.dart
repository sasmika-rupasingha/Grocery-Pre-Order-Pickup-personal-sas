import '../models/app_notification.dart';
import '../models/app_user.dart';
import '../models/product.dart';
import '../models/review.dart';
import '../models/shop_order.dart';
import '../models/shop_profile.dart';

export 'demo_database.dart' show OrderFailure;

/// Everything the customer screens need from the backend.
///
/// Like ShopRepository on the shop owner side, the screens never talk to
/// Firestore directly. They use this class, so they work the same with real
/// data (FirestoreMarketRepository) and with demo data (MockMarketRepository).
abstract class MarketRepository {
  /// True when the data is in-memory demo data, not Firestore.
  bool get isDemo;

  /// Live list of every shop on the app.
  Stream<List<ShopProfile>> watchShops();

  /// Live list of every shop's products (FR-01, FR-02). A product a shop
  /// owner adds or restocks appears here straight away.
  Stream<List<Product>> watchCatalog();

  /// Live list of this customer's own orders, so status changes made by the
  /// shop show up at once (FR-07).
  Stream<List<ShopOrder>> watchOrders(String customerId);

  /// Live list of the messages sent to this customer.
  Stream<List<AppNotification>> watchNotifications(String userId);

  /// Live list of every shop's reviews.
  Stream<List<Review>> watchReviews();

  /// Live personal details, favourites and search history.
  Stream<AppUser> watchUser(AppUser current);

  /// Live cart: product id -> quantity.
  Stream<Map<String, int>> watchCart(String userId);

  /// Live count of orders already booked for each pickup slot of a shop.
  /// The keys come from `pickupSlotId`.
  Stream<Map<String, int>> watchSlotCounts(String shopId);

  /// Replaces the saved cart.
  Future<void> saveCart(String userId, Map<String, int> items);

  /// FR-03, FR-04: places a pre-order with one shop.
  ///
  /// Checks the stock and the pickup slot again on the server, takes the
  /// items off the shelf and creates the order in one step, so two people
  /// cannot both buy the last item. Throws [OrderFailure] with a message for
  /// the customer when something has changed.
  Future<ShopOrder> placeOrder({
    required AppUser customer,
    required ShopProfile shop,
    required Map<String, int> quantities,
    required DateTime pickupTime,
    required String paymentMethod,
  });

  /// Cancels an order the shop has not accepted yet and puts the items back
  /// in stock. Throws [OrderFailure] when the shop already accepted it.
  Future<void> cancelOrder(ShopOrder order, {required String reason});

  Future<void> setNotificationRead(AppNotification notification, bool isRead);

  Future<void> markAllNotificationsRead(List<AppNotification> notifications);

  Future<void> deleteNotification(AppNotification notification);

  /// Creates the review when its id is empty, otherwise updates it.
  Future<void> saveReview(Review review);

  Future<void> deleteReview(Review review);

  /// Saves the customer's name, phone number and photo.
  Future<void> saveProfile(AppUser user);

  Future<void> saveFavourites(String userId, List<String> productIds);

  Future<void> saveSearchHistory(String userId, List<String> terms);
}

/// The ways a customer can pay. Both are paid in the shop when collecting,
/// because the app does not take online payments.
const List<String> kPaymentMethods = ['Cash on Pickup', 'Card on Pickup'];
