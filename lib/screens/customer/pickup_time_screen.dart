import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/customer_theme.dart';
import '../../core/formatters.dart';
import '../../models/cart_line.dart';
import '../../models/shop_profile.dart';
import '../../services/customer_store.dart';
import '../../services/market_repository.dart';
import 'customer_nav.dart';
import 'widgets/common.dart';

/// Pickup Time (FR-04) and placing the order (FR-03).
///
/// Follows the Figma screen: the shop at the top, then "Today" and
/// "Tomorrow" with a grid of times. The times come from the shop's own
/// opening hours and pickup slot settings, and a slot the shop has no room
/// left in is shown as full. The chosen time is repeated in a green summary
/// above the button (usability issue 04: confirm the selected time).
///
/// "Continue To Payment" became "Place Order": the app takes no online
/// payment, the customer chooses to pay by cash or card at the counter.
class PickupTimeScreen extends StatefulWidget {
  const PickupTimeScreen({super.key, required this.nav, required this.shopId});

  final CustomerNav nav;
  final String shopId;

  @override
  State<PickupTimeScreen> createState() => _PickupTimeScreenState();
}

class _PickupTimeScreenState extends State<PickupTimeScreen> {
  /// How many days ahead a pickup can be booked, today included.
  static const int _daysAhead = 3;

  DateTime? _slot;
  String _payment = kPaymentMethods.first;

  /// True from tapping "Place Order" until the confirmation screen opens.
  bool _placing = false;

  /// Orders already booked per slot at this shop.
  Map<String, int> _booked = const <String, int>{};
  StreamSubscription<Map<String, int>>? _slotSub;

  CustomerNav get _nav => widget.nav;
  CustomerStore get _store => widget.nav.store;

  @override
  void initState() {
    super.initState();
    _slotSub = _store.repository.watchSlotCounts(widget.shopId).listen(
      (counts) {
        if (mounted) setState(() => _booked = counts);
      },
      onError: (Object error) => debugPrint('Slot stream failed: $error'),
    );
  }

  @override
  void dispose() {
    _slotSub?.cancel();
    super.dispose();
  }

  bool _isFull(ShopProfile shop, DateTime slot) {
    final count = _booked[pickupSlotId(shop.id, slot)] ?? 0;
    return count >= shop.maxOrdersPerSlot;
  }

  String _dayTitle(DateTime day, DateTime now) {
    final date = '${weekdayShort(day)} ${formatDayMonth(day)}';
    if (isSameDay(day, now)) return 'Today · $date';
    if (isSameDay(day, now.add(const Duration(days: 1)))) {
      return 'Tomorrow · $date';
    }
    return date;
  }

  Future<void> _placeOrder(ShopProfile shop, List<CartLine> lines) async {
    final slot = _slot;
    if (slot == null || _placing) return;
    setState(() => _placing = true);
    final order = await _nav.actions.placeOrder(
      context,
      shop: shop,
      lines: lines,
      pickupTime: slot,
      paymentMethod: _payment,
    );
    if (!mounted) return;
    if (order == null) {
      setState(() => _placing = false);
      return;
    }
    _nav.showOrderConfirmed(context, order);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, child) {
        final shop = _store.shopById(widget.shopId);
        final lines = _store.cartLinesOf(widget.shopId);
        final busy = _placing || _store.isBusy('checkout');

        if (shop == null || lines.isEmpty) {
          return Scaffold(
            backgroundColor: CColors.background,
            appBar: const CAppBar(title: 'Pickup Time'),
            // While the order is being placed the cart empties just before
            // the confirmation screen opens, so a spinner is shown then.
            body: busy
                ? const LoadingView()
                : EmptyState(
                    icon: Icons.shopping_bag_outlined,
                    title: 'Nothing to check out',
                    message: 'There are no items from this shop in your '
                        'cart.',
                    actionLabel: 'Back to cart',
                    onAction: () => Navigator.of(context).pop(),
                  ),
          );
        }

        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final days = <DateTime, List<DateTime>>{
          for (var i = 0; i < _daysAhead; i++)
            today.add(Duration(days: i)): shop.bookableSlotsOn(
              today.add(Duration(days: i)),
              now: now,
            ),
        }..removeWhere((day, slots) => slots.isEmpty);

        // A time that has passed or filled up while the screen was open is
        // no longer selected.
        final chosen = _slot;
        final stillValid = chosen != null &&
            days.values.any((slots) => slots.contains(chosen)) &&
            !_isFull(shop, chosen);
        final slot = stillValid ? chosen : null;

        final total =
            lines.fold<double>(0, (sum, line) => sum + line.lineTotal);
        final blocked = lines.any((line) => !line.canOrder);
        final units = lines.fold<int>(0, (sum, line) => sum + line.quantity);

        return Scaffold(
          backgroundColor: CColors.background,
          appBar: const CAppBar(title: 'Pickup Time'),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _ShopCard(shop: shop, now: now),
              if (days.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: Text(
                    'This shop has no pickup times in the next $_daysAhead '
                    'days. Please call the shop or try again later.',
                    textAlign: TextAlign.center,
                    style: CText.bodyGrey,
                  ),
                ),
              for (final entry in days.entries) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(0, 20, 0, 10),
                  child: Text(
                    _dayTitle(entry.key, now),
                    style: CText.poppins(16, FontWeight.w700),
                  ),
                ),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 12,
                  childAspectRatio: 3.2,
                  children: [
                    for (final option in entry.value)
                      _SlotTile(
                        label: formatClock(option),
                        selected: slot == option,
                        full: _isFull(shop, option),
                        onTap: () => setState(() => _slot = option),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 24),
              Text('Pay at the shop',
                  style: CText.poppins(16, FontWeight.w700)),
              const SizedBox(height: 8),
              Container(
                decoration: CDecor.card(radius: 8),
                child: Column(
                  children: [
                    for (final method in kPaymentMethods)
                      ListTile(
                        dense: true,
                        leading: Icon(
                          method == _payment
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          color: method == _payment
                              ? CColors.primaryDark
                              : CColors.textGrey,
                        ),
                        title: Text(method, style: CText.body),
                        trailing: Icon(
                          method.startsWith('Cash')
                              ? Icons.payments_outlined
                              : Icons.credit_card,
                          size: 20,
                          color: CColors.textGrey,
                        ),
                        onTap: () => setState(() => _payment = method),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Text('Your order', style: CText.poppins(16, FontWeight.w700)),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: CDecor.card(radius: 8),
                child: Column(
                  children: [
                    for (final line in lines)
                      SummaryRow(
                        label: '${line.quantity} × ${line.product.name}',
                        value: formatRs(line.lineTotal),
                      ),
                    const Divider(color: CColors.line),
                    SummaryRow(
                      label: 'Total',
                      value: formatRs(total),
                      strong: true,
                    ),
                  ],
                ),
              ),
              if (blocked)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    'The stock of an item has changed. Go back to your cart '
                    'to fix it before ordering.',
                    style: CText.caption.copyWith(color: CColors.dangerDark),
                  ),
                ),
              const SizedBox(height: 8),
            ],
          ),
          bottomNavigationBar: Material(
            color: CColors.surface,
            elevation: 8,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: slot == null ? CColors.background : CColors.tint,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            slot == null
                                ? Icons.schedule
                                : Icons.event_available,
                            size: 18,
                            color: slot == null
                                ? CColors.textGrey
                                : CColors.deepGreen,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              slot == null
                                  ? 'Choose a pickup time above'
                                  : 'Pickup ${formatPickupSlot(slot, now: now)} '
                                      'at ${shop.name}',
                              style: CText.poppins(
                                12,
                                FontWeight.w600,
                                color: slot == null
                                    ? CColors.textGrey
                                    : CColors.deepGreen,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    GradientButton(
                      label: 'Place Order · ${formatRs(total)} '
                          '(${units == 1 ? '1 item' : '$units items'})',
                      busy: busy,
                      onPressed: slot == null || blocked
                          ? null
                          : () => _placeOrder(shop, lines),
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

class _ShopCard extends StatelessWidget {
  const _ShopCard({required this.shop, required this.now});

  final ShopProfile shop;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: CDecor.card(radius: 8),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: CColors.tint,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.storefront_outlined,
              color: CColors.deepGreen,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  shop.name,
                  style: CText.poppins(18, FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${shop.address.isEmpty ? '' : '${shop.address}. '}'
                  '${shop.openStatusLabel(now)}',
                  style: CText.body,
                ),
                if (shop.addressNote.isNotEmpty)
                  Text(
                    'Collect from: ${shop.addressNote}',
                    style: CText.caption,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One pickup time. The selected one turns pale green with a tick, a full
/// one is greyed out.
class _SlotTile extends StatelessWidget {
  const _SlotTile({
    required this.label,
    required this.selected,
    required this.full,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool full;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      enabled: !full,
      label: full ? '$label, full' : label,
      excludeSemantics: true,
      child: Material(
        color: full
            ? CColors.background
            : (selected ? CColors.tint : CColors.surface),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: selected ? CColors.primary : CColors.line,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: full ? null : onTap,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (selected) ...[
                const Icon(
                  Icons.check_circle,
                  size: 18,
                  color: CColors.primaryDark,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                full ? '$label · Full' : label,
                style: CText.poppins(
                  15,
                  selected ? FontWeight.w600 : FontWeight.w400,
                  color: full ? CColors.textGrey : CColors.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
