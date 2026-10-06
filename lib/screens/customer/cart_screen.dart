import 'package:flutter/material.dart';

import '../../core/customer_theme.dart';
import '../../core/formatters.dart';
import '../../models/cart_line.dart';
import '../../services/customer_store.dart';
import 'customer_nav.dart';
import 'widgets/common.dart';
import 'widgets/product_card.dart';

/// Shopping Cart (FR-03).
///
/// Follows the Figma cart: item rows with a quantity control, swipe left to
/// delete, then the totals and "Checkout". Two things changed to fit a
/// pickup app with many shops: the cart is grouped by shop, because each
/// shop prepares its own order for its own pickup time, and the "Shipping
/// charges" line is gone, because nothing is delivered.
class CartScreen extends StatelessWidget {
  const CartScreen({super.key, required this.nav});

  final CustomerNav nav;

  @override
  Widget build(BuildContext context) {
    final store = nav.store;

    return Scaffold(
      backgroundColor: CColors.background,
      appBar: const CAppBar(title: 'Shopping Cart'),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, child) {
          if (!store.cartLoaded || store.catalog == null) {
            return const LoadingView();
          }
          final groups = store.cartByShop;
          if (groups.isEmpty) {
            return EmptyState(
              icon: Icons.shopping_bag_outlined,
              title: 'Your cart is empty',
              message: 'Add products from any shop. You choose a pickup '
                  'time when you check out.',
              actionLabel: 'Start shopping',
              onAction: () => nav.backToTab(context, CustomerNav.homeTab),
            );
          }

          final shopIds = groups.keys.toList()
            ..sort(
              (a, b) => store
                  .shopName(a)
                  .toLowerCase()
                  .compareTo(store.shopName(b).toLowerCase()),
            );

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (shopIds.length > 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.info_outline,
                        size: 16,
                        color: CColors.textGrey,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Your cart has items from ${shopIds.length} '
                          'shops. Each shop is a separate order with its '
                          'own pickup time.',
                          style: CText.caption,
                        ),
                      ),
                    ],
                  ),
                ),
              for (final shopId in shopIds)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: _ShopGroup(
                    nav: nav,
                    shopId: shopId,
                    lines: groups[shopId]!,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// The items of one shop with their subtotal and checkout button.
class _ShopGroup extends StatelessWidget {
  const _ShopGroup({
    required this.nav,
    required this.shopId,
    required this.lines,
  });

  final CustomerNav nav;
  final String shopId;
  final List<CartLine> lines;

  @override
  Widget build(BuildContext context) {
    final store = nav.store;
    final shop = store.shopById(shopId);
    final now = DateTime.now();
    final total = lines.fold<double>(0, (sum, line) => sum + line.lineTotal);
    final blocked = lines.any((line) => !line.canOrder);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: shop == null ? null : () => nav.openShop(context, shopId),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                ShopAvatar(name: store.shopName(shopId), size: 36),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        store.shopName(shopId),
                        style: CText.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        shop == null
                            ? 'Shop details unavailable'
                            : '${shop.openStatusLabel(now)}'
                                '${shop.address.isEmpty ? '' : ' · ${shop.address}'}',
                        style: CText.caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: CColors.textGrey),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _CartRow(nav: nav, line: line),
          ),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: CDecor.card(radius: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SummaryRow(label: 'Subtotal', value: formatRs(total)),
              const SummaryRow(label: 'Pickup at the shop', value: 'Free'),
              const Divider(color: CColors.line),
              SummaryRow(label: 'Total', value: formatRs(total), strong: true),
              const SizedBox(height: 10),
              if (blocked)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Fix or remove the items marked in red before checking '
                    'out.',
                    style: CText.caption.copyWith(color: CColors.dangerDark),
                  ),
                ),
              GradientButton(
                label: 'Checkout',
                icon: Icons.arrow_forward,
                onPressed: blocked || shop == null
                    ? null
                    : () => nav.openPickupTime(context, shopId),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One item: swipe left to delete it (the red panel from the Figma file),
/// or use the quantity control.
class _CartRow extends StatelessWidget {
  const _CartRow({required this.nav, required this.line});

  final CustomerNav nav;
  final CartLine line;

  @override
  Widget build(BuildContext context) {
    final product = line.product;
    final problem = line.problem;
    final CustomerStore store = nav.store;

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Dismissible(
        key: ValueKey('cart_${product.id}'),
        direction: DismissDirection.endToStart,
        background: Container(
          color: CColors.danger,
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: const Icon(Icons.delete_outline, color: Colors.white),
        ),
        onDismissed: (_) => nav.actions.removeFromCart(context, product),
        child: Material(
          color: CColors.surface,
          child: InkWell(
            onTap: () => nav.openProduct(context, product),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
              child: Row(
                children: [
                  ProductPhoto(
                    imageUrl: product.imageUrl,
                    seed: product.id,
                    category: product.category,
                    size: 56,
                    dimmed: !line.canOrder,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          priceLabel(product),
                          style: CText.price,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          product.name,
                          style: CText.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (problem != null)
                          Text(
                            problem,
                            style: CText.poppins(
                              11,
                              FontWeight.w600,
                              color: CColors.dangerDark,
                            ),
                          )
                        else
                          Text(
                            product.isLowStock
                                ? 'Only ${product.stock} left'
                                : 'In stock',
                            style: CText.poppins(
                              11,
                              FontWeight.w500,
                              color: product.isLowStock
                                  ? CColors.amberText
                                  : CColors.textGrey,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (product.isAvailable && product.stock > 0)
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: Text(
                            formatRs(line.lineTotal),
                            style: CText.poppins(13, FontWeight.w600),
                          ),
                        ),
                        QtyStepper(
                          quantity: line.quantity,
                          max: product.stock,
                          onChanged: (quantity) {
                            // Above the stock, the only useful step is down.
                            final capped = quantity > product.stock
                                ? product.stock
                                : quantity;
                            if (capped <= 0) {
                              nav.actions.removeFromCart(context, product);
                            } else {
                              store.setCartQuantity(product, capped);
                            }
                          },
                        ),
                      ],
                    )
                  else
                    IconButton(
                      tooltip: 'Remove from cart',
                      onPressed: () =>
                          nav.actions.removeFromCart(context, product),
                      icon: const Icon(
                        Icons.delete_outline,
                        color: CColors.dangerDark,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
