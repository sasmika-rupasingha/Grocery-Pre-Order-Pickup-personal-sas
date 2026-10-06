import 'package:flutter/material.dart';

import '../../../../core/app_theme.dart';
import '../../../../core/formatters.dart';
import '../../../../models/shop_order.dart';
import '../../widgets/button_spinner.dart';
import '../../widgets/status_pill.dart';

/// One order that still needs work, with the single next step as its main
/// button: "Start Preparing" for new orders, "Mark Ready for Pickup" for
/// orders being prepared.
class OrderActionCard extends StatelessWidget {
  const OrderActionCard({
    super.key,
    required this.order,
    required this.now,
    required this.busy,
    required this.onViewDetails,
    required this.onPrimaryAction,
  });

  final ShopOrder order;

  /// Passed in so every card on screen uses the same clock.
  final DateTime now;

  /// True while this order's status change is being saved.
  final bool busy;
  final VoidCallback onViewDetails;
  final VoidCallback onPrimaryAction;

  @override
  Widget build(BuildContext context) {
    final isPreparing = order.status == OrderStatus.preparing;
    final accent = StatusColors.of(order.status).accent;

    return Container(
      decoration: AppDecor.card(),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  '#${order.orderNumber}',
                                  style: AppText.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 6),
                              _Chip(order.itemCountLabel),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            order.customerName,
                            style: AppText.bodyStrong,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusPill(status: order.status),
                  ],
                ),
                const SizedBox(height: 8),
                PickupStrip(pickupTime: order.pickupTime, now: now),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Tooltip(
                      message: 'View order details',
                      child: Material(
                        color: AppColors.surfaceMid,
                        borderRadius: BorderRadius.circular(8),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: onViewDetails,
                          child: const SizedBox(
                            width: 44,
                            height: 44,
                            child: Icon(
                              Icons.receipt_long_outlined,
                              size: 20,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: FilledButton(
                          onPressed: busy ? null : onPrimaryAction,
                          style: AppDecor.primaryButton(
                            color: isPreparing
                                ? AppColors.secondary
                                : AppColors.primaryButton,
                          ),
                          child: busy
                              ? const ButtonSpinner()
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (isPreparing) ...[
                                      const Icon(
                                        Icons.check_circle_outline,
                                        size: 16,
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    Flexible(
                                      child: Text(
                                        isPreparing
                                            ? 'Mark Ready for Pickup'
                                            : 'Start Preparing',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Coloured bar down the left edge of the card.
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            child: ColoredBox(
              color: accent,
              child: const SizedBox(width: 4),
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.surfaceMid,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(text, style: AppText.label),
    );
  }
}

/// "Pickup Slot: Today, 4:00 PM ........ in 35m"
class PickupStrip extends StatelessWidget {
  const PickupStrip({super.key, required this.pickupTime, required this.now});

  final DateTime pickupTime;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final countdown = pickupCountdown(pickupTime, now: now);
    final Color countdownColor;
    if (countdown.isUrgent) {
      countdownColor = AppColors.error;
    } else if (countdown.urgency == PickupUrgency.soon) {
      countdownColor = AppColors.primary;
    } else {
      countdownColor = AppColors.textSecondary;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: AppDecor.tile(),
      child: Row(
        children: [
          const Icon(Icons.alarm, size: 16, color: AppColors.textSecondary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Pickup Slot: ${formatPickupSlot(pickupTime, now: now)}',
              style: AppText.body,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            countdown.label,
            style: AppText.label.copyWith(color: countdownColor),
          ),
        ],
      ),
    );
  }
}
