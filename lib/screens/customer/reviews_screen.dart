import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/customer_theme.dart';
import '../../core/formatters.dart';
import '../../models/review.dart';
import '../../models/shop_order.dart';
import '../../services/customer_store.dart';
import 'customer_nav.dart';
import 'widgets/common.dart';
import 'widgets/filter_chips.dart';

enum _Filter { all, withComment, mine }

/// Reviews of one shop.
///
/// Follows the Figma screen: the average with the bar for each star count,
/// "Write a review", the filter row and "Recent reviews". A customer can
/// review a shop once for each order they collected from it, and can edit
/// or delete their own reviews.
class ReviewsScreen extends StatefulWidget {
  const ReviewsScreen({super.key, required this.nav, required this.shopId});

  final CustomerNav nav;
  final String shopId;

  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> {
  _Filter _filter = _Filter.all;

  CustomerNav get _nav => widget.nav;
  CustomerStore get _store => widget.nav.store;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CColors.background,
      appBar: const CAppBar(title: 'Reviews'),
      body: ListenableBuilder(
        listenable: _store,
        builder: (context, child) {
          final userId = _store.user.id;
          final all = _store.reviewsOfShop(widget.shopId);
          final summary = RatingSummary.of(all);
          final commented = all.where((review) => review.hasComment).toList();
          final mine = all.where((review) => review.userId == userId).toList();
          final reviewable = _store.reviewableOrders(widget.shopId);

          final List<Review> shown;
          switch (_filter) {
            case _Filter.all:
              shown = all;
            case _Filter.withComment:
              shown = commented;
            case _Filter.mine:
              shown = mine;
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                _store.shopName(widget.shopId),
                style: CText.poppins(16, FontWeight.w700),
              ),
              const SizedBox(height: 8),
              _SummaryCard(summary: summary),
              const SizedBox(height: 12),
              _WriteRow(
                initials: _store.user.initials,
                enabled: reviewable.isNotEmpty,
                onTap: () => showReviewSheet(
                  context,
                  nav: _nav,
                  order: reviewable.first,
                ),
              ),
              const SizedBox(height: 16),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    CFilterChip(
                      label: 'All (${all.length})',
                      selected: _filter == _Filter.all,
                      onTap: () => setState(() => _filter = _Filter.all),
                    ),
                    const SizedBox(width: 8),
                    CFilterChip(
                      label: 'With comments (${commented.length})',
                      selected: _filter == _Filter.withComment,
                      onTap: () =>
                          setState(() => _filter = _Filter.withComment),
                    ),
                    const SizedBox(width: 8),
                    CFilterChip(
                      label: 'Mine (${mine.length})',
                      selected: _filter == _Filter.mine,
                      onTap: () => setState(() => _filter = _Filter.mine),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text('Recent reviews', style: CText.section),
              const SizedBox(height: 8),
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Text(
                    all.isEmpty
                        ? 'No reviews yet. Be the first after you collect '
                            'an order from this shop.'
                        : 'No reviews match this filter.',
                    textAlign: TextAlign.center,
                    style: CText.bodyGrey,
                  ),
                ),
              for (final review in shown)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _ReviewCard(
                    nav: _nav,
                    review: review,
                    isMine: review.userId == userId,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary});

  final RatingSummary summary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: CDecor.card(radius: 8),
      child: Row(
        children: [
          SizedBox(
            width: 104,
            child: Column(
              children: [
                Text(
                  summary.isEmpty ? '–' : summary.averageLabel,
                  style: CText.poppins(32, FontWeight.w700),
                ),
                StarRow(rating: summary.average, size: 16),
                const SizedBox(height: 4),
                Text(
                  summary.countLabel,
                  style: CText.poppins(13, FontWeight.w500),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              children: [
                for (var star = 5; star >= 1; star--)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 14,
                          child: Text(
                            '$star',
                            style: CText.poppins(12, FontWeight.w500),
                          ),
                        ),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(5),
                            child: LinearProgressIndicator(
                              minHeight: 9,
                              value: summary.isEmpty
                                  ? 0
                                  : (summary.perStar[star] ?? 0) /
                                      summary.count,
                              backgroundColor: CColors.neutral,
                              color: CColors.reviewBar,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 30,
                          child: Text(
                            '${summary.perStar[star] ?? 0}',
                            textAlign: TextAlign.right,
                            style: CText.poppins(13, FontWeight.w500),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WriteRow extends StatelessWidget {
  const _WriteRow({
    required this.initials,
    required this.enabled,
    required this.onTap,
  });

  final String initials;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: CColors.surface,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: CColors.tint,
                child: Text(
                  initials,
                  style: CText.poppins(
                    16,
                    FontWeight.w700,
                    color: CColors.textSoft,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Write a review',
                      style: CText.poppins(
                        15,
                        FontWeight.w700,
                        color: enabled ? CColors.text : CColors.textGrey,
                      ),
                    ),
                    Text(
                      enabled
                          ? 'Share your experience'
                          : 'You can review this shop after collecting an '
                              'order from it',
                      style: CText.caption,
                    ),
                  ],
                ),
              ),
              if (enabled)
                const Icon(Icons.chevron_right, color: CColors.textGrey),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.nav,
    required this.review,
    required this.isMine,
  });

  final CustomerNav nav;
  final Review review;
  final bool isMine;

  @override
  Widget build(BuildContext context) {
    final created = review.createdAt;
    final name = review.userName.trim();
    final busy = nav.store.isBusy(review.id);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
      decoration: CDecor.card(radius: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: CColors.pastelFor(review.userId),
                child: Text(
                  name.isEmpty ? '?' : name[0].toUpperCase(),
                  style: CText.poppins(
                    14,
                    FontWeight.w700,
                    color: CColors.textSoft,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isMine ? '$name (you)' : name,
                      style: CText.poppins(14, FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Row(
                      children: [
                        StarRow(rating: review.rating, size: 14),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${created == null ? 'Just now' : timeAgo(created)}'
                            '${review.wasEdited ? ' · edited' : ''}',
                            style: CText.tiny.copyWith(fontSize: 11),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (isMine)
                PopupMenuButton<String>(
                  tooltip: 'Edit or delete your review',
                  enabled: !busy,
                  icon: const Icon(Icons.more_vert, color: CColors.textGrey),
                  onSelected: (choice) {
                    if (choice == 'edit') {
                      showReviewSheet(context, nav: nav, existing: review);
                    } else {
                      nav.actions.deleteReview(context, review);
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                )
              else
                const SizedBox(width: 8),
            ],
          ),
          if (review.hasComment)
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 8, 8, 0),
              child: Text(review.comment.trim(), style: CText.body),
            ),
        ],
      ),
    );
  }
}

/// Opens the sheet for rating a shop. Pass [order] for a new review of that
/// collected order, or [existing] to change a review.
Future<void> showReviewSheet(
  BuildContext context, {
  required CustomerNav nav,
  ShopOrder? order,
  Review? existing,
}) {
  assert(order != null || existing != null);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) =>
        _ReviewSheet(nav: nav, order: order, existing: existing),
  );
}

class _ReviewSheet extends StatefulWidget {
  const _ReviewSheet({required this.nav, this.order, this.existing});

  final CustomerNav nav;
  final ShopOrder? order;
  final Review? existing;

  @override
  State<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends State<_ReviewSheet> {
  static const List<String> _words = [
    '',
    'Poor',
    'Fair',
    'Good',
    'Very good',
    'Excellent',
  ];

  late int _rating = widget.existing?.rating ?? 0;
  late final TextEditingController _comment = TextEditingController(
    text: widget.existing?.comment ?? '',
  );
  bool _saving = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_rating == 0 || _saving) return;
    final store = widget.nav.store;
    final existing = widget.existing;
    final order = widget.order;

    final Review review;
    if (existing != null) {
      review = existing.copyWith(
        rating: _rating,
        comment: _comment.text.trim(),
      );
    } else {
      review = Review(
        id: '',
        shopId: order!.shopId,
        orderId: order.id,
        orderNumber: order.orderNumber,
        userId: store.user.id,
        userName:
            store.user.fullName.isEmpty ? 'Customer' : store.user.fullName,
        rating: _rating,
        comment: _comment.text.trim(),
      );
    }

    setState(() => _saving = true);
    final saved = await widget.nav.actions.saveReview(context, review);
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop();
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.nav.store;
    final shopId = widget.existing?.shopId ?? widget.order?.shopId ?? '';
    final orderNumber =
        widget.existing?.orderNumber ?? widget.order?.orderNumber ?? '';
    final keyboard = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + keyboard),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.existing == null ? 'Rate your pickup' : 'Edit review',
                textAlign: TextAlign.center,
                style: CText.section,
              ),
              Text(
                '${store.shopName(shopId)}'
                '${orderNumber.isEmpty ? '' : ' · Order #$orderNumber'}',
                textAlign: TextAlign.center,
                style: CText.caption,
              ),
              const SizedBox(height: 8),
              Center(
                child: StarRow(
                  rating: _rating,
                  size: 36,
                  onChanged: (value) => setState(() => _rating = value),
                ),
              ),
              Text(
                _rating == 0 ? 'Tap a star to rate' : _words[_rating],
                textAlign: TextAlign.center,
                style: CText.poppins(
                  13,
                  FontWeight.w600,
                  color: _rating == 0 ? CColors.textGrey : CColors.deepGreen,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _comment,
                style: CText.body,
                minLines: 3,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                inputFormatters: [LengthLimitingTextInputFormatter(400)],
                decoration: CDecor.field(
                  hint: 'How was the pickup? (optional)',
                  fill: CColors.background,
                ).copyWith(hintStyle: CText.bodyGrey),
              ),
              const SizedBox(height: 16),
              GradientButton(
                label: widget.existing == null ? 'Post review' : 'Save changes',
                busy: _saving,
                onPressed: _rating == 0 ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
