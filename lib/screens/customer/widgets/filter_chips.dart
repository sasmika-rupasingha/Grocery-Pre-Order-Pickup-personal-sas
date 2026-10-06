import 'package:flutter/material.dart';

import '../../../core/customer_theme.dart';

/// One choice in a row of filters ("All", "Active", "Completed"). The
/// selected one turns pale green, as on the Order History screen.
class CFilterChip extends StatelessWidget {
  const CFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(
        label,
        style: CText.poppins(
          12,
          selected ? FontWeight.w600 : FontWeight.w500,
          color: selected ? CColors.deepGreen : CColors.text,
        ),
      ),
      selected: selected,
      showCheckmark: false,
      selectedColor: CColors.tint,
      backgroundColor: CColors.surface,
      side: BorderSide(color: selected ? CColors.primary : CColors.line),
      onSelected: (_) => onTap(),
    );
  }
}
