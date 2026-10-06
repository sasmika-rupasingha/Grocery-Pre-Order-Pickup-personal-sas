import 'product.dart';

/// One product in the cart with how many the customer wants.
class CartLine {
  const CartLine({required this.product, required this.quantity});

  final Product product;
  final int quantity;

  double get lineTotal => product.price * quantity;

  /// True when the shop can still supply this line as it is.
  bool get canOrder =>
      product.isAvailable && product.stock > 0 && quantity <= product.stock;

  /// Why this line cannot be ordered, or null when it is fine.
  String? get problem {
    if (!product.isAvailable) return 'No longer sold by this shop';
    if (product.stock <= 0) return 'Out of stock';
    if (quantity > product.stock) {
      return 'Only ${product.stock} left. Reduce the quantity';
    }
    return null;
  }
}

/// The key of a pickup slot: the shop and the slot's start time.
/// Saved as the id of `pickupSlots/{id}` so two phones booking the same
/// slot at the same moment are counted correctly.
String pickupSlotId(String shopId, DateTime start) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${shopId}_${start.year}${two(start.month)}${two(start.day)}'
      '${two(start.hour)}${two(start.minute)}';
}
