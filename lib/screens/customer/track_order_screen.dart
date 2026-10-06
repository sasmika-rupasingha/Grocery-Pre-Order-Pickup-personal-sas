import 'package:flutter/material.dart';

import '../../core/customer_theme.dart';
import '../../core/formatters.dart';
import '../../models/shop_order.dart';
import '../../models/shop_profile.dart';
import '../../services/customer_store.dart';
import 'customer_nav.dart';
import 'reviews_screen.dart' show showReviewSheet;
import 'widgets/common.dart';

/// Track Order (FR-07).
///
/// Follows the Figma screen: the order summary on top and the vertical
/// timeline below. The steps were renamed for a pickup app ("Order Shipped"
/// and "Out for delivery" do not apply): Order Placed, Accepted and
/// Preparing, Ready for Pickup, Collected. The screen listens to the order,
/// so each step lights up the moment the shop owner changes the status.
class TrackOrderScreen extends StatelessWidget {
  const TrackOrderScreen({super.key, required this.nav, required this.orderId});

  final CustomerNav nav;
  final String orderId;

  @override
  Widget build(BuildContext context) {
    final CustomerStore store = nav.store;

    return Scaffold(
      backgroundColor: CColors.background,
      appBar: const CAppBar(title: 'Track Order'),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, child) {
          final order = store.orderById(orderId);
          if (order == null) {
            return store.orders == null
                ? const LoadingView()
                : const EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'Order not found',
                    message: 'This order is no longer in your history.',
                  );
          }

          final shop = store.shopById(order.shopId);
          final shopName =
              store.shopName(order.shopId, fallback: order.shopName);
          final review = store.reviewOfOrder(order.id);
          final busy = store.isBusy(order.id);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _Summary(order: order, shopName: shopName),
              const SizedBox(height: 12),
              _StatusBanner(order: order, shopName: shopName),
              const SizedBox(height: 12),
              _Timeline(order: order),
              const SizedBox(height: 12),
              _PickupCard(nav: nav, order: order, shop: shop, name: shopName),
              const SizedBox(height: 12),
              _Items(order: order),
              const SizedBox(height: 16),
              if (order.canCustomerCancel) ...[
                SoftButton(
                  label: busy ? 'Cancelling...' : 'Cancel Order',
                  icon: Icons.close,
                  color: CColors.dangerDark,
                  onPressed: busy
                      ? null
                      : () => nav.actions.cancelOrder(context, order),
                ),
                const SizedBox(height: 6),
                Text(
                  'You can cancel until the shop accepts the order.',
                  textAlign: TextAlign.center,
                  style: CText.caption,
                ),
              ],
              if (order.status == OrderStatus.completed)
                GradientButton(
                  label: review == null ? 'Rate this shop' : 'Edit your review',
                  icon: Icons.star_outline_rounded,
                  onPressed: () => showReviewSheet(
                    context,
                    nav: nav,
                    order: order,
                    existing: review,
                  ),
                ),
              if (!order.isActive) ...[
                const SizedBox(height: 10),
                SoftButton(
                  label: 'Shop here again',
                  icon: Icons.storefront_outlined,
                  onPressed: shop == null
                      ? null
                      : () => nav.openShop(context, order.shopId),
                ),
              ],
              const SizedBox(height: 16),
            ],
          );
        },
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.order, required this.shopName});

  final ShopOrder order;
  final String shopName;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: CDecor.card(radius: 8),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
              color: CColors.tint,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.inventory_2_outlined,
              color: CColors.deepGreen,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Order #${order.orderNumber}',
                  style: CText.poppins(15, FontWeight.w700),
                ),
                Text(
                  'Placed ${formatPickupSlot(order.createdAt)} · $shopName',
                  style: CText.tiny.copyWith(fontSize: 11),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  'Items: ${order.itemCount}     '
                  'Total: ${formatRs(order.total)}',
                  style: CText.poppins(12, FontWeight.w500),
                ),
              ],
            ),
          ),
          StatusBadge(status: order.status),
        ],
      ),
    );
  }
}

/// One sentence saying what is happening now and what the customer should
/// do, in the colour of the status.
class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.order, required this.shopName});

  final ShopOrder order;
  final String shopName;

  @override
  Widget build(BuildContext context) {
    final look = CStatus.of(order.status);
    final pickup = formatPickupSlot(order.pickupTime);
    final String text;
    switch (order.status) {
      case OrderStatus.newOrder:
        text = 'Waiting for $shopName to accept your order. You will be '
            'told as soon as they do.';
      case OrderStatus.preparing:
        text = '$shopName accepted your order and is preparing it for '
            'pickup $pickup.';
      case OrderStatus.ready:
        text = 'Your order is packed and waiting. Show order '
            '#${order.orderNumber} at the counter.';
      case OrderStatus.completed:
        text = 'You collected this order. Thank you for shopping with '
            '$shopName.';
      case OrderStatus.cancelled:
        final reason = order.cancelReason ?? '';
        text = reason.isEmpty
            ? 'This order was cancelled.'
            : 'This order was cancelled: $reason.';
    }

    final ready = order.status == OrderStatus.ready;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ready ? CColors.deepGreen : look.background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            look.icon,
            size: 20,
            color: ready ? Colors.white : look.foreground,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: CText.poppins(
                13,
                FontWeight.w500,
                color: ready ? Colors.white : look.foreground,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Step {
  const _Step(this.title, this.note, this.icon, this.state);

  final String title;
  final String note;
  final IconData icon;

  /// 0 = not reached yet, 1 = happening now, 2 = done, 3 = stopped here.
  final int state;
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.order});

  final ShopOrder order;

  String _when(DateTime? time) {
    return time == null ? 'Done' : formatPickupSlot(time);
  }

  List<_Step> _steps() {
    final status = order.status;

    if (status == OrderStatus.cancelled) {
      final reason = order.cancelReason ?? '';
      return [
        _Step(
          'Order Placed',
          _when(order.createdAt),
          Icons.receipt_long_outlined,
          2,
        ),
        if (order.acceptedAt != null)
          _Step(
            'Accepted by the shop',
            _when(order.acceptedAt),
            Icons.thumb_up_alt_outlined,
            2,
          ),
        _Step(
          'Order Cancelled',
          reason.isEmpty ? 'The order was cancelled' : reason,
          Icons.cancel_outlined,
          3,
        ),
      ];
    }

    // How far the order has got: 0 placed, 1 preparing, 2 ready, 3 collected.
    final reached = switch (status) {
      OrderStatus.newOrder => 0,
      OrderStatus.preparing => 1,
      OrderStatus.ready => 2,
      _ => 3,
    };
    // A step before the current one is done, the current one is "now".
    int state(int step) => reached > step ? 2 : (reached == step ? 1 : 0);

    return [
      _Step(
        'Order Placed',
        reached == 0
            ? 'Waiting for the shop to accept'
            : _when(order.createdAt),
        Icons.receipt_long_outlined,
        state(0),
      ),
      _Step(
        'Accepted and Preparing',
        reached == 1
            ? 'The shop is packing your items'
            : (reached > 1 ? _when(order.acceptedAt) : 'Not yet'),
        Icons.inventory_2_outlined,
        state(1),
      ),
      _Step(
        'Ready for Pickup',
        reached == 2
            ? 'Packed and waiting for you'
            : (reached > 2
                ? _when(order.readyAt)
                : 'Planned for ${formatPickupSlot(order.pickupTime)}'),
        Icons.shopping_bag_outlined,
        state(2),
      ),
      _Step(
        'Collected',
        reached == 3 ? _when(order.completedAt) : 'Pending',
        Icons.check_circle_outline,
        reached == 3 ? 2 : 0,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final steps = _steps();

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      decoration: CDecor.card(radius: 8),
      child: Column(
        children: [
          for (var i = 0; i < steps.length; i++)
            _TimelineRow(step: steps[i], isLast: i == steps.length - 1),
        ],
      ),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.step, required this.isLast});

  final _Step step;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final Color circle;
    final Color iconColor;
    switch (step.state) {
      case 2:
        circle = CColors.tint;
        iconColor = CColors.deepGreen;
      case 1:
        circle = CColors.primary;
        iconColor = Colors.white;
      case 3:
        circle = CColors.dangerTint;
        iconColor = CColors.dangerDark;
      default:
        circle = CColors.background;
        iconColor = CColors.textGrey;
    }
    final reached = step.state != 0;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration:
                    BoxDecoration(color: circle, shape: BoxShape.circle),
                child: Icon(step.icon, size: 22, color: iconColor),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    color:
                        step.state == 2 ? CColors.primaryLight : CColors.line,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          step.title,
                          style: CText.poppins(
                            15,
                            FontWeight.w600,
                            color: reached ? CColors.text : CColors.textGrey,
                          ),
                        ),
                      ),
                      if (step.state == 1) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: CColors.tint,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'NOW',
                            style: CText.poppins(
                              10,
                              FontWeight.w700,
                              color: CColors.deepGreen,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    step.note,
                    style: CText.poppins(
                      11,
                      FontWeight.w500,
                      color: step.state == 3
                          ? CColors.dangerDark
                          : CColors.textGrey,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Where and when to collect, with a button to call the shop.
class _PickupCard extends StatelessWidget {
  const _PickupCard({
    required this.nav,
    required this.order,
    required this.shop,
    required this.name,
  });

  final CustomerNav nav;
  final ShopOrder order;
  final ShopProfile? shop;
  final String name;

  @override
  Widget build(BuildContext context) {
    final details = shop;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: CDecor.card(radius: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ShopAvatar(name: name, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: CText.title),
                    if (details != null && details.address.isNotEmpty)
                      Text(details.address, style: CText.caption),
                  ],
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'Call the shop',
                style: IconButton.styleFrom(
                  backgroundColor: CColors.tint,
                  foregroundColor: CColors.deepGreen,
                ),
                onPressed: () => nav.actions.callShop(context, details),
                icon: const Icon(Icons.call_outlined),
              ),
            ],
          ),
          const Divider(height: 24, color: CColors.line),
          SummaryRow(
            label: 'Pickup time',
            value: formatPickupSlot(order.pickupTime),
          ),
          if (details != null && details.addressNote.isNotEmpty)
            SummaryRow(label: 'Collect from', value: details.addressNote),
          SummaryRow(label: 'Payment', value: order.paymentMethod),
        ],
      ),
    );
  }
}

class _Items extends StatelessWidget {
  const _Items({required this.order});

  final ShopOrder order;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: CDecor.card(radius: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Items', style: CText.title),
          const SizedBox(height: 6),
          for (final item in order.items)
            SummaryRow(
              label: '${item.name}  ·  ${item.quantityLabel}',
              value: formatRs(item.lineTotal),
            ),
          const Divider(color: CColors.line),
          SummaryRow(
            label: 'Total',
            value: formatRs(order.total),
            strong: true,
          ),
        ],
      ),
    );
  }
}
