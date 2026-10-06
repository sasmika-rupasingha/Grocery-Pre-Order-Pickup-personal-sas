import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/customer_theme.dart';
import '../../models/app_user.dart';
import '../../models/shop_order.dart';
import '../../services/app_session.dart';
import '../../services/customer_store.dart';
import '../../services/market_repository.dart';
import 'customer_actions.dart';
import 'customer_nav.dart';
import 'favourites_screen.dart';
import 'home_screen.dart';
import 'orders_screen.dart';
import 'profile_screen.dart';

/// Home of the customer side: the four tabs, the bottom navigation and the
/// cart button.
///
/// Open this screen after a customer logs in. It owns the live data
/// ([CustomerStore]) and the actions ([CustomerActions]) and hands them to
/// every screen through [CustomerNav].
class CustomerShell extends StatefulWidget {
  const CustomerShell({
    super.key,
    required this.repository,
    required this.session,
    required this.user,
  });

  final MarketRepository repository;
  final AppSession session;
  final AppUser user;

  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> {
  late final CustomerStore _store;
  late final CustomerNav _nav;
  StreamSubscription<ShopOrder>? _statusSub;

  int _index = CustomerNav.homeTab;

  @override
  void initState() {
    super.initState();
    _store = CustomerStore(repository: widget.repository, user: widget.user);
    _nav = CustomerNav(
      store: _store,
      actions: CustomerActions(_store),
      session: widget.session,
      onSwitchTab: (tab) {
        if (mounted) setState(() => _index = tab);
      },
    );
    _statusSub = _store.statusChanges.listen(_announceStatus);
  }

  @override
  void dispose() {
    _statusSub?.cancel();
    _store.dispose();
    super.dispose();
  }

  /// FR-07: tells the customer right away when a shop accepts, finishes or
  /// rejects their order while the app is open, on whichever screen they
  /// are.
  void _announceStatus(ShopOrder order) {
    if (!mounted) return;
    final shop = _store.shopName(order.shopId, fallback: order.shopName);
    final String message;
    switch (order.status) {
      case OrderStatus.preparing:
        message = '$shop accepted order #${order.orderNumber} and is '
            'preparing it.';
      case OrderStatus.ready:
        message = 'Order #${order.orderNumber} is ready for pickup at $shop.';
      case OrderStatus.completed:
        message = 'Order #${order.orderNumber} collected. Thank you!';
      case OrderStatus.cancelled:
        // The customer's own cancellation already showed its message.
        if (order.cancelReason == 'Cancelled by the customer') return;
        message = '$shop could not accept order #${order.orderNumber}.';
      case OrderStatus.newOrder:
        return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 6),
          backgroundColor: order.status == OrderStatus.cancelled
              ? CColors.dangerDark
              : CColors.deepGreen,
          content: Text(message),
          action: SnackBarAction(
            label: 'View',
            textColor: Colors.white,
            onPressed: () {
              if (mounted) _nav.openOrder(context, order.id);
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // IndexedStack keeps each tab alive, so scroll position and typed
      // text are still there when the customer comes back to a tab.
      body: IndexedStack(
        index: _index,
        children: [
          HomeScreen(nav: _nav),
          OrdersScreen(nav: _nav),
          FavouritesScreen(nav: _nav),
          ProfileScreen(nav: _nav),
        ],
      ),
      bottomNavigationBar: ListenableBuilder(
        listenable: _store,
        builder: (context, child) => _BottomBar(
          index: _index,
          activeOrders: _store.activeOrders.length,
          cartCount: _store.cartCount,
          onChanged: (index) => setState(() => _index = index),
          onCart: () => _nav.openCart(context),
        ),
      ),
    );
  }
}

/// Bottom bar from the Home screen in the Figma file: tab icons on the left
/// and the round green cart button on the right. An Orders tab was added so
/// order status is always one tap away.
class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.index,
    required this.activeOrders,
    required this.cartCount,
    required this.onChanged,
    required this.onCart,
  });

  final int index;
  final int activeOrders;
  final int cartCount;
  final ValueChanged<int> onChanged;
  final VoidCallback onCart;

  @override
  Widget build(BuildContext context) {
    Widget tab(int value, IconData icon, IconData selectedIcon, String label,
        {int badge = 0}) {
      final selected = value == index;
      final color = selected ? CColors.primaryDark : CColors.textGrey;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          label: badge > 0 ? '$label, $badge active' : label,
          excludeSemantics: true,
          child: InkResponse(
            onTap: () => onChanged(value),
            radius: 36,
            child: SizedBox(
              height: 60,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Badge(
                    isLabelVisible: badge > 0,
                    label: Text('$badge'),
                    backgroundColor: CColors.danger,
                    child: Icon(
                      selected ? selectedIcon : icon,
                      size: 24,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CText.poppins(
                      10,
                      selected ? FontWeight.w600 : FontWeight.w500,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Material(
      color: CColors.surface,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 12, 4),
          child: Row(
            children: [
              tab(CustomerNav.homeTab, Icons.home_outlined, Icons.home, 'Home'),
              tab(
                CustomerNav.ordersTab,
                Icons.receipt_long_outlined,
                Icons.receipt_long,
                'Orders',
                badge: activeOrders,
              ),
              tab(
                CustomerNav.favouritesTab,
                Icons.favorite_border,
                Icons.favorite,
                'Favourites',
              ),
              tab(
                CustomerNav.profileTab,
                Icons.person_outline,
                Icons.person,
                'Profile',
              ),
              const SizedBox(width: 8),
              CartButton(count: cartCount, onPressed: onCart),
            ],
          ),
        ),
      ),
    );
  }
}

/// Round green cart button with the number of products in the cart
/// (usability issue 03: the cart count updates after every change).
class CartButton extends StatelessWidget {
  const CartButton({
    super.key,
    required this.count,
    required this.onPressed,
    this.size = 52,
  });

  final int count;
  final VoidCallback onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: count == 0
          ? 'Cart'
          : (count == 1 ? 'Cart, 1 product' : 'Cart, $count products'),
      child: Badge(
        isLabelVisible: count > 0,
        label: Text('$count'),
        backgroundColor: CColors.danger,
        offset: const Offset(-2, 2),
        child: Material(
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          color: Colors.transparent,
          child: Ink(
            width: size,
            height: size,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: CColors.buttonGradient,
            ),
            child: InkWell(
              onTap: onPressed,
              child: Icon(
                Icons.shopping_bag_outlined,
                size: size * 0.46,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
