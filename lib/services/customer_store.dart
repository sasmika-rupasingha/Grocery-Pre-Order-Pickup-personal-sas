import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_notification.dart';
import '../models/app_user.dart';
import '../models/cart_line.dart';
import '../models/product.dart';
import '../models/review.dart';
import '../models/shop_order.dart';
import '../models/shop_profile.dart';
import 'market_repository.dart';

/// Holds the live data for one customer and tells the screens when it
/// changes: the shops, every shop's products, the customer's cart, orders,
/// notifications and reviews.
///
/// Every customer screen listens to this one object (like ShopStore on the
/// shop owner side), so the cart badge, product cards and order status
/// always agree with each other.
class CustomerStore extends ChangeNotifier {
  CustomerStore({required this.repository, required AppUser user})
      : _user = user {
    _subs = [
      repository.watchShops().listen(
        (list) {
          shops = list;
          shopsError = null;
          notifyListeners();
        },
        onError: (Object error) {
          debugPrint('Shops stream failed: $error');
          shopsError = error;
          notifyListeners();
        },
      ),
      repository.watchCatalog().listen(
        (list) {
          catalog = list;
          catalogError = null;
          notifyListeners();
        },
        onError: (Object error) {
          debugPrint('Catalog stream failed: $error');
          catalogError = error;
          notifyListeners();
        },
      ),
      repository.watchOrders(user.id).listen(
        _onOrders,
        onError: (Object error) {
          debugPrint('Orders stream failed: $error');
          ordersError = error;
          notifyListeners();
        },
      ),
      repository.watchNotifications(user.id).listen(
        (list) {
          final oldest = DateTime.fromMillisecondsSinceEpoch(0);
          notifications = [...list]..sort(
              (a, b) =>
                  (b.createdAt ?? oldest).compareTo(a.createdAt ?? oldest),
            );
          notifyListeners();
        },
        onError: (Object error) {
          debugPrint('Notifications stream failed: $error');
        },
      ),
      repository.watchReviews().listen(
        (list) {
          reviews = list;
          notifyListeners();
        },
        onError: (Object error) => debugPrint('Reviews stream failed: $error'),
      ),
      repository.watchUser(user).listen((profile) {
        // Right after the customer changed their favourites or search
        // history on this phone, the phone's copy is the newest one.
        _user = _editedRecently(_lastListEdit)
            ? profile.copyWith(
                favourites: _user.favourites,
                searchHistory: _user.searchHistory,
              )
            : profile;
        notifyListeners();
      }, onError: (Object error) => debugPrint('User stream failed: $error')),
      repository.watchCart(user.id).listen((items) {
        // While the customer is tapping plus and minus, the cart on this
        // phone is newer than the saved copy that is still on its way
        // back, so the saved copy must not overwrite it.
        if (cartLoaded && (_cartSaves > 0 || _editedRecently(_lastCartEdit))) {
          return;
        }
        _cart = Map<String, int>.of(items);
        cartLoaded = true;
        notifyListeners();
      }, onError: (Object error) => debugPrint('Cart stream failed: $error')),
    ];

    // Rebuild twice a minute so "Open until", pickup countdowns and
    // "5m ago" labels stay correct.
    _clock = Timer.periodic(
      const Duration(seconds: 30),
      (_) => notifyListeners(),
    );
  }

  final MarketRepository repository;

  AppUser _user;

  /// The logged-in customer, kept up to date with their saved profile.
  AppUser get user => _user;

  /// Null until the first result arrives.
  List<ShopProfile>? shops;
  Object? shopsError;

  /// Every product of every shop. Null until the first result arrives.
  List<Product>? catalog;
  Object? catalogError;

  /// This customer's orders. Null until the first result arrives.
  List<ShopOrder>? orders;
  Object? ordersError;

  /// Newest first. Null until the first result arrives.
  List<AppNotification>? notifications;

  List<Review> reviews = const <Review>[];

  Map<String, int> _cart = <String, int>{};
  bool cartLoaded = false;

  /// Cart saves that have not finished yet.
  int _cartSaves = 0;
  DateTime? _lastCartEdit;

  /// When the favourites or search history were last changed on this phone.
  DateTime? _lastListEdit;

  /// For this long after a change made here, this phone's copy wins over a
  /// saved copy arriving from the backend.
  static const Duration _localWins = Duration(seconds: 3);

  bool _editedRecently(DateTime? edit) {
    return edit != null && DateTime.now().difference(edit) < _localWins;
  }

  late final List<StreamSubscription<dynamic>> _subs;
  Timer? _clock;
  bool _disposed = false;

  final Set<String> _busyIds = <String>{};
  Map<String, OrderStatus>? _knownStatuses;
  final StreamController<ShopOrder> _statusController =
      StreamController<ShopOrder>.broadcast();

  /// Fires when a shop changes the status of one of this customer's orders
  /// while the app is open (FR-07).
  Stream<ShopOrder> get statusChanges => _statusController.stream;

  bool get isDemo => repository.isDemo;

  // ------------------------------------------------------------------ shops

  ShopProfile? shopById(String id) {
    for (final shop in shops ?? const <ShopProfile>[]) {
      if (shop.id == id) return shop;
    }
    return null;
  }

  /// The shop's name, falling back to the name saved on an order.
  String shopName(String shopId, {String fallback = ''}) {
    final name = shopById(shopId)?.name ?? fallback;
    return name.isEmpty ? 'Grocery shop' : name;
  }

  /// Shops that sell at least one product, the ones open now first.
  List<ShopProfile> get activeShops {
    final withProducts = <String>{
      for (final product in products) product.shopId,
    };
    final now = DateTime.now();
    final list = (shops ?? const <ShopProfile>[])
        .where((shop) => withProducts.contains(shop.id))
        .toList()
      ..sort((a, b) {
        final aOpen = a.isOpenAt(now);
        final bOpen = b.isOpenAt(now);
        if (aOpen != bOpen) return aOpen ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    return list;
  }

  // --------------------------------------------------------------- products

  /// Products customers can see: switched on by the shop ("Online
  /// Availability") and belonging to a shop that still exists. Out-of-stock
  /// products stay visible, marked as such (FR-02).
  List<Product> get products {
    final list = catalog;
    if (list == null) return const <Product>[];
    final known =
        shops == null ? null : <String>{for (final shop in shops!) shop.id};
    return list
        .where(
          (product) =>
              product.isAvailable &&
              (known == null || known.contains(product.shopId)),
        )
        .toList();
  }

  /// Any product by id, including ones a shop has hidden. Null when the
  /// shop deleted it.
  Product? productById(String id) {
    for (final product in catalog ?? const <Product>[]) {
      if (product.id == id) return product;
    }
    return null;
  }

  List<Product> productsOfShop(String shopId) {
    return _sorted(products.where((product) => product.shopId == shopId));
  }

  List<Product> productsInCategory(String category) {
    return _sorted(products.where((product) => product.category == category));
  }

  /// The products of [category], or every product when it is null.
  List<Product> productsInCategoryOrAll(String? category) {
    return category == null ? _sorted(products) : productsInCategory(category);
  }

  /// Categories that have at least one product, in the usual order.
  List<String> get categories {
    final used = <String>{for (final product in products) product.category};
    return [
      for (final category in kProductCategories)
        if (used.contains(category)) category,
      ...used.where((c) => c.isNotEmpty && !kProductCategories.contains(c)),
    ];
  }

  /// In-stock products first, then by name.
  List<Product> _sorted(Iterable<Product> source) {
    return source.toList()
      ..sort((a, b) {
        if (a.isOutOfStock != b.isOutOfStock) return a.isOutOfStock ? 1 : -1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
  }

  /// A mix from every shop for the Home screen: in-stock products, the
  /// most recently added or restocked first.
  List<Product> get featuredProducts {
    final oldest = DateTime.fromMillisecondsSinceEpoch(0);
    final list = products.where((product) => !product.isOutOfStock).toList()
      ..sort(
        (a, b) => (b.updatedAt ?? oldest).compareTo(a.updatedAt ?? oldest),
      );
    return list;
  }

  /// FR-01: products whose name, category or shop matches every word typed.
  List<Product> searchProducts(String query) {
    final words = query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();
    if (words.isEmpty) return const <Product>[];
    return _sorted(
      products.where((product) {
        final text = '${product.name} ${product.category} '
                '${shopName(product.shopId)}'
            .toLowerCase();
        return words.every(text.contains);
      }),
    );
  }

  List<ShopProfile> searchShops(String query) {
    final text = query.trim().toLowerCase();
    if (text.isEmpty) return const <ShopProfile>[];
    return activeShops
        .where(
          (shop) =>
              shop.name.toLowerCase().contains(text) ||
              shop.address.toLowerCase().contains(text),
        )
        .toList();
  }

  // ------------------------------------------------------------------- cart

  /// How many of this product are in the cart.
  int quantityInCart(String productId) => _cart[productId] ?? 0;

  /// Number shown on the cart badge: how many different products.
  int get cartCount => _cart.length;

  /// The cart joined with the live products, so prices and stock are always
  /// current. A product the shop deleted simply drops out.
  List<CartLine> get cartLines {
    final lines = <CartLine>[];
    for (final entry in _cart.entries) {
      final product = productById(entry.key);
      if (product != null) {
        lines.add(CartLine(product: product, quantity: entry.value));
      }
    }
    lines.sort(
      (a, b) =>
          a.product.name.toLowerCase().compareTo(b.product.name.toLowerCase()),
    );
    return lines;
  }

  /// The cart split by shop, because each shop gets its own order and its
  /// own pickup time.
  Map<String, List<CartLine>> get cartByShop {
    final groups = <String, List<CartLine>>{};
    for (final line in cartLines) {
      groups.putIfAbsent(line.product.shopId, () => <CartLine>[]).add(line);
    }
    return groups;
  }

  List<CartLine> cartLinesOf(String shopId) =>
      cartByShop[shopId] ?? const <CartLine>[];

  double cartTotalOf(String shopId) {
    return cartLinesOf(
      shopId,
    ).fold<double>(0, (sum, line) => sum + line.lineTotal);
  }

  /// Sets how many of [product] are in the cart. 0 removes it. The amount is
  /// capped at the stock on the shelf.
  Future<void> setCartQuantity(Product product, int quantity) {
    final capped = quantity > product.stock ? product.stock : quantity;
    if (capped <= 0) {
      _cart.remove(product.id);
    } else {
      _cart[product.id] = capped;
    }
    notifyListeners();
    return _saveCart();
  }

  Future<void> removeFromCart(String productId) {
    _cart.remove(productId);
    notifyListeners();
    return _saveCart();
  }

  /// Takes the ordered products out of the cart after checkout.
  Future<void> removeManyFromCart(Iterable<String> productIds) {
    productIds.forEach(_cart.remove);
    notifyListeners();
    return _saveCart();
  }

  Future<void> _saveCart() async {
    _lastCartEdit = DateTime.now();
    _cartSaves++;
    try {
      await repository
          .saveCart(_user.id, Map<String, int>.of(_cart))
          .timeout(const Duration(seconds: 8));
    } catch (error) {
      // Offline: Firestore keeps the change and sends it later.
      debugPrint('saveCart did not finish: $error');
    } finally {
      _cartSaves--;
    }
  }

  // ------------------------------------------------------------- favourites

  bool isFavourite(String productId) => _user.favourites.contains(productId);

  List<Product> get favouriteProducts {
    final ids = _user.favourites.toSet();
    return _sorted(products.where((product) => ids.contains(product.id)));
  }

  /// Returns true when the product is now a favourite.
  bool toggleFavourite(Product product) {
    final next = [..._user.favourites];
    final added = !next.remove(product.id);
    if (added) next.insert(0, product.id);
    _user = _user.copyWith(favourites: next);
    _lastListEdit = DateTime.now();
    notifyListeners();
    _quietly(repository.saveFavourites(_user.id, next), 'saveFavourites');
    return added;
  }

  // --------------------------------------------------------- search history

  static const int maxSearchHistory = 8;

  /// Remembers a search, newest first, without duplicates.
  void rememberSearch(String term) {
    final text = term.trim();
    if (text.length < 2) return;
    final next = [
      text,
      ..._user.searchHistory.where(
        (old) => old.toLowerCase() != text.toLowerCase(),
      ),
    ].take(maxSearchHistory).toList();
    _setSearchHistory(next);
  }

  void forgetSearch(String term) {
    _setSearchHistory(_user.searchHistory.where((old) => old != term).toList());
  }

  void clearSearchHistory() => _setSearchHistory(const <String>[]);

  void _setSearchHistory(List<String> next) {
    _user = _user.copyWith(searchHistory: next);
    _lastListEdit = DateTime.now();
    notifyListeners();
    _quietly(repository.saveSearchHistory(_user.id, next), 'saveSearchHistory');
  }

  void _quietly(Future<void> save, String what) {
    save.timeout(const Duration(seconds: 8)).catchError((Object error) {
      debugPrint('$what did not finish: $error');
    });
  }

  // ----------------------------------------------------------------- orders

  void _onOrders(List<ShopOrder> list) {
    final known = _knownStatuses;
    if (known != null) {
      for (final order in list) {
        final before = known[order.id];
        if (before != null && before != order.status) {
          _statusController.add(order);
        }
      }
    }
    _knownStatuses = {for (final order in list) order.id: order.status};
    orders = [...list]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    ordersError = null;
    notifyListeners();
  }

  ShopOrder? orderById(String id) {
    for (final order in orders ?? const <ShopOrder>[]) {
      if (order.id == id) return order;
    }
    return null;
  }

  /// Orders still on their way: the soonest pickup first, with orders that
  /// are ready to collect at the very top.
  List<ShopOrder> get activeOrders {
    final list = (orders ?? const <ShopOrder>[])
        .where((order) => order.isActive)
        .toList()
      ..sort((a, b) {
        final aReady = a.status == OrderStatus.ready;
        final bReady = b.status == OrderStatus.ready;
        if (aReady != bReady) return aReady ? -1 : 1;
        return a.pickupTime.compareTo(b.pickupTime);
      });
    return list;
  }

  /// Completed and cancelled orders, newest first.
  List<ShopOrder> get pastOrders {
    return (orders ?? const <ShopOrder>[])
        .where((order) => !order.isActive)
        .toList();
  }

  // ---------------------------------------------------------- notifications

  int get unreadNotificationCount {
    return (notifications ?? const <AppNotification>[])
        .where((note) => !note.isRead)
        .length;
  }

  // ---------------------------------------------------------------- reviews

  /// Newest first.
  List<Review> reviewsOfShop(String shopId) {
    final oldest = DateTime.fromMillisecondsSinceEpoch(0);
    return reviews.where((review) => review.shopId == shopId).toList()
      ..sort(
        (a, b) => (b.createdAt ?? oldest).compareTo(a.createdAt ?? oldest),
      );
  }

  RatingSummary ratingOf(String shopId) {
    return RatingSummary.of(reviews.where((review) => review.shopId == shopId));
  }

  /// This customer's review of an order, or null when not reviewed yet.
  Review? reviewOfOrder(String orderId) {
    for (final review in reviews) {
      if (review.orderId == orderId && review.userId == _user.id) {
        return review;
      }
    }
    return null;
  }

  /// Collected orders from this shop that the customer has not reviewed.
  List<ShopOrder> reviewableOrders(String shopId) {
    return pastOrders
        .where(
          (order) =>
              order.shopId == shopId &&
              order.status == OrderStatus.completed &&
              reviewOfOrder(order.id) == null,
        )
        .toList();
  }

  // ------------------------------------------------------------- busy state

  /// True while a change with this id is being saved.
  bool isBusy(String id) => _busyIds.contains(id);

  void setBusy(String id, bool busy) {
    if (busy) {
      _busyIds.add(id);
    } else {
      _busyIds.remove(id);
    }
    notifyListeners();
  }

  @override
  void notifyListeners() {
    // A save can finish after the customer has logged out.
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _clock?.cancel();
    for (final sub in _subs) {
      sub.cancel();
    }
    _statusController.close();
    super.dispose();
  }
}
