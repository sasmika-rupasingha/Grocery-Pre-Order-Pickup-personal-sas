import 'package:flutter/material.dart';

import '../../core/customer_theme.dart';
import '../../models/product.dart';
import '../../services/customer_store.dart';
import 'customer_nav.dart';
import 'widgets/common.dart';
import 'widgets/product_card.dart';

/// Search (FR-01).
///
/// Before typing it shows the Search History and "Discover more" chips from
/// the Figma file. While typing it shows matching shops and products, with
/// a "Results" heading and count (usability issue 01: make it clear the
/// search has run). Voice and image search from the mock-up are not built.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.nav, this.initialQuery = ''});

  final CustomerNav nav;
  final String initialQuery;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialQuery);
  final FocusNode _focus = FocusNode();

  CustomerNav get _nav => widget.nav;
  CustomerStore get _store => widget.nav.store;

  String get _query => _controller.text.trim();

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _search(String term) {
    _controller.text = term;
    _controller.selection = TextSelection.collapsed(offset: term.length);
    _focus.unfocus();
    _store.rememberSearch(term);
    setState(() {});
  }

  void _openProduct(Product product) {
    _store.rememberSearch(_query);
    _nav.openProduct(context, product);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CColors.background,
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 16),
          child: TextField(
            controller: _controller,
            focusNode: _focus,
            autofocus: widget.initialQuery.isEmpty,
            style: CText.field,
            textInputAction: TextInputAction.search,
            onChanged: (_) => setState(() {}),
            onSubmitted: (value) {
              if (value.trim().isNotEmpty) _search(value.trim());
            },
            decoration: CDecor.field(
              hint: 'Search keywords..',
              icon: Icons.search,
              fill: CColors.background,
              suffix: _query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        _controller.clear();
                        _focus.requestFocus();
                        setState(() {});
                      },
                      icon: const Icon(Icons.close, color: CColors.textGrey),
                    ),
            ).copyWith(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            ),
          ),
        ),
      ),
      body: ListenableBuilder(
        listenable: _store,
        builder: (context, child) {
          return _query.isEmpty ? _buildSuggestions() : _buildResults();
        },
      ),
    );
  }

  Widget _buildSuggestions() {
    final history = _store.user.searchHistory;
    final discover = <String>[
      ..._store.categories,
      for (final shop in _store.activeShops.take(4)) shop.name,
    ];

    Widget chip(String term, {VoidCallback? onDeleted}) {
      return InputChip(
        label: Text(term, style: CText.poppins(12, FontWeight.w500)),
        backgroundColor: CColors.surface,
        side: const BorderSide(color: CColors.line),
        onPressed: () => _search(term),
        onDeleted: onDeleted,
        deleteIcon: const Icon(Icons.close, size: 16),
        deleteButtonTooltipMessage: 'Remove from history',
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (history.isNotEmpty) ...[
          Row(
            children: [
              Expanded(child: Text('Search History', style: CText.section)),
              TextButton(
                onPressed: _store.clearSearchHistory,
                child: Text('clear', style: CText.link),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final term in history)
                chip(term, onDeleted: () => _store.forgetSearch(term)),
            ],
          ),
          const SizedBox(height: 20),
        ],
        Text('Discover more', style: CText.section),
        const SizedBox(height: 8),
        if (discover.isEmpty)
          Text(
            'Type a product or shop name to start searching.',
            style: CText.bodyGrey,
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [for (final term in discover) chip(term)],
          ),
      ],
    );
  }

  Widget _buildResults() {
    if (_store.catalog == null) return const LoadingView();

    final products = _store.searchProducts(_query);
    final shops = _store.searchShops(_query);
    final total = products.length + shops.length;

    if (total == 0) {
      return EmptyState(
        icon: Icons.search_off,
        title: 'No results for "$_query"',
        message: 'Check the spelling, or try a shorter word such as '
            '"rice" or "milk".',
      );
    }

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              total == 1
                  ? '1 result for "$_query"'
                  : '$total results for "$_query"',
              style: CText.section,
            ),
          ),
        ),
        if (shops.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text('Shops', style: CText.caption),
            ),
          ),
          SliverList.separated(
            itemCount: shops.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final shop = shops[index];
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ShopCard(
                  shop: shop,
                  store: _store,
                  onTap: () {
                    _store.rememberSearch(_query);
                    _nav.openShop(context, shop.id);
                  },
                ),
              );
            },
          ),
        ],
        if (products.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Text('Products', style: CText.caption),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: ProductSliverGrid(
              products: products,
              store: _store,
              actions: _nav.actions,
              onOpenProduct: _openProduct,
            ),
          ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }
}
