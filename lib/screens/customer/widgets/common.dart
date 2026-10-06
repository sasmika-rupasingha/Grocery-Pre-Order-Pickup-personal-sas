import 'package:flutter/material.dart';

import '../../../core/customer_theme.dart';
import '../../../models/shop_order.dart';
import '../../shop_owner/widgets/product_image.dart';

/// The green gradient button from the Figma file ("Login", "Add to cart",
/// "Checkout"). Shows a spinner and ignores taps while [busy].
class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.height = 56,
    this.gradient = CColors.buttonGradient,
  });

  final String label;

  /// Null shows the button greyed out.
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;
  final double height;
  final Gradient gradient;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          height: height,
          decoration: BoxDecoration(
            gradient: onPressed == null ? null : gradient,
            color: onPressed == null ? CColors.neutral : null,
            borderRadius: BorderRadius.circular(8),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: enabled ? onPressed : null,
            child: Center(
              child: busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            label,
                            style: onPressed == null
                                ? CText.button.copyWith(color: CColors.textSoft)
                                : CText.button,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (icon != null) ...[
                          const SizedBox(width: 10),
                          Icon(
                            icon,
                            size: 20,
                            color: onPressed == null
                                ? CColors.textSoft
                                : Colors.white,
                          ),
                        ],
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// White outlined button used for the second choice on a screen
/// ("Back to Home", "Contact").
class SoftButton extends StatelessWidget {
  const SoftButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.height = 56,
    this.color = CColors.primaryDark,
    this.background = CColors.surface,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: background,
          foregroundColor: color,
          side: const BorderSide(color: CColors.line),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          textStyle: CText.button,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: CText.button.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// White top bar with a centred title, as on every customer screen opened
/// from a tab.
class CAppBar extends StatelessWidget implements PreferredSizeWidget {
  const CAppBar({super.key, required this.title, this.actions});

  final String title;
  final List<Widget>? actions;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: Text(title, style: CText.appBar),
      actions: actions,
    );
  }
}

/// The minus / number / plus control used on product cards, Product
/// Details and the cart.
class QtyStepper extends StatelessWidget {
  const QtyStepper({
    super.key,
    required this.quantity,
    required this.onChanged,
    this.max,
    this.large = false,
  });

  final int quantity;
  final ValueChanged<int> onChanged;

  /// The plus button is greyed out at this amount (the stock on the shelf).
  final int? max;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final atMax = max != null && quantity >= max!;
    final side = large ? 48.0 : 40.0;

    Widget button(IconData icon, String tooltip, VoidCallback? onTap) {
      return SizedBox(
        width: side,
        height: side,
        child: IconButton(
          tooltip: tooltip,
          padding: EdgeInsets.zero,
          onPressed: onTap,
          icon: Icon(
            icon,
            size: large ? 22 : 20,
            color: onTap == null ? CColors.neutral : CColors.primaryDark,
          ),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button(
          quantity <= 1 ? Icons.delete_outline : Icons.remove,
          quantity <= 1 ? 'Remove from cart' : 'One less',
          () => onChanged(quantity - 1),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(minWidth: large ? 36 : 28),
          child: Text(
            '$quantity',
            textAlign: TextAlign.center,
            style: CText.poppins(large ? 18 : 14, FontWeight.w500),
          ),
        ),
        button(
          Icons.add,
          atMax ? 'No more in stock' : 'One more',
          atMax ? null : () => onChanged(quantity + 1),
        ),
      ],
    );
  }
}

/// Order status badge. Every status has its own colour and wording so the
/// stages are easy to tell apart (usability issue 05).
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status});

  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final look = CStatus.of(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: look.background,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(look.icon, size: 13, color: look.foreground),
          const SizedBox(width: 4),
          Text(
            look.label,
            style: CText.poppins(11, FontWeight.w600, color: look.foreground),
          ),
        ],
      ),
    );
  }
}

/// Icon for a product category, shown when a product has no photo and in
/// the Categories row.
IconData categoryIcon(String category) {
  switch (category) {
    case 'Rice & Grains':
      return Icons.rice_bowl_outlined;
    case 'Dairy & Eggs':
      return Icons.egg_outlined;
    case 'Bakery':
      return Icons.bakery_dining_outlined;
    case 'Produce':
      return Icons.eco_outlined;
    case 'Beverages':
      return Icons.local_drink_outlined;
    case 'Snacks':
      return Icons.cookie_outlined;
    case 'Household':
      return Icons.cleaning_services_outlined;
  }
  return Icons.shopping_basket_outlined;
}

/// A product photo. Without a photo it shows the category icon on a pastel
/// circle, like the product circles in the Figma file.
class ProductPhoto extends StatelessWidget {
  const ProductPhoto({
    super.key,
    required this.imageUrl,
    required this.seed,
    required this.category,
    this.size = 84,
    this.dimmed = false,
  });

  final String? imageUrl;

  /// Text that picks the pastel colour, normally the product id.
  final String seed;
  final String category;
  final double size;

  /// Fades the picture, used for out-of-stock products.
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    final hasPhoto = url != null && url.isNotEmpty;

    final Widget picture;
    if (hasPhoto) {
      picture = ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.18),
        child: ProductImage(
          imageUrl: url,
          iconSize: size * 0.4,
          dimmed: dimmed,
          placeholderIcon: categoryIcon(category),
        ),
      );
    } else {
      picture = DecoratedBox(
        decoration: BoxDecoration(
          color: CColors.pastelFor(seed),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Icon(
            categoryIcon(category),
            size: size * 0.46,
            color: CColors.textSoft,
          ),
        ),
      );
    }

    return SizedBox(
      width: size,
      height: size,
      child:
          hasPhoto || !dimmed ? picture : Opacity(opacity: 0.5, child: picture),
    );
  }
}

/// Round badge with a shop's initial, used wherever a shop is named.
class ShopAvatar extends StatelessWidget {
  const ShopAvatar({super.key, required this.name, this.size = 40});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: CColors.tint,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: trimmed.isEmpty
          ? Icon(Icons.storefront_outlined,
              size: size * 0.5, color: CColors.deepGreen)
          : Text(
              trimmed[0].toUpperCase(),
              style: CText.poppins(
                size * 0.44,
                FontWeight.w700,
                color: CColors.deepGreen,
              ),
            ),
    );
  }
}

/// Five stars. With [onChanged] the stars can be tapped to choose a rating.
class StarRow extends StatelessWidget {
  const StarRow({
    super.key,
    required this.rating,
    this.size = 16,
    this.onChanged,
  });

  final num rating;
  final double size;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final change = onChanged;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var star = 1; star <= 5; star++)
          if (change == null)
            Icon(
              rating >= star
                  ? Icons.star_rounded
                  : (rating >= star - 0.5
                      ? Icons.star_half_rounded
                      : Icons.star_outline_rounded),
              size: size,
              color: CColors.star,
            )
          else
            IconButton(
              tooltip: star == 1 ? '1 star' : '$star stars',
              onPressed: () => change(star),
              iconSize: size,
              icon: Icon(
                rating >= star
                    ? Icons.star_rounded
                    : Icons.star_outline_rounded,
                color: CColors.star,
              ),
            ),
      ],
    );
  }
}

/// Section heading with an optional link on the right
/// ("Featured products", "See all").
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.linkLabel, this.onLinkTap});

  final String title;
  final String? linkLabel;
  final VoidCallback? onLinkTap;

  @override
  Widget build(BuildContext context) {
    final link = linkLabel;
    return Row(
      children: [
        Expanded(child: Text(title, style: CText.section)),
        if (link != null && onLinkTap != null)
          TextButton(
            onPressed: onLinkTap,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  link,
                  style: CText.poppins(
                    13,
                    FontWeight.w600,
                    color: CColors.primaryDark,
                  ),
                ),
                const Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: CColors.primaryDark,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Friendly message for an empty list, with an optional button.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final label = actionLabel;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: const BoxDecoration(
                color: CColors.tint,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 44, color: CColors.deepGreen),
            ),
            const SizedBox(height: 20),
            Text(title, style: CText.section, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(message, style: CText.bodyGrey, textAlign: TextAlign.center),
            if (label != null && onAction != null) ...[
              const SizedBox(height: 20),
              SizedBox(
                width: 220,
                child: GradientButton(label: label, onPressed: onAction),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Centred spinner shown while the first data is loading.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: CircularProgressIndicator(),
      ),
    );
  }
}

/// A label and a value on one line, used in order summaries. A long label
/// or a long value wraps onto a second line instead of running off the edge.
class SummaryRow extends StatelessWidget {
  const SummaryRow({
    super.key,
    required this.label,
    required this.value,
    this.strong = false,
  });

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(label, style: strong ? CText.section : CText.caption),
          ),
          const SizedBox(width: 16),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 190),
            child: Text(
              value,
              textAlign: TextAlign.right,
              style:
                  strong ? CText.section : CText.poppins(13, FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}
