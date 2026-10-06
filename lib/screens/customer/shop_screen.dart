import 'package:flutter/material.dart';

import '../../core/customer_theme.dart';
import '../../models/shop_profile.dart';
import '../../services/customer_store.dart';
import 'customer_nav.dart';
import 'customer_shell.dart' show CartButton;
import 'widgets/common.dart';
import 'widgets/filter_chips.dart';
import 'widgets/product_card.dart';

/// One shop's page: its address, opening hours, phone, rating and its own
/// products (FR-01, FR-02).
class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key, required this.nav, required this.shopId});

  final CustomerNav nav;
  final String shopId;

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  /// Category filter. Null means "All".
  String? _category;

  CustomerNav get _nav => widget.nav;
  CustomerStore get _store => widget.nav.store;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, child) {
        final shop = _store.shopById(widget.shopId);
        final all = _store.productsOfShop(widget.shopId);
        final categories = <String>{
          for (final product in all) product.category,
        }.toList();
        final chosen = categories.contains(_category) ? _category : null;
        final products = chosen == null
            ? all
            : all.where((product) => product.category == chosen).toList();

        return Scaffold(
          backgroundColor: CColors.background,
          appBar: CAppBar(title: shop?.name ?? 'Shop'),
          floatingActionButton: _store.cartCount == 0
              ? null
              : CartButton(
                  count: _store.cartCount,
                  onPressed: () => _nav.openCart(context),
                ),
          body: shop == null
              ? (_store.shops == null
                  ? const LoadingView()
                  : const EmptyState(
                      icon: Icons.storefront_outlined,
                      title: 'Shop not found',
                      message: 'This shop is no longer on the app.',
                    ))
              : CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: _ShopHeader(nav: _nav, shop: shop),
                      ),
                    ),
                    if (categories.length > 1)
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: 40,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            children: [
                              CFilterChip(
                                label: 'All (${all.length})',
                                selected: chosen == null,
                                onTap: () => setState(() => _category = null),
                              ),
                              for (final category in categories) ...[
                                const SizedBox(width: 8),
                                CFilterChip(
                                  label: category,
                                  selected: chosen == category,
                                  onTap: () =>
                                      setState(() => _category = category),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    if (all.isEmpty)
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: EmptyState(
                          icon: Icons.inventory_2_outlined,
                          title: 'No products yet',
                          message: 'This shop has not added any products '
                              'for pre-order yet.',
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                        sliver: ProductSliverGrid(
                          products: products,
                          store: _store,
                          actions: _nav.actions,
                          showShop: false,
                          onOpenProduct: (product) =>
                              _nav.openProduct(context, product),
                        ),
                      ),
                  ],
                ),
        );
      },
    );
  }
}

class _ShopHeader extends StatelessWidget {
  const _ShopHeader({required this.nav, required this.shop});

  final CustomerNav nav;
  final ShopProfile shop;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final open = shop.isOpenAt(now);
    final rating = nav.store.ratingOf(shop.id);

    Widget line(IconData icon, String text) {
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: CColors.textGrey),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: CText.body)),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: CDecor.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ShopAvatar(name: shop.name, size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(shop.name, style: CText.poppins(18, FontWeight.w700)),
                    Row(
                      children: [
                        Icon(
                          Icons.circle,
                          size: 8,
                          color: open ? CColors.primary : CColors.danger,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            shop.openStatusLabel(now),
                            style: CText.poppins(
                              12,
                              FontWeight.w600,
                              color:
                                  open ? CColors.deepGreen : CColors.dangerDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          line(
            Icons.location_on_outlined,
            shop.address.isEmpty
                ? 'Address not added yet'
                : (shop.addressNote.isEmpty
                    ? shop.address
                    : '${shop.address}\n${shop.addressNote}'),
          ),
          line(
            Icons.schedule,
            'Mon to Sat  ${shop.weekdayHoursLabel}\n'
            'Sunday  ${shop.sundayHoursLabel}',
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SoftButton(
                  height: 44,
                  icon: Icons.star_rounded,
                  color: CColors.text,
                  label: rating.isEmpty
                      ? 'No reviews yet'
                      : '${rating.averageLabel} · ${rating.countLabel}',
                  onPressed: () => nav.openReviews(context, shop.id),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SoftButton(
                  height: 44,
                  icon: Icons.call_outlined,
                  label: 'Call shop',
                  onPressed: () => nav.actions.callShop(context, shop),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
