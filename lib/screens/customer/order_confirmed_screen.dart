import 'package:flutter/material.dart';

import '../../core/customer_theme.dart';
import '../../core/formatters.dart';
import '../../models/shop_order.dart';
import 'customer_nav.dart';
import 'widgets/common.dart';

/// Order Confirmed: "Thank You!", the order number, when and where to
/// collect, and the "Track Order" and "Back to Home" buttons from the Figma
/// file (NFR-02: clear feedback when an order is placed).
class OrderConfirmedScreen extends StatelessWidget {
  const OrderConfirmedScreen({
    super.key,
    required this.nav,
    required this.order,
  });

  final CustomerNav nav;
  final ShopOrder order;

  @override
  Widget build(BuildContext context) {
    final store = nav.store;

    return PopScope(
      // Back goes Home: the cart items of this order are already gone.
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) nav.backToTab(context, CustomerNav.homeTab);
      },
      child: Scaffold(
        backgroundColor: CColors.background,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text('Order Confirmed', style: CText.appBar),
        ),
        body: ListenableBuilder(
          listenable: store,
          builder: (context, child) {
            // The live copy, in case the shop already accepted it.
            final live = store.orderById(order.id) ?? order;
            final shop = store.shopById(live.shopId);
            final shopName =
                store.shopName(live.shopId, fallback: live.shopName);

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
              children: [
                Center(
                  child: Container(
                    width: 150,
                    height: 150,
                    decoration: const BoxDecoration(
                      color: CColors.tint,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Container(
                        width: 96,
                        height: 96,
                        decoration: const BoxDecoration(
                          gradient: CColors.buttonGradient,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          size: 60,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Thank You!',
                  textAlign: TextAlign.center,
                  style: CText.poppins(24, FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  '#${live.orderNumber} has been placed',
                  textAlign: TextAlign.center,
                  style: CText.poppins(14, FontWeight.w400),
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: CDecor.card(radius: 8),
                  child: Column(
                    children: [
                      SummaryRow(
                        label: 'Pickup',
                        value: formatPickupSlot(live.pickupTime),
                      ),
                      SummaryRow(label: 'Shop', value: shopName),
                      if (shop != null && shop.address.isNotEmpty)
                        SummaryRow(label: 'Address', value: shop.address),
                      SummaryRow(label: 'Payment', value: live.paymentMethod),
                      const Divider(color: CColors.line),
                      SummaryRow(
                        label: 'Total',
                        value: formatRs(live.total),
                        strong: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: StatusBadge(status: live.status),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        live.status == OrderStatus.newOrder
                            ? 'The shop has your order. You will be told '
                                'here when it is accepted and when it is '
                                'ready to collect.'
                            : CStatus.of(live.status).headline,
                        style: CText.caption,
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GradientButton(
                  label: 'Track Order',
                  onPressed: () => nav.trackNewOrder(context, order.id),
                ),
                const SizedBox(height: 10),
                SoftButton(
                  label: 'Back to Home',
                  onPressed: () => nav.backToTab(context, CustomerNav.homeTab),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
