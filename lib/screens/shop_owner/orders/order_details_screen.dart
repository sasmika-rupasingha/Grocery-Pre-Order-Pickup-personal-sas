import 'package:flutter/material.dart';

import '../../../core/app_theme.dart';
import '../../../core/formatters.dart';
import '../../../models/shop_order.dart';
import '../../../services/shop_store.dart';
import '../shop_actions.dart';
import '../widgets/button_spinner.dart';
import '../widgets/info_card.dart';
import '../widgets/shop_owner_app_bar.dart';
import '../widgets/status_pill.dart';

/// Shop Order Details & Status Update.
///
/// Shows one order live, so it updates by itself if the status changes
/// elsewhere. The bottom bar always holds the next step:
///   New        -> Reject / Start Preparing
///   Preparing  -> Mark as Ready for Pickup (notifies the customer, FR-07)
///   Ready      -> Mark as Completed
class OrderDetailsScreen extends StatelessWidget {
  const OrderDetailsScreen({
    super.key,
    required this.store,
    required this.actions,
    required this.orderId,
  });

  final ShopStore store;
  final ShopActions actions;
  final String orderId;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, child) {
        final order = store.orderById(orderId);

        return Scaffold(
          appBar: const DetailAppBar(title: 'Order Details'),
          body: order == null
              ? ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (store.orders == null)
                      const LoadingCard()
                    else
                      const InfoCard(
                        icon: Icons.search_off,
                        title: 'Order not found',
                        message: 'This order is no longer available.',
                      ),
                  ],
                )
              : _buildBody(context, order),
          bottomNavigationBar:
              order == null ? null : _buildBottomBar(context, order),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, ShopOrder order) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        _HeaderCard(order: order),
        const SizedBox(height: 12),
        _CustomerCard(
          order: order,
          onCall: () => actions.callCustomer(context, order.customerPhone),
        ),
        const SizedBox(height: 12),
        if (order.status == OrderStatus.cancelled)
          _CancelledCard(order: order)
        else
          _PipelineCard(status: order.status),
        const SizedBox(height: 12),
        _ChecklistCard(
          order: order,
          onToggle: (index, packed) =>
              actions.setItemPacked(order, index, packed),
        ),
      ],
    );
  }

  Widget? _buildBottomBar(BuildContext context, ShopOrder order) {
    final busy = store.isBusy(order.id);
    final List<Widget> buttons;

    if (order.status == OrderStatus.newOrder) {
      buttons = [
        SizedBox(
          height: 48,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.error,
              side: const BorderSide(color: AppColors.error),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              textStyle: AppText.button,
            ),
            onPressed: busy ? null : () => actions.rejectOrder(context, order),
            child: const Text('Reject'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _BottomButton(
            label: 'Start Preparing',
            icon: Icons.inventory_2_outlined,
            color: AppColors.primaryButton,
            busy: busy,
            onPressed: () => actions.startPreparing(context, order),
          ),
        ),
      ];
    } else if (order.status == OrderStatus.preparing) {
      buttons = [
        Expanded(
          child: _BottomButton(
            label: 'Mark as Ready for Pickup',
            icon: Icons.check_circle_outline,
            color: AppColors.primary,
            busy: busy,
            onPressed: () => actions.markReady(context, order),
          ),
        ),
      ];
    } else if (order.status == OrderStatus.ready) {
      buttons = [
        Expanded(
          child: _BottomButton(
            label: 'Mark as Completed',
            icon: Icons.task_alt,
            color: AppColors.primary,
            busy: busy,
            onPressed: () => actions.completeOrder(context, order),
          ),
        ),
      ];
    } else {
      // Completed and cancelled orders have no next step.
      return null;
    }

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.background,
        boxShadow: [
          BoxShadow(
            color: Color(0x0F1B5E20),
            offset: Offset(0, -2),
            blurRadius: 12,
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: buttons),
        ),
      ),
    );
  }
}

class _BottomButton extends StatelessWidget {
  const _BottomButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.busy,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final Color color;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: FilledButton(
        style: AppDecor.primaryButton(color: color),
        onPressed: busy ? null : onPressed,
        child: busy
            ? const ButtonSpinner()
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 18),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Order number, when it was placed and the pickup time.
class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.order});

  final ShopOrder order;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: AppDecor.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Order #${order.orderNumber}',
                  style: AppText.title,
                ),
              ),
              StatusPill(status: order.status),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Placed ${formatPickupSlot(order.createdAt)}',
            style: AppText.label,
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.schedule, size: 16, color: AppColors.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Pick Up Time: ${formatPickupSlot(order.pickupTime)}',
                  style: AppText.body,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Customer name and phone with a call button.
class _CustomerCard extends StatelessWidget {
  const _CustomerCard({required this.order, required this.onCall});

  final ShopOrder order;
  final VoidCallback onCall;

  /// "Sanduni Perera" -> "SP"
  String get _initials {
    final parts = order.customerName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    final first = parts.first[0];
    final last = parts.length > 1 ? parts.last[0] : '';
    return (first + last).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final hasPhone = order.customerPhone.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: AppDecor.card(),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.surfaceHigh,
                child: Text(
                  _initials,
                  style: AppText.subtitle.copyWith(color: AppColors.primary),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(order.customerName, style: AppText.subtitle),
                    if (hasPhone)
                      Text(order.customerPhone, style: AppText.body),
                  ],
                ),
              ),
              if (hasPhone)
                Tooltip(
                  message: 'Call ${order.customerName}',
                  child: Material(
                    color: AppColors.surfaceMid,
                    borderRadius: BorderRadius.circular(8),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: onCall,
                      child: const SizedBox(
                        width: 44,
                        height: 44,
                        child: Icon(
                          Icons.call,
                          size: 20,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: AppDecor.tile(),
            child: Row(
              children: [
                const Icon(
                  Icons.storefront_outlined,
                  size: 16,
                  color: AppColors.secondary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Pickup Scheduled', style: AppText.bodyStrong),
                ),
                Text(
                  formatPickupSlot(order.pickupTime),
                  style: AppText.bodyStrong.copyWith(color: AppColors.primary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The four-step progress row: Received, Packing, Ready, Done.
class _PipelineCard extends StatelessWidget {
  const _PipelineCard({required this.status});

  final OrderStatus status;

  static const List<String> _labels = ['Received', 'Packing', 'Ready', 'Done'];
  static const List<IconData> _icons = [
    Icons.check,
    Icons.inventory_2_outlined,
    Icons.shopping_bag_outlined,
    Icons.task_alt,
  ];

  /// Position of the current step, counting from 0.
  int get _currentStep {
    switch (status) {
      case OrderStatus.newOrder:
        return 0;
      case OrderStatus.preparing:
        return 1;
      case OrderStatus.ready:
        return 2;
      case OrderStatus.completed:
      case OrderStatus.cancelled:
        return 3;
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = _currentStep;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: AppDecor.card(),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'LIVE PIPELINE',
                  style: AppText.caps.copyWith(color: AppColors.textPrimary),
                ),
              ),
              Text(
                'Step ${current + 1} of ${_labels.length}',
                style: AppText.label.copyWith(color: AppColors.primary),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < _labels.length; i++)
                Expanded(
                  child: _PipelineStep(
                    label: _labels[i],
                    icon: _icons[i],
                    reached: i <= current,
                    isCurrent: i == current,
                    lineBefore: i == 0 ? null : i <= current,
                    lineAfter: i == _labels.length - 1 ? null : i < current,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PipelineStep extends StatelessWidget {
  const _PipelineStep({
    required this.label,
    required this.icon,
    required this.reached,
    required this.isCurrent,
    required this.lineBefore,
    required this.lineAfter,
  });

  final String label;
  final IconData icon;

  /// This step is done or in progress.
  final bool reached;
  final bool isCurrent;

  /// Whether the connecting line on each side is green. Null means the step
  /// is at the end of the row and has no line on that side.
  final bool? lineBefore;
  final bool? lineAfter;

  Widget _line(bool? filled) {
    return Expanded(
      child: Container(
        height: 2,
        color: filled == null
            ? Colors.transparent
            : (filled ? AppColors.primary : AppColors.surfaceHigh),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            _line(lineBefore),
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: reached ? AppColors.primary : AppColors.surfaceHigh,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 16,
                color: reached ? Colors.white : AppColors.textSecondary,
              ),
            ),
            _line(lineAfter),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: AppText.label.copyWith(
            color: isCurrent
                ? AppColors.primary
                : (reached ? AppColors.textPrimary : AppColors.textSecondary),
          ),
        ),
      ],
    );
  }
}

/// Replaces the pipeline for an order the shop rejected.
class _CancelledCard extends StatelessWidget {
  const _CancelledCard({required this.order});

  final ShopOrder order;

  @override
  Widget build(BuildContext context) {
    final reason = order.cancelReason;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.cancel_outlined, size: 20, color: AppColors.error),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Order cancelled',
                  style: AppText.subtitle.copyWith(
                    color: AppColors.onErrorContainer,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  (reason == null || reason.isEmpty)
                      ? 'The customer was told this order was cancelled.'
                      : 'Reason: $reason. The customer was told.',
                  style: AppText.body.copyWith(color: AppColors.textPrimary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Order Packing Checklist with payment method and total underneath.
class _ChecklistCard extends StatelessWidget {
  const _ChecklistCard({required this.order, required this.onToggle});

  final ShopOrder order;
  final void Function(int index, bool packed) onToggle;

  @override
  Widget build(BuildContext context) {
    // Items can only be ticked while the order is being prepared.
    final canTick = order.status == OrderStatus.preparing;
    final allDone = order.status == OrderStatus.ready ||
        order.status == OrderStatus.completed;

    var hint = '';
    if (order.status == OrderStatus.newOrder) {
      hint = 'Start preparing to tick items off.';
    } else if (order.status == OrderStatus.preparing) {
      hint = 'Tick each item as you pack it.';
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: AppDecor.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.checklist, size: 18, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Order Packing Checklist',
                  style: AppText.subtitle,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMid,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${allDone ? order.itemCount : order.packedCount} / '
                  '${order.itemCount}',
                  style: AppText.label,
                ),
              ),
            ],
          ),
          if (hint.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(hint, style: AppText.body),
          ],
          const SizedBox(height: 8),
          for (var i = 0; i < order.items.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: _ChecklistRow(
                item: order.items[i],
                checked: allDone || order.packedIndexes.contains(i),
                onChanged: canTick ? (packed) => onToggle(i, packed) : null,
              ),
            ),
          if (order.items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'This order has no items listed.',
                style: AppText.body,
              ),
            ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: AppDecor.tile(),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('Payment Method', style: AppText.body),
                    ),
                    Text(order.paymentMethod, style: AppText.bodyStrong),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text('Order Total', style: AppText.subtitle),
                    ),
                    Text(
                      formatRs(order.total),
                      style: AppText.title.copyWith(color: AppColors.primary),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChecklistRow extends StatelessWidget {
  const _ChecklistRow({
    required this.item,
    required this.checked,
    required this.onChanged,
  });

  final OrderItem item;
  final bool checked;

  /// Null makes the row read-only.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final toggle = onChanged;

    return Material(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: toggle == null ? null : () => toggle(!checked),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
          child: Row(
            children: [
              Checkbox(
                value: checked,
                activeColor: AppColors.primary,
                onChanged:
                    toggle == null ? null : (value) => toggle(value ?? false),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${item.name} (${item.quantityLabel})',
                      style: AppText.subtitle,
                    ),
                    Text(
                      '${item.quantityLabel} at ${formatRs(item.unitPrice)} '
                      'each',
                      style: AppText.label,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(formatRs(item.lineTotal), style: AppText.bodyStrong),
            ],
          ),
        ),
      ),
    );
  }
}
