import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/app_notification.dart';
import '../../models/app_user.dart';
import '../../models/cart_line.dart';
import '../../models/product.dart';
import '../../models/review.dart';
import '../../models/shop_order.dart';
import '../../models/shop_profile.dart';
import '../../services/customer_store.dart';
import '../../services/market_repository.dart';
import '../shop_owner/widgets/dialogs.dart';

/// Every change a customer can make, in one place.
///
/// Like ShopActions on the shop owner side, each action follows the same
/// steps: ask for confirmation when a mistake would be costly, show a
/// spinner while saving, then show a message saying what happened (NFR-02).
/// Because all screens call these same methods, "Add to cart" behaves the
/// same on Home, a shop page, search results and Product Details.
class CustomerActions {
  CustomerActions(this.store);

  final CustomerStore store;

  static const Duration _writeTimeout = Duration(seconds: 8);

  /// Runs one save. Returns true when it was saved (or queued offline).
  Future<bool> _run(
    BuildContext context, {
    required String busyId,
    required Future<void> Function() task,
    required String failure,
    String? success,
  }) async {
    if (store.isBusy(busyId)) return false;
    final messenger = ScaffoldMessenger.of(context);

    store.setBusy(busyId, true);
    try {
      await task().timeout(_writeTimeout);
      if (success != null) showAppMessage(messenger, success);
      return true;
    } on TimeoutException {
      showAppMessage(
        messenger,
        'No connection. The change will sync when you are back online.',
      );
      return true;
    } catch (error) {
      debugPrint('Action "$busyId" failed: $error');
      showAppMessage(messenger, failure, isError: true);
      return false;
    } finally {
      store.setBusy(busyId, false);
    }
  }

  // ------------------------------------------------------------------- cart

  /// FR-03: puts [quantity] more of a product in the cart and says so
  /// (usability issue 03: clear feedback after "Add to cart").
  void addToCart(BuildContext context, Product product, {int quantity = 1}) {
    final messenger = ScaffoldMessenger.of(context);
    if (product.isOutOfStock || !product.isAvailable) {
      showAppMessage(
        messenger,
        '${product.name} is out of stock at the moment.',
        isError: true,
      );
      return;
    }

    final inCart = store.quantityInCart(product.id);
    final wanted = inCart + quantity;
    final allowed = wanted > product.stock ? product.stock : wanted;
    if (allowed == inCart) {
      showAppMessage(
        messenger,
        'You already have all ${product.stock} in stock in your cart.',
      );
      return;
    }
    unawaited(store.setCartQuantity(product, allowed));

    final shop = store.shopName(product.shopId);
    final added = allowed - inCart;
    showAppMessage(
      messenger,
      wanted > allowed
          ? 'Only ${product.stock} in stock. $added added to your cart.'
          : inCart == 0
              ? '${product.name} added to your cart from $shop.'
              : '${product.name}: $allowed in your cart.',
    );
  }

  /// The plus and minus buttons. Going below 1 removes the product.
  void changeQuantity(BuildContext context, Product product, int quantity) {
    if (quantity <= 0) {
      removeFromCart(context, product);
      return;
    }
    if (quantity > product.stock) {
      showAppMessage(
        ScaffoldMessenger.of(context),
        'Only ${product.stock} of ${product.name} in stock.',
      );
      return;
    }
    unawaited(store.setCartQuantity(product, quantity));
  }

  /// Removes a product from the cart and offers to undo it.
  void removeFromCart(BuildContext context, Product product) {
    final before = store.quantityInCart(product.id);
    if (before == 0) return;
    unawaited(store.removeFromCart(product.id));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${product.name} removed from your cart.'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => store.setCartQuantity(product, before),
          ),
        ),
      );
  }

  void toggleFavourite(BuildContext context, Product product) {
    final added = store.toggleFavourite(product);
    showAppMessage(
      ScaffoldMessenger.of(context),
      added
          ? '${product.name} saved to your favourites.'
          : '${product.name} removed from your favourites.',
    );
  }

  // ----------------------------------------------------------------- orders

  /// FR-03, FR-04: places the pre-order for one shop. Returns the new order,
  /// or null when it could not be placed (the reason is shown).
  Future<ShopOrder?> placeOrder(
    BuildContext context, {
    required ShopProfile shop,
    required List<CartLine> lines,
    required DateTime pickupTime,
    required String paymentMethod,
  }) async {
    const busyId = 'checkout';
    if (store.isBusy(busyId)) return null;
    final messenger = ScaffoldMessenger.of(context);

    store.setBusy(busyId, true);
    try {
      final order = await store.repository.placeOrder(
        customer: store.user,
        shop: shop,
        quantities: {
          for (final line in lines) line.product.id: line.quantity,
        },
        pickupTime: pickupTime,
        paymentMethod: paymentMethod,
      );
      await store.removeManyFromCart(lines.map((line) => line.product.id));
      return order;
    } on OrderFailure catch (failure) {
      showAppMessage(messenger, failure.message, isError: true);
      return null;
    } catch (error) {
      debugPrint('placeOrder failed: $error');
      showAppMessage(
        messenger,
        'Could not place the order. Please try again.',
        isError: true,
      );
      return null;
    } finally {
      store.setBusy(busyId, false);
    }
  }

  /// Cancels an order the shop has not accepted yet. Returns true when it
  /// was cancelled.
  Future<bool> cancelOrder(BuildContext context, ShopOrder order) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Cancel order #${order.orderNumber}?',
      message: 'The shop will stop preparing this order and the items go '
          'back on the shelf. This cannot be undone.',
      confirmLabel: 'Cancel Order',
      cancelLabel: 'Keep Order',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return false;
    if (store.isBusy(order.id)) return false;
    final messenger = ScaffoldMessenger.of(context);

    store.setBusy(order.id, true);
    try {
      await store.repository.cancelOrder(
        order,
        reason: 'Cancelled by the customer',
      );
      showAppMessage(messenger, 'Order #${order.orderNumber} cancelled.');
      return true;
    } on OrderFailure catch (failure) {
      showAppMessage(messenger, failure.message, isError: true);
      return false;
    } catch (error) {
      debugPrint('cancelOrder failed: $error');
      showAppMessage(
        messenger,
        'Could not cancel the order. Please try again.',
        isError: true,
      );
      return false;
    } finally {
      store.setBusy(order.id, false);
    }
  }

  /// Opens the phone dialler with the shop's number. If that is not
  /// possible the number is copied instead.
  Future<void> callShop(BuildContext context, ShopProfile? shop) async {
    final messenger = ScaffoldMessenger.of(context);
    final phone = shop == null
        ? ''
        : (shop.mobile.trim().isNotEmpty ? shop.mobile : shop.phone).trim();
    if (phone.isEmpty) {
      showAppMessage(messenger, 'This shop has not added a phone number yet.');
      return;
    }
    final digits = phone.replaceAll(RegExp(r'[^0-9+]'), '');

    var opened = false;
    try {
      opened = await launchUrl(Uri(scheme: 'tel', path: digits));
    } catch (error) {
      debugPrint('Could not open the dialler: $error');
    }
    if (!opened) {
      await Clipboard.setData(ClipboardData(text: phone));
      showAppMessage(messenger, 'Number copied: $phone');
    }
  }

  // ---------------------------------------------------------------- reviews

  /// Posts a new review or saves changes to one. Returns true when saved.
  Future<bool> saveReview(BuildContext context, Review review) {
    return _run(
      context,
      busyId: 'review',
      task: () => store.repository.saveReview(review),
      success: review.id.isEmpty
          ? 'Thank you. Your review was posted.'
          : 'Your review was updated.',
      failure: 'Could not save your review. Try again.',
    );
  }

  /// Deletes the customer's own review after confirmation.
  Future<bool> deleteReview(BuildContext context, Review review) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete your review?',
      message: 'Your rating and comment will be removed from this shop.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return false;
    return _run(
      context,
      busyId: review.id,
      task: () => store.repository.deleteReview(review),
      success: 'Your review was deleted.',
      failure: 'Could not delete your review. Try again.',
    );
  }

  // ---------------------------------------------------------- notifications

  /// Marks one notification read. No message: the dot disappearing is the
  /// feedback.
  Future<void> markRead(AppNotification notification) async {
    if (notification.isRead) return;
    try {
      await store.repository
          .setNotificationRead(notification, true)
          .timeout(_writeTimeout);
    } catch (error) {
      debugPrint('markRead failed: $error');
    }
  }

  Future<void> markAllRead(BuildContext context) async {
    final unread = (store.notifications ?? const <AppNotification>[])
        .where((note) => !note.isRead)
        .toList();
    if (unread.isEmpty) return;
    await _run(
      context,
      busyId: 'notifications',
      task: () => store.repository.markAllNotificationsRead(unread),
      success: 'All notifications marked as read.',
      failure: 'Could not update your notifications. Try again.',
    );
  }

  Future<void> deleteNotification(
    BuildContext context,
    AppNotification notification,
  ) async {
    await _run(
      context,
      busyId: notification.id,
      task: () => store.repository.deleteNotification(notification),
      success: 'Notification deleted.',
      failure: 'Could not delete the notification. Try again.',
    );
  }

  // ---------------------------------------------------------------- profile

  /// Saves the customer's name, phone number and photo.
  Future<bool> saveProfile(BuildContext context, AppUser user) {
    return _run(
      context,
      busyId: 'profile',
      task: () => store.repository.saveProfile(user),
      success: 'Your details were saved.',
      failure: 'Could not save your details. Try again.',
    );
  }
}
