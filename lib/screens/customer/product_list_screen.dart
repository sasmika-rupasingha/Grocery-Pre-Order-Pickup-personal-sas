import 'package:flutter/material.dart';

import '../../core/customer_theme.dart';
import '../../models/product.dart';
import 'customer_nav.dart';
import 'customer_shell.dart' show CartButton;
import 'widgets/common.dart';
import 'widgets/product_card.dart';

enum _Sort {
  name('Name (A to Z)'),
  priceLow('Price: low to high'),
  priceHigh('Price: high to low');

  const _Sort(this.label);

  final String label;
}

/// The products of one category from every shop (the "Vegetables" grid in
/// the Figma file), or every product when no category is given. The filter
/// button sorts by price and hides out-of-stock products.
class ProductListScreen extends StatefulWidget {
  const ProductListScreen({super.key, required this.nav, this.category});

  final CustomerNav nav;

  /// Null shows all products.
  final String? category;

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  _Sort _sort = _Sort.name;
  bool _inStockOnly = false;

  CustomerNav get _nav => widget.nav;

  List<Product> _products() {
    final list = _nav.store
        .productsInCategoryOrAll(widget.category)
        .where((product) => !_inStockOnly || !product.isOutOfStock)
        .toList();
    switch (_sort) {
      case _Sort.name:
        break;
      case _Sort.priceLow:
        list.sort((a, b) => a.price.compareTo(b.price));
      case _Sort.priceHigh:
        list.sort((a, b) => b.price.compareTo(a.price));
    }
    return list;
  }

  Future<void> _openFilters() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          void change(VoidCallback update) {
            setState(update);
            setSheetState(() {});
          }

          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                  child: Text('Sort and filter', style: CText.section),
                ),
                for (final sort in _Sort.values)
                  ListTile(
                    leading: Icon(
                      sort == _sort
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: sort == _sort
                          ? CColors.primaryDark
                          : CColors.textGrey,
                    ),
                    title: Text(sort.label, style: CText.body),
                    onTap: () => change(() => _sort = sort),
                  ),
                SwitchListTile(
                  title: Text('In stock only', style: CText.body),
                  value: _inStockOnly,
                  onChanged: (value) => change(() => _inStockOnly = value),
                ),
                const SizedBox(height: 8),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = _nav.store;
    final filtered = _sort != _Sort.name || _inStockOnly;

    return ListenableBuilder(
      listenable: store,
      builder: (context, child) {
        final products = _products();

        return Scaffold(
          backgroundColor: CColors.background,
          appBar: CAppBar(
            title: widget.category ?? 'All products',
            actions: [
              IconButton(
                tooltip: 'Sort and filter',
                onPressed: _openFilters,
                icon: Badge(
                  isLabelVisible: filtered,
                  smallSize: 8,
                  backgroundColor: CColors.primaryDark,
                  child: const Icon(Icons.tune),
                ),
              ),
            ],
          ),
          floatingActionButton: store.cartCount == 0
              ? null
              : CartButton(
                  count: store.cartCount,
                  onPressed: () => _nav.openCart(context),
                ),
          body: store.catalog == null
              ? const LoadingView()
              : products.isEmpty
                  ? EmptyState(
                      icon: Icons.inventory_2_outlined,
                      title: 'Nothing here',
                      message: _inStockOnly
                          ? 'No products in stock match. Try turning off '
                              '"In stock only".'
                          : 'No shop sells products in this category yet.',
                    )
                  : CustomScrollView(
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                          sliver: ProductSliverGrid(
                            products: products,
                            store: store,
                            actions: _nav.actions,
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
