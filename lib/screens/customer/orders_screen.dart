import 'package:flutter/material.dart';

import '../../core/customer_theme.dart';
import '../../core/formatters.dart';
import '../../models/shop_order.dart';
import '../../services/customer_store.dart';
import 'customer_nav.dart';
import 'reviews_screen.dart' show showReviewSheet;
import 'widgets/common.dart';
import 'widgets/filter_chips.dart';

enum _Filter {
  all('All'),
  active('Active'),
  completed('Completed'),
  cancelled('Cancelled');

  const _Filter(this.label);

  final String label;

  bool matches(ShopOrder order) {
    switch (this) {
      case _Filter.all:
        return true;
      case _Filter.active:
        return order.isActive;
      case _Filter.completed:
        return order.status == OrderStatus.completed;
      case _Filter.cancelled:
        return order.status == OrderStatus.cancelled;
    }
  }
}

/// Order History (the Orders tab).
///
/// Follows the Figma screen: search, the All / Active / Completed /
/// Cancelled filters, then "Active" and "Past Orders" with a card per
/// order. The cards update live as the shop accepts, prepares and finishes
/// an order (FR-07), and every status has its own badge (usability
/// issue 05).
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key, required this.nav});

  final CustomerNav nav;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final TextEditingController _search = TextEditingController();
  _Filter _filter = _Filter.all;

  CustomerNav get _nav => widget.nav;
  CustomerStore get _store => widget.nav.store;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matchesSearch(ShopOrder order) {
    final text = _search.text.trim().toLowerCase().replaceAll('#', '');
    if (text.isEmpty) return true;
    final shop = _store.shopName(order.shopId, fallback: order.shopName);
    return order.orderNumber.toLowerCase().contains(text) ||
        shop.toLowerCase().contains(text) ||
        order.items.any((item) => item.name.toLowerCase().contains(text));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(
          'Order History',
          style: CText.poppins(20, FontWeight.w500),
        ),
      ),
      body: ListenableBuilder(
        listenable: _store,
        builder: (context, child) {
          final all = _store.orders;
          if (all == null) {
            return _store.ordersError != null
                ? const EmptyState(
                    icon: Icons.cloud_off_outlined,
                    title: 'Could not load your orders',
                    message: 'Check your internet connection. They load by '
                        'themselves when you are back online.',
                  )
                : const LoadingView();
          }
          if (all.isEmpty) {
            return EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No orders yet',
              message: 'When you pre-order from a shop, you can follow it '
                  'here until you collect it.',
              actionLabel: 'Start shopping',
              onAction: () => _nav.onSwitchTab(CustomerNav.homeTab),
            );
          }

          bool visible(ShopOrder order) =>
              _filter.matches(order) && _matchesSearch(order);
          final active = _store.activeOrders.where(visible).toList();
          final past = _store.pastOrders.where(visible).toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              TextField(
                controller: _search,
                style: CText.field,
                textInputAction: TextInputAction.search,
                onChanged: (_) => setState(() {}),
                decoration: CDecor.field(
                  hint: 'Search order, shop or item',
                  icon: Icons.search,
                  suffix: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () => setState(_search.clear),
                          icon: const Icon(
                            Icons.close,
                            color: CColors.textGrey,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final filter in _Filter.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: CFilterChip(
                          label: filter.label,
                          selected: filter == _filter,
                          onTap: () => setState(() => _filter = filter),
                        ),
                      ),
                  ],
                ),
              ),
              if (active.isEmpty && past.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 48),
                  child: Text(
                    'No orders match. Try another filter or search.',
                    textAlign: TextAlign.center,
                    style: CText.bodyGrey,
                  ),
                ),
              if (active.isNotEmpty) ...[
                _SectionHeader(
                  title: 'Active',
                  trailing: active.length == 1
                      ? '1 order'
                      : '${active.length} orders',
                ),
                for (final order in active)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _OrderCard(nav: _nav, order: order),
                  ),
              ],
              if (past.isNotEmpty) ...[
                const _SectionHeader(
                  title: 'Past Orders',
                  trailing: 'Most recent',
                ),
                for (final order in past)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _OrderCard(nav: _nav, order: order),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.trailing});

  final String title;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: CText.poppins(16, FontWeight.w700)),
          ),
          Text(
            trailing,
            style: CText.poppins(
              13,
              FontWeight.w600,
              color: CColors.primaryDark,
            ),
          ),
        ],
      ),
    );
  }
}

/// One order: number, status, shop, pickup time, what was ordered, the
/// total, and the "Track Order" and "Contact" buttons.
class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.nav, required this.order});

  final CustomerNav nav;
  final ShopOrder order;

  static const int _maxPhotos = 4;

  @override
  Widget build(BuildContext context) {
    final store = nav.store;
    final shop = store.shopById(order.shopId);
    final shopName = store.shopName(order.shopId, fallback: order.shopName);
    final look = CStatus.of(order.status);
    final extra = order.items.length - _maxPhotos;
    final canReview = order.status == OrderStatus.completed &&
        store.reviewOfOrder(order.id) == null;

    final String timeLine;
    switch (order.status) {
      case OrderStatus.completed:
        timeLine =
            'Collected ${formatPickupSlot(order.completedAt ?? order.pickupTime)}';
      case OrderStatus.cancelled:
        timeLine = 'Was for ${formatPickupSlot(order.pickupTime)}';
      default:
        timeLine = 'Pickup ${formatPickupSlot(order.pickupTime)}';
    }

    return Material(
      color: CColors.surface,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => nav.openOrder(context, order.id),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '#${order.orderNumber}',
                      style: CText.poppins(14, FontWeight.w700),
                    ),
                  ),
                  StatusBadge(status: order.status),
                ],
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  const Icon(
                    Icons.storefront_outlined,
                    size: 14,
                    color: CColors.textSoft,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      '$shopName · $timeLine',
                      style: CText.poppins(
                        12,
                        FontWeight.w500,
                        color: CColors.textSoft,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              if (order.isActive)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    look.headline,
                    style: CText.poppins(
                      12,
                      FontWeight.w600,
                      color: order.status == OrderStatus.ready
                          ? CColors.deepGreen
                          : CColors.text,
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final item in order.items.take(_maxPhotos))
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Tooltip(
                        message: '${item.name}, ${item.quantityLabel}',
                        child: ProductPhoto(
                          imageUrl: store.productById(item.productId)?.imageUrl,
                          seed: item.productId.isEmpty
                              ? item.name
                              : item.productId,
                          category:
                              store.productById(item.productId)?.category ?? '',
                          size: 44,
                        ),
                      ),
                    ),
                  if (extra > 0)
                    Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: CColors.neutral,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '+$extra',
                        style: CText.poppins(12, FontWeight.w600),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${order.itemCountLabel} · ${order.paymentMethod}',
                      style: CText.poppins(
                        13,
                        FontWeight.w400,
                        color: CColors.textSoft,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    formatRs(order.total),
                    style: CText.poppins(
                      17,
                      FontWeight.w700,
                      color: CColors.primaryDark,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: GradientButton(
                      height: 40,
                      label: order.isActive ? 'Track Order' : 'View Order',
                      onPressed: () => nav.openOrder(context, order.id),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: canReview
                        ? SoftButton(
                            height: 40,
                            icon: Icons.star_outline_rounded,
                            label: 'Rate shop',
                            background: CColors.background,
                            onPressed: () => showReviewSheet(
                              context,
                              nav: nav,
                              order: order,
                            ),
                          )
                        : SoftButton(
                            height: 40,
                            icon: Icons.call_outlined,
                            label: 'Contact',
                            background: CColors.background,
                            onPressed: () =>
                                nav.actions.callShop(context, shop),
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
