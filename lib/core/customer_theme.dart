import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/shop_order.dart';

/// Colour tokens taken from the customer screens of the Figma file
/// (Authentication, Customer Shopping Flow, Pickup, Orders and Reviews).
class CColors {
  CColors._();

  /// The lime green of prices, links and the end of the button gradient.
  static const primary = Color(0xFF6CC51D);

  /// The lighter green the button gradient starts with.
  static const primaryLight = Color(0xFFAEDC81);

  /// Darker green for text that must stay readable on white.
  static const primaryDark = Color(0xFF28B446);
  static const deepGreen = Color(0xFF398426);

  /// Pale green behind selected slots, avatars and the product photo.
  static const tint = Color(0xFFEBFFD7);
  static const tintSoft = Color(0xFFF2FFE6);

  static const background = Color(0xFFF4F5F9);
  static const surface = Color(0xFFFFFFFF);
  static const line = Color(0xFFEBEBEB);

  static const text = Color(0xFF000000);
  static const textGrey = Color(0xFF868889);
  static const textSoft = Color(0xFF62727A);
  static const link = Color(0xFF407EC7);

  /// Red of the swipe-to-delete panel in the cart.
  static const danger = Color(0xFFEF574B);
  static const dangerDark = Color(0xFFC2534B);
  static const dangerLight = Color(0xFFDF928D);
  static const dangerTint = Color(0xFFFFE9E7);

  static const amber = Color(0xFFE8AD41);
  static const amberTint = Color(0xFFFFF3D9);
  static const amberText = Color(0xFF8A5A00);

  /// Blue status badge from the Order History screen.
  static const infoTint = Color(0xFFBBDEFB);
  static const infoText = Color(0xFF2F5D82);

  static const star = Color(0xFFFFC107);
  static const reviewBar = Color(0xFF5E9169);
  static const neutral = Color(0xFFD9D9D9);

  /// Pastel circles behind product photos, as on the Order History screen.
  static const pastels = <Color>[
    Color(0xFFD2FFD0),
    Color(0xFFFEE1ED),
    Color(0xFFFCFFD9),
    Color(0xFFE6F2FF),
    Color(0xFFFFE9D6),
    Color(0xFFEDE4FF),
  ];

  /// A pastel that stays the same for the same text (product or shop id).
  static Color pastelFor(String seed) {
    var hash = 0;
    for (final unit in seed.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return pastels[hash % pastels.length];
  }

  static const buttonGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [primaryLight, primary],
  );

  static const logoutGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [dangerLight, dangerDark],
  );
}

/// Text styles of the customer screens (Poppins).
class CText {
  CText._();

  static TextStyle poppins(
    double size,
    FontWeight weight, {
    Color color = CColors.text,
    double? height,
  }) {
    return GoogleFonts.poppins(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
    );
  }

  /// "Welcome back !" style screen headings.
  static final TextStyle display = poppins(25, FontWeight.w600);

  /// Screen titles in the top bar.
  static final TextStyle appBar = poppins(18, FontWeight.w500);

  /// "Categories", "Featured products" section headings.
  static final TextStyle section = poppins(18, FontWeight.w600);

  /// Product and shop names.
  static final TextStyle title = poppins(15, FontWeight.w600);

  static final TextStyle body = poppins(13, FontWeight.w400, height: 1.45);

  static final TextStyle bodyGrey =
      poppins(13, FontWeight.w400, color: CColors.textGrey, height: 1.45);

  /// Field text and hints.
  static final TextStyle field = poppins(15, FontWeight.w500);

  /// Prices and small green labels.
  static final TextStyle price =
      poppins(12, FontWeight.w500, color: CColors.primaryDark);

  /// Grey unit labels, captions, timestamps.
  static final TextStyle caption =
      poppins(12, FontWeight.w500, color: CColors.textGrey);

  /// Tiny labels: category names, chips.
  static final TextStyle tiny =
      poppins(10, FontWeight.w500, color: CColors.textGrey);

  static final TextStyle button =
      poppins(15, FontWeight.w600, color: Colors.white);

  static final TextStyle link =
      poppins(13, FontWeight.w500, color: CColors.link);
}

class CDecor {
  CDecor._();

  static const List<BoxShadow> softShadow = [
    BoxShadow(color: Color(0x0F000000), offset: Offset(0, 2), blurRadius: 8),
  ];

  /// White rounded card used across the customer screens.
  static BoxDecoration card(
      {double radius = 12, Color color = CColors.surface}) {
    return BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      boxShadow: softShadow,
    );
  }

  /// White field with a grey icon, as on the Login and Sign up screens.
  static InputDecoration field({
    required String hint,
    IconData? icon,
    Widget? suffix,
    Color fill = CColors.surface,
  }) {
    OutlineInputBorder border(Color color, [double width = 1]) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: color == Colors.transparent
            ? BorderSide.none
            : BorderSide(color: color, width: width),
      );
    }

    return InputDecoration(
      hintText: hint,
      hintStyle: CText.field.copyWith(color: CColors.textGrey),
      prefixIcon:
          icon == null ? null : Icon(icon, size: 22, color: CColors.textGrey),
      suffixIcon: suffix,
      filled: true,
      fillColor: fill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      border: border(Colors.transparent),
      enabledBorder: border(Colors.transparent),
      focusedBorder: border(CColors.primary, 1.5),
      errorBorder: border(CColors.danger),
      focusedErrorBorder: border(CColors.danger, 1.5),
      errorStyle: CText.poppins(11, FontWeight.w500, color: CColors.danger),
      errorMaxLines: 2,
    );
  }
}

/// How an order status is shown to a customer. The shop owner side uses its
/// own wording (NEW, PREPARING...), the customer sees what it means for them.
class CStatus {
  const CStatus(
      this.label, this.headline, this.background, this.foreground, this.icon);

  /// Badge text: PENDING, PREPARING, READY...
  final String label;

  /// One sentence for cards and banners.
  final String headline;
  final Color background;
  final Color foreground;
  final IconData icon;

  static CStatus of(OrderStatus status) {
    switch (status) {
      case OrderStatus.newOrder:
        return const CStatus(
          'PENDING',
          'Waiting for the shop to accept',
          CColors.amberTint,
          CColors.amberText,
          Icons.hourglass_top_rounded,
        );
      case OrderStatus.preparing:
        return const CStatus(
          'PREPARING',
          'Accepted. The shop is preparing your order',
          CColors.infoTint,
          CColors.infoText,
          Icons.inventory_2_outlined,
        );
      case OrderStatus.ready:
        return const CStatus(
          'READY',
          'Ready for pickup',
          CColors.primary,
          Colors.white,
          Icons.shopping_bag_outlined,
        );
      case OrderStatus.completed:
        return const CStatus(
          'COMPLETED',
          'Collected',
          CColors.neutral,
          CColors.textSoft,
          Icons.check_circle_outline,
        );
      case OrderStatus.cancelled:
        return const CStatus(
          'CANCELLED',
          'Cancelled',
          CColors.dangerTint,
          CColors.dangerDark,
          Icons.cancel_outlined,
        );
    }
  }
}

class CustomerTheme {
  CustomerTheme._();

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: CColors.primary,
      brightness: Brightness.light,
    ).copyWith(
      primary: CColors.primary,
      onPrimary: Colors.white,
      secondary: CColors.primaryDark,
      error: CColors.danger,
      surface: CColors.surface,
      onSurface: CColors.text,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: CColors.background,
    );

    return base.copyWith(
      // Only the font family name is taken from google_fonts (see AppTheme).
      textTheme: base.textTheme.apply(
        fontFamily: GoogleFonts.poppins().fontFamily,
        bodyColor: CColors.text,
        displayColor: CColors.text,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: CColors.surface,
        foregroundColor: CColors.text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: CText.appBar,
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: CColors.surface,
        surfaceTintColor: Colors.transparent,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: CColors.primary,
      ),
    );
  }
}
