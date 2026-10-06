import 'package:flutter/material.dart';

import '../../core/customer_theme.dart';
import '../../core/formatters.dart';
import '../../models/product.dart';
import '../../models/shop_profile.dart';
import '../../services/customer_store.dart';
import 'customer_nav.dart';
import 'widgets/common.dart';
import 'widgets/product_card.dart';

/// Product Details (FR-02, FR-03).
///
/// Follows the Figma screen: large photo on the pale green circle, price,
/// name, quantity and "Add to cart". The long description was replaced by
/// what the shop owner really enters: stock, category, unit and code, plus
/// which shop sells it and other shops selling the same item.
class ProductDetailsScreen extends StatefulWidget {
  const ProductDetailsScreen({
    super.key,
    required this.nav,
    required this.productId,
  });

  final CustomerNav nav;
  final String productId;

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  /// How many the "Add to cart" button adds.
  int _quantity = 1;

  CustomerNav get _nav => widget.nav;
  CustomerStore get _store => widget.nav.store;

  /// The same item sold by other shops, cheapest first.
  List<Product> _elsewhere(Product product) {
    final name = product.name.trim().toLowerCase();
    return _store.products
        .where(
          (other) =>
              other.id != product.id &&
              other.shopId != product.shopId &&
              other.name.trim().toLowerCase() == name,
        )
        .toList()
      ..sort((a, b) => a.price.compareTo(b.price));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, child) {
        final product = _store.productById(widget.productId);
        if (product == null || !product.isAvailable) {
          return Scaffold(
            backgroundColor: CColors.background,
            appBar: const CAppBar(title: 'Product'),
            body: _store.catalog == null
                ? const LoadingView()
                : const EmptyState(
                    icon: Icons.remove_shopping_cart_outlined,
                    title: 'No longer available',
                    message: 'The shop has stopped selling this product.',
                  ),
          );
        }

        final shop = _store.shopById(product.shopId);
        final inCart = _store.quantityInCart(product.id);
        final canAdd = product.stock - inCart;
        final quantity =
            _quantity > canAdd ? (canAdd < 1 ? 1 : canAdd) : _quantity;
        final favourite = _store.isFavourite(product.id);
        final elsewhere = _elsewhere(product);

        return Scaffold(
          backgroundColor: CColors.background,
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                expandedHeight: 300,
                backgroundColor: CColors.tintSoft,
                surfaceTintColor: Colors.transparent,
                actions: [
                  IconButton(
                    tooltip: favourite
                        ? 'Remove from favourites'
                        : 'Save to favourites',
                    onPressed: () =>
                        _nav.actions.toggleFavourite(context, product),
                    icon: Icon(
                      favourite ? Icons.favorite : Icons.favorite_border,
                      color: favourite ? CColors.danger : CColors.text,
                    ),
                  ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: SafeArea(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 24),
                        child: ProductPhoto(
                          imageUrl: product.imageUrl,
                          seed: product.id,
                          category: product.category,
                          size: 210,
                          dimmed: product.isOutOfStock,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        priceLabel(product),
                        style: CText.poppins(
                          18,
                          FontWeight.w600,
                          color: CColors.primaryDark,
                        ),
                      ),
                      Text(
                        product.name,
                        style: CText.poppins(20, FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          StockBadge(product: product),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              product.isOutOfStock
                                  ? 'The shop will restock soon'
                                  : '${product.stock} on the shelf right now',
                              style: CText.caption,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text('Sold by', style: CText.caption),
                      const SizedBox(height: 6),
                      _SoldBy(nav: _nav, shopId: product.shopId, shop: shop),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: CDecor.card(radius: 8),
                        child: Column(
                          children: [
                            SummaryRow(
                              label: 'Category',
                              value: product.category.isEmpty
                                  ? 'Grocery'
                                  : product.category,
                            ),
                            if (product.unit.isNotEmpty)
                              SummaryRow(
                                label: 'Sold per',
                                value: product.unit,
                              ),
                            if (product.code.isNotEmpty)
                              SummaryRow(
                                label: 'Product code',
                                value: product.code,
                              ),
                            SummaryRow(
                              label: 'Pickup',
                              value: shop == null
                                  ? 'At the shop'
                                  : 'At the shop, ${shop.openStatusLabel(DateTime.now()).toLowerCase()}',
                            ),
                          ],
                        ),
                      ),
                      if (elsewhere.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Text('Also sold by', style: CText.section),
                        const SizedBox(height: 8),
                        for (final other in elsewhere.take(3))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _OtherShopRow(
                              nav: _nav,
                              product: other,
                              cheaper: other.price < product.price,
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: Material(
            color: CColors.surface,
            elevation: 8,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (inCart > 0)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.check_circle,
                              size: 16,
                              color: CColors.primaryDark,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '$inCart already in your cart',
                                style: CText.caption
                                    .copyWith(color: CColors.deepGreen),
                              ),
                            ),
                            TextButton(
                              onPressed: () => _nav.openCart(context),
                              child: Text('View cart', style: CText.link),
                            ),
                          ],
                        ),
                      ),
                    if (product.isOutOfStock)
                      const GradientButton(
                        label: 'Out of stock',
                        onPressed: null,
                      )
                    else if (canAdd <= 0)
                      GradientButton(
                        label: 'All ${product.stock} are in your cart',
                        icon: Icons.shopping_bag_outlined,
                        onPressed: () => _nav.openCart(context),
                      )
                    else
                      Row(
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              color: CColors.background,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: QtyStepper(
                              large: true,
                              quantity: quantity,
                              max: canAdd,
                              onChanged: (value) => setState(
                                () => _quantity = value < 1 ? 1 : value,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: GradientButton(
                              label: 'Add to cart · '
                                  '${formatRs(product.price * quantity)}',
                              icon: Icons.shopping_bag_outlined,
                              onPressed: () {
                                _nav.actions.addToCart(
                                  context,
                                  product,
                                  quantity: quantity,
                                );
                                setState(() => _quantity = 1);
                              },
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The shop that sells the product. Tapping it opens the shop's page.
class _SoldBy extends StatelessWidget {
  const _SoldBy({required this.nav, required this.shopId, required this.shop});

  final CustomerNav nav;
  final String shopId;
  final ShopProfile? shop;

  @override
  Widget build(BuildContext context) {
    final details = shop;
    final now = DateTime.now();
    final rating = nav.store.ratingOf(shopId);
    final name = nav.store.shopName(shopId);

    return Material(
      color: CColors.surface,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: details == null ? null : () => nav.openShop(context, shopId),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ShopAvatar(name: name, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: CText.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (details != null && details.address.isNotEmpty)
                      Text(
                        details.address,
                        style: CText.caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    Row(
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          size: 14,
                          color: CColors.star,
                        ),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(
                            '${rating.isEmpty ? 'New' : '${rating.averageLabel} (${rating.count})'}'
                            '${details == null ? '' : ' · ${details.openStatusLabel(now)}'}',
                            style: CText.poppins(11, FontWeight.w500),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: CColors.textGrey),
            ],
          ),
        ),
      ),
    );
  }
}

class _OtherShopRow extends StatelessWidget {
  const _OtherShopRow({
    required this.nav,
    required this.product,
    required this.cheaper,
  });

  final CustomerNav nav;
  final Product product;
  final bool cheaper;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: CColors.surface,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (context) =>
                ProductDetailsScreen(nav: nav, productId: product.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              const Icon(
                Icons.storefront_outlined,
                size: 18,
                color: CColors.textGrey,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  nav.store.shopName(product.shopId),
                  style: CText.poppins(13, FontWeight.w500),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              StockBadge(product: product),
              const SizedBox(width: 10),
              Text(
                priceLabel(product),
                style: CText.poppins(
                  13,
                  FontWeight.w600,
                  color: cheaper ? CColors.primaryDark : CColors.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
