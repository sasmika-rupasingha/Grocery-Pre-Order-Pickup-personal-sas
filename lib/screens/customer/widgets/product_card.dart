import 'package:flutter/material.dart';

import '../../../core/customer_theme.dart';
import '../../../core/formatters.dart';
import '../../../models/product.dart';
import '../../../models/shop_profile.dart';
import '../../../services/customer_store.dart';
import '../customer_actions.dart';
import 'common.dart';

/// "Rs. 245 / kg" for cards, or "Rs. 245" when the product has no unit.
String priceLabel(Product product) {
  return product.unit.isEmpty
      ? formatRs(product.price)
      : '${formatRs(product.price)} / ${product.unit}';
}

/// What a customer is told about a product's stock (FR-02, usability
/// issue 02: availability must be easy to see).
class StockInfo {
  const StockInfo(this.label, this.background, this.foreground);

  final String label;
  final Color background;
  final Color foreground;

  static StockInfo of(Product product) {
    if (product.isOutOfStock) {
      return const StockInfo(
        'Out of stock',
        CColors.dangerTint,
        CColors.dangerDark,
      );
    }
    if (product.isLowStock) {
      return StockInfo(
        'Only ${product.stock} left',
        CColors.amberTint,
        CColors.amberText,
      );
    }
    return const StockInfo('In stock', CColors.tint, CColors.deepGreen);
  }
}

/// Small coloured availability label.
class StockBadge extends StatelessWidget {
  const StockBadge({super.key, required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final info = StockInfo.of(product);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: info.background,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        info.label,
        style: CText.poppins(10, FontWeight.w600, color: info.foreground),
      ),
    );
  }
}

/// One product in a grid, following the product card in the Figma file:
/// heart, photo, price, name, unit and the "Add to cart" row. The shop's
/// name and the stock badge were added because the app has many shops.
class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    required this.store,
    required this.actions,
    required this.onOpen,
    this.showShop = true,
  });

  /// Height every card uses, so the grid rows line up.
  static const double height = 256;

  final Product product;
  final CustomerStore store;
  final CustomerActions actions;

  /// Opens Product Details.
  final VoidCallback onOpen;

  /// Hidden on a shop's own page, where every product is from that shop.
  final bool showShop;

  @override
  Widget build(BuildContext context) {
    final inCart = store.quantityInCart(product.id);
    final favourite = store.isFavourite(product.id);
    final soldOut = product.isOutOfStock;

    return Material(
      color: CColors.surface,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 30, 10, 0),
                      child: Column(
                        children: [
                          ProductPhoto(
                            imageUrl: product.imageUrl,
                            seed: product.id,
                            category: product.category,
                            dimmed: soldOut,
                          ),
                          const SizedBox(height: 8),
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
                            textAlign: TextAlign.center,
                          ),
                          if (showShop)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.storefront_outlined,
                                  size: 13,
                                  color: CColors.textGrey,
                                ),
                                const SizedBox(width: 3),
                                Flexible(
                                  child: Text(
                                    store.shopName(product.shopId),
                                    style: CText.caption,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            )
                          else
                            Text(
                              product.category,
                              style: CText.caption,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 8,
                    top: 8,
                    child: StockBadge(product: product),
                  ),
                  Positioned(
                    right: 0,
                    top: 0,
                    child: IconButton(
                      tooltip: favourite
                          ? 'Remove from favourites'
                          : 'Save to favourites',
                      onPressed: () =>
                          actions.toggleFavourite(context, product),
                      icon: Icon(
                        favourite ? Icons.favorite : Icons.favorite_border,
                        size: 20,
                        color: favourite ? CColors.danger : CColors.textGrey,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: CColors.line),
            SizedBox(
              height: 44,
              child: soldOut
                  ? Center(
                      child: Text(
                        'Out of stock',
                        style:
                            CText.caption.copyWith(color: CColors.dangerDark),
                      ),
                    )
                  : inCart > 0
                      ? Center(
                          child: QtyStepper(
                            quantity: inCart,
                            max: product.stock,
                            onChanged: (quantity) => actions.changeQuantity(
                              context,
                              product,
                              quantity,
                            ),
                          ),
                        )
                      : InkWell(
                          onTap: () => actions.addToCart(context, product),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.shopping_bag_outlined,
                                size: 16,
                                color: CColors.primaryDark,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Add to cart',
                                style: CText.poppins(12, FontWeight.w500),
                              ),
                            ],
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Two-column grid of product cards as a sliver, so it can sit inside a
/// scrolling page below other content.
class ProductSliverGrid extends StatelessWidget {
  const ProductSliverGrid({
    super.key,
    required this.products,
    required this.store,
    required this.actions,
    required this.onOpenProduct,
    this.showShop = true,
  });

  final List<Product> products;
  final CustomerStore store;
  final CustomerActions actions;
  final ValueChanged<Product> onOpenProduct;
  final bool showShop;

  @override
  Widget build(BuildContext context) {
    return SliverGrid(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 240,
        mainAxisExtent: ProductCard.height,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final product = products[index];
          return ProductCard(
            key: ValueKey(product.id),
            product: product,
            store: store,
            actions: actions,
            showShop: showShop,
            onOpen: () => onOpenProduct(product),
          );
        },
        childCount: products.length,
      ),
    );
  }
}

/// A shop in a list: name, address, whether it is open, rating and how many
/// products it sells.
class ShopCard extends StatelessWidget {
  const ShopCard({
    super.key,
    required this.shop,
    required this.store,
    required this.onTap,
    this.width,
  });

  final ShopProfile shop;
  final CustomerStore store;
  final VoidCallback onTap;

  /// Fixed width for the horizontal list on Home. Null fills the row.
  final double? width;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final open = shop.isOpenAt(now);
    final rating = store.ratingOf(shop.id);
    final count = store.productsOfShop(shop.id).length;

    return SizedBox(
      width: width,
      child: Material(
        color: CColors.surface,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    ShopAvatar(name: shop.name, size: 44),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            shop.name,
                            style: CText.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            shop.address.isEmpty
                                ? 'Address not added yet'
                                : shop.address,
                            style: CText.caption,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      Icons.circle,
                      size: 8,
                      color: open ? CColors.primary : CColors.danger,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        shop.openStatusLabel(now),
                        style: CText.poppins(
                          11,
                          FontWeight.w500,
                          color: open ? CColors.deepGreen : CColors.dangerDark,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      size: 15,
                      color: CColors.star,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      rating.isEmpty
                          ? 'New'
                          : '${rating.averageLabel} (${rating.count})',
                      style: CText.poppins(11, FontWeight.w500),
                    ),
                    const Spacer(),
                    Text(
                      count == 1 ? '1 product' : '$count products',
                      style: CText.tiny.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
