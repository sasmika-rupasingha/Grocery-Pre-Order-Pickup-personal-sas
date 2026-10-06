import 'package:flutter/material.dart';

import '../../core/customer_theme.dart';
import 'customer_nav.dart';
import 'widgets/common.dart';
import 'widgets/product_card.dart';

/// Every shop on the app, the ones open now first.
class ShopsScreen extends StatelessWidget {
  const ShopsScreen({super.key, required this.nav});

  final CustomerNav nav;

  @override
  Widget build(BuildContext context) {
    final store = nav.store;

    return Scaffold(
      backgroundColor: CColors.background,
      appBar: const CAppBar(title: 'Shops'),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, child) {
          if (store.shops == null) return const LoadingView();
          final shops = store.activeShops;
          if (shops.isEmpty) {
            return const EmptyState(
              icon: Icons.storefront_outlined,
              title: 'No shops yet',
              message: 'Shops appear here once they add their products.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: shops.length,
            separatorBuilder: (context, index) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final shop = shops[index];
              return ShopCard(
                shop: shop,
                store: store,
                onTap: () => nav.openShop(context, shop.id),
              );
            },
          );
        },
      ),
    );
  }
}
