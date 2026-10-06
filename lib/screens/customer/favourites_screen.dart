import 'package:flutter/material.dart';

import '../../core/customer_theme.dart';
import 'customer_nav.dart';
import 'widgets/common.dart';
import 'widgets/product_card.dart';

/// Favourites tab (the heart in the bottom bar of the Figma Home screen):
/// the products the customer saved with the heart, with live stock.
class FavouritesScreen extends StatelessWidget {
  const FavouritesScreen({super.key, required this.nav});

  final CustomerNav nav;

  @override
  Widget build(BuildContext context) {
    final store = nav.store;

    return Scaffold(
      backgroundColor: CColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text('Favourites', style: CText.poppins(20, FontWeight.w500)),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, child) {
          if (store.catalog == null) return const LoadingView();
          final products = store.favouriteProducts;
          if (products.isEmpty) {
            return EmptyState(
              icon: Icons.favorite_border,
              title: 'No favourites yet',
              message: 'Tap the heart on a product you buy often to find '
                  'it here quickly.',
              actionLabel: 'Browse products',
              onAction: () => nav.onSwitchTab(CustomerNav.homeTab),
            );
          }
          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.all(16),
                sliver: ProductSliverGrid(
                  products: products,
                  store: store,
                  actions: nav.actions,
                  onOpenProduct: (product) => nav.openProduct(context, product),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
