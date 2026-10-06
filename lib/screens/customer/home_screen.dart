import 'package:flutter/material.dart';

import '../../core/customer_theme.dart';
import '../../core/formatters.dart';
import '../../models/shop_order.dart';
import '../auth/auth_widgets.dart';
import '../auth/welcome_screen.dart' show DemoModeNote;
import 'customer_nav.dart';
import 'widgets/common.dart';
import 'widgets/product_card.dart';

/// Customer Home.
///
/// Requirements covered:
///   FR-01  search for grocery products (the search bar)
///   FR-02  every product card shows its availability
///   FR-03  add to cart straight from a card
///   FR-07  the banner for an order that is on its way or ready
///   NFR-01 simple layout: search, shops, categories, products
///
/// Follows the Home screen in the Figma file. "Shops near you" was added
/// because the app serves many shops, and each product names its shop.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.nav});

  final CustomerNav nav;

  static const int _maxFeatured = 10;

  @override
  Widget build(BuildContext context) {
    final store = nav.store;

    return Scaffold(
      backgroundColor: CColors.background,
      body: SafeArea(
        bottom: false,
        child: ListenableBuilder(
          listenable: store,
          builder: (context, child) {
            final loading = store.catalog == null || store.shops == null;
            final failed = store.catalogError != null && store.catalog == null;
            final shops = store.activeShops;
            final categories = store.categories;
            final featured = store.featuredProducts;
            final active = store.activeOrders;

            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: _Header(nav: nav)),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                    child: _SearchBar(onTap: () => nav.openSearch(context)),
                  ),
                ),
                if (store.isDemo)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: DemoModeNote(),
                    ),
                  ),
                if (active.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: _ActiveOrderBanner(
                        nav: nav,
                        order: active.first,
                        others: active.length - 1,
                      ),
                    ),
                  ),
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: _PromoBanner(),
                  ),
                ),
                if (failed)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      icon: Icons.cloud_off_outlined,
                      title: 'Could not load the shops',
                      message: 'Check your internet connection. The list '
                          'refreshes by itself when you are back online.',
                    ),
                  )
                else if (loading)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: LoadingView(),
                  )
                else if (shops.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      icon: Icons.storefront_outlined,
                      title: 'No shops yet',
                      message: 'Products appear here as soon as a shop '
                          'owner adds them.',
                    ),
                  )
                else ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 4, 0),
                      child: SectionTitle(
                        'Shops near you',
                        linkLabel: 'See all',
                        onLinkTap: () => nav.openShops(context),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 132,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: shops.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(width: 12),
                        itemBuilder: (context, index) {
                          final shop = shops[index];
                          return ShopCard(
                            shop: shop,
                            store: store,
                            width: 250,
                            onTap: () => nav.openShop(context, shop.id),
                          );
                        },
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 4, 0),
                      child: SectionTitle(
                        'Categories',
                        linkLabel: 'All products',
                        onLinkTap: () => nav.openProducts(context),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 92,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: categories.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(width: 14),
                        itemBuilder: (context, index) {
                          final category = categories[index];
                          return _CategoryChip(
                            category: category,
                            onTap: () => nav.openProducts(
                              context,
                              category: category,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
                      child: SectionTitle(
                        'Featured products',
                        linkLabel: 'See all',
                        onLinkTap: () => nav.openProducts(context),
                      ),
                    ),
                  ),
                  if (featured.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Everything is out of stock right now. Please '
                          'check again soon.',
                          textAlign: TextAlign.center,
                          style: CText.bodyGrey,
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      sliver: ProductSliverGrid(
                        products: featured.take(_maxFeatured).toList(),
                        store: store,
                        actions: nav.actions,
                        onOpenProduct: (product) =>
                            nav.openProduct(context, product),
                      ),
                    ),
                ],
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.nav});

  final CustomerNav nav;

  @override
  Widget build(BuildContext context) {
    final store = nav.store;
    final unread = store.unreadNotificationCount;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 4, 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hi, ${store.user.firstName}',
                  style: CText.poppins(20, FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  'Pre-order now, pick up without the queue',
                  style: CText.caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip:
                unread == 0 ? 'Notifications' : 'Notifications, $unread unread',
            onPressed: () => nav.openNotifications(context),
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text(unread > 9 ? '9+' : '$unread'),
              backgroundColor: CColors.danger,
              child: const Icon(
                Icons.notifications_none,
                size: 26,
                color: CColors.text,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The grey "Search keywords.." bar. Tapping it opens the Search screen.
class _SearchBar extends StatelessWidget {
  const _SearchBar({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Search products and shops',
      excludeSemantics: true,
      child: Material(
        color: CColors.surface,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 50,
            child: Row(
              children: [
                const SizedBox(width: 16),
                const Icon(Icons.search, color: CColors.textGrey),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Search keywords..',
                    style: CText.field.copyWith(color: CColors.textGrey),
                  ),
                ),
                const Icon(Icons.tune, size: 20, color: CColors.textGrey),
                const SizedBox(width: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Photo banner from the Figma file. The "20% off" text was replaced with
/// what the app really offers.
class _PromoBanner extends StatelessWidget {
  const _PromoBanner();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        height: 170,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const AuthPhoto(
              asset: 'assets/images/home_banner.jpg',
              fallbackIcon: Icons.local_grocery_store_outlined,
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [Color(0xB3000000), Color(0x00000000)],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Text(
                  'Order ahead,\ncollect when it suits you',
                  style: CText.poppins(
                    18,
                    FontWeight.w600,
                    color: Colors.white,
                    height: 1.35,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shows the order that needs the customer's attention most, so its status
/// is visible without opening Orders (FR-07, NFR-02).
class _ActiveOrderBanner extends StatelessWidget {
  const _ActiveOrderBanner({
    required this.nav,
    required this.order,
    required this.others,
  });

  final CustomerNav nav;
  final ShopOrder order;

  /// How many more orders are active besides this one.
  final int others;

  @override
  Widget build(BuildContext context) {
    final look = CStatus.of(order.status);
    final ready = order.status == OrderStatus.ready;
    final shop = nav.store.shopName(order.shopId, fallback: order.shopName);

    return Material(
      color: ready ? CColors.deepGreen : CColors.surface,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => nav.openOrder(context, order.id),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: ready ? const Color(0x33FFFFFF) : look.background,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  look.icon,
                  size: 20,
                  color: ready ? Colors.white : look.foreground,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ready
                          ? 'Order #${order.orderNumber} is ready for pickup'
                          : 'Order #${order.orderNumber}: '
                              '${look.label.toLowerCase()}',
                      style: CText.poppins(
                        13,
                        FontWeight.w600,
                        color: ready ? Colors.white : CColors.text,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '$shop · Pickup ${formatPickupSlot(order.pickupTime)}'
                      '${others > 0 ? ' · +$others more' : ''}',
                      style: CText.poppins(
                        11,
                        FontWeight.w500,
                        color:
                            ready ? const Color(0xE6FFFFFF) : CColors.textGrey,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: ready ? Colors.white : CColors.textGrey,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.category, required this.onTap});

  final String category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: category,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 68,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: CColors.pastelFor(category),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  categoryIcon(category),
                  size: 24,
                  color: CColors.textSoft,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                category,
                style: CText.tiny,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
