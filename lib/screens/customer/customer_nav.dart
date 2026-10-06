import 'package:flutter/material.dart';

import '../../models/product.dart';
import '../../models/shop_order.dart';
import '../../services/app_session.dart';
import '../../services/customer_store.dart';
import 'cart_screen.dart';
import 'customer_actions.dart';
import 'notifications_screen.dart';
import 'order_confirmed_screen.dart';
import 'pickup_time_screen.dart';
import 'product_details_screen.dart';
import 'product_list_screen.dart';
import 'reviews_screen.dart';
import 'search_screen.dart';
import 'shop_screen.dart';
import 'shops_screen.dart';
import 'track_order_screen.dart';

/// Opens the customer screens and carries what they all need: the live
/// data ([store]), the actions ([actions]) and the login ([session]).
///
/// Every customer screen receives this one object, so a product opens the
/// same way from Home, a shop page, search results or the cart.
class CustomerNav {
  CustomerNav({
    required this.store,
    required this.actions,
    required this.session,
    required this.onSwitchTab,
  });

  static const int homeTab = 0;
  static const int ordersTab = 1;
  static const int favouritesTab = 2;
  static const int profileTab = 3;

  final CustomerStore store;
  final CustomerActions actions;
  final AppSession session;

  /// Shows one of the four bottom tabs.
  final ValueChanged<int> onSwitchTab;

  Future<T?> _push<T>(BuildContext context, Widget screen) {
    return Navigator.of(context).push(
      MaterialPageRoute<T>(builder: (context) => screen),
    );
  }

  /// Closes every screen opened on top of the tabs and shows [tab].
  void backToTab(BuildContext context, int tab) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    onSwitchTab(tab);
  }

  void openProduct(BuildContext context, Product product) {
    _push<void>(
        context, ProductDetailsScreen(nav: this, productId: product.id));
  }

  void openShop(BuildContext context, String shopId) {
    _push<void>(context, ShopScreen(nav: this, shopId: shopId));
  }

  void openShops(BuildContext context) {
    _push<void>(context, ShopsScreen(nav: this));
  }

  /// A category's products, or every product when [category] is null.
  void openProducts(BuildContext context, {String? category}) {
    _push<void>(context, ProductListScreen(nav: this, category: category));
  }

  void openSearch(BuildContext context, {String initialQuery = ''}) {
    _push<void>(context, SearchScreen(nav: this, initialQuery: initialQuery));
  }

  void openCart(BuildContext context) {
    _push<void>(context, CartScreen(nav: this));
  }

  /// Checkout for the items of one shop in the cart.
  void openPickupTime(BuildContext context, String shopId) {
    _push<void>(context, PickupTimeScreen(nav: this, shopId: shopId));
  }

  /// Replaces the checkout screen, so Back does not return to it.
  void showOrderConfirmed(BuildContext context, ShopOrder order) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (context) => OrderConfirmedScreen(nav: this, order: order),
      ),
    );
  }

  /// From the confirmation screen: closes the checkout screens, shows the
  /// Orders tab and opens the new order on top of it.
  void trackNewOrder(BuildContext context, String orderId) {
    final navigator = Navigator.of(context);
    navigator.popUntil((route) => route.isFirst);
    onSwitchTab(ordersTab);
    navigator.push(
      MaterialPageRoute<void>(
        builder: (context) => TrackOrderScreen(nav: this, orderId: orderId),
      ),
    );
  }

  void openOrder(BuildContext context, String orderId) {
    _push<void>(context, TrackOrderScreen(nav: this, orderId: orderId));
  }

  void openReviews(BuildContext context, String shopId) {
    _push<void>(context, ReviewsScreen(nav: this, shopId: shopId));
  }

  void openNotifications(BuildContext context) {
    _push<void>(context, NotificationsScreen(nav: this));
  }
}
