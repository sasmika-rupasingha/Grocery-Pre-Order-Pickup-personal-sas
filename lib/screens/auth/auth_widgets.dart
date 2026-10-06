import 'package:flutter/material.dart';

import '../../core/customer_theme.dart';
import '../../models/app_user.dart';

/// A photo from `assets/images/`. If the asset was not added to the project
/// yet, a green gradient with an icon is shown instead, so the screen still
/// works.
class AuthPhoto extends StatelessWidget {
  const AuthPhoto({
    super.key,
    required this.asset,
    this.fallbackIcon = Icons.shopping_basket_outlined,
    this.alignment = Alignment.center,
  });

  final String asset;
  final IconData fallbackIcon;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      asset,
      fit: BoxFit.cover,
      alignment: alignment,
      errorBuilder: (context, error, stackTrace) => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [CColors.primaryLight, CColors.primary],
          ),
        ),
        child: Center(
          child: Icon(fallbackIcon, size: 96, color: Colors.white),
        ),
      ),
    );
  }
}

/// Layout shared by Welcome, Login and Sign up in the Figma file: a photo
/// at the top and a pale rounded sheet with the form over its lower part.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.photoAsset,
    required this.children,
    this.photoFraction = 0.4,
    this.showBack = true,
  });

  final String photoAsset;
  final List<Widget> children;

  /// How much of the screen height the photo takes.
  final double photoFraction;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final photoHeight = media.size.height * photoFraction;
    const overlap = 20.0;

    return Scaffold(
      backgroundColor: CColors.background,
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: photoHeight,
            child: AuthPhoto(asset: photoAsset),
          ),
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final sheetMin =
                    constraints.maxHeight - (photoHeight - overlap);
                return SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(height: photoHeight - overlap),
                      Container(
                        constraints: BoxConstraints(
                          minHeight: sheetMin < 0 ? 0 : sheetMin,
                        ),
                        padding: EdgeInsets.fromLTRB(
                          16,
                          28,
                          16,
                          24 + media.padding.bottom,
                        ),
                        decoration: const BoxDecoration(
                          color: CColors.background,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(16),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: children,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          if (showBack && Navigator.of(context).canPop())
            Positioned(
              top: media.padding.top + 4,
              left: 4,
              child: const _RoundBackButton(),
            ),
        ],
      ),
    );
  }
}

class _RoundBackButton extends StatelessWidget {
  const _RoundBackButton();

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Back',
      style: IconButton.styleFrom(
        backgroundColor: const Color(0xCCFFFFFF),
        foregroundColor: CColors.text,
      ),
      onPressed: () => Navigator.of(context).maybePop(),
      icon: const Icon(Icons.arrow_back),
    );
  }
}

/// The "Shop Owner / Customer" switch from the Login screen.
class RoleToggle extends StatelessWidget {
  const RoleToggle({super.key, required this.role, required this.onChanged});

  final UserRole role;
  final ValueChanged<UserRole> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget option(UserRole value, IconData icon) {
      final selected = value == role;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          label: value.label,
          excludeSemantics: true,
          child: Material(
            color: selected ? CColors.tint : CColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: BorderSide(
                color: selected ? CColors.primary : CColors.line,
                width: selected ? 1.5 : 1,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onChanged(value),
              child: SizedBox(
                height: 48,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      icon,
                      size: 18,
                      color: selected ? CColors.deepGreen : CColors.textGrey,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        value.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CText.poppins(
                          14,
                          selected ? FontWeight.w600 : FontWeight.w400,
                          color: selected ? CColors.deepGreen : CColors.text,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        option(UserRole.shopOwner, Icons.storefront_outlined),
        const SizedBox(width: 10),
        option(UserRole.customer, Icons.person_outline),
      ],
    );
  }
}

/// Password field with the eye button that shows or hides what was typed.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    this.hint = 'Password',
    this.validator,
    this.textInputAction = TextInputAction.done,
    this.onSubmitted,
    this.fill = CColors.surface,
    this.autofillHints = const [AutofillHints.password],
  });

  final TextEditingController controller;
  final String hint;
  final FormFieldValidator<String>? validator;
  final TextInputAction textInputAction;
  final VoidCallback? onSubmitted;
  final Color fill;
  final Iterable<String> autofillHints;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      obscureText: _hidden,
      style: CText.field,
      textInputAction: widget.textInputAction,
      autofillHints: widget.autofillHints,
      validator: widget.validator,
      onFieldSubmitted: (_) => widget.onSubmitted?.call(),
      decoration: CDecor.field(
        hint: widget.hint,
        icon: Icons.lock_outline,
        fill: widget.fill,
        suffix: IconButton(
          tooltip: _hidden ? 'Show password' : 'Hide password',
          onPressed: () => setState(() => _hidden = !_hidden),
          icon: Icon(
            _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
            color: CColors.textGrey,
          ),
        ),
      ),
    );
  }
}

/// Red box with the reason a login or sign up failed.
class AuthErrorBox extends StatelessWidget {
  const AuthErrorBox(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: CColors.dangerTint,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, size: 18, color: CColors.dangerDark),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: CText.poppins(
                12,
                FontWeight.w500,
                color: CColors.dangerDark,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Don't have an account ? Sign up" style line: plain text followed by a
/// tappable word.
class AuthSwitchLine extends StatelessWidget {
  const AuthSwitchLine({
    super.key,
    required this.question,
    required this.action,
    required this.onTap,
  });

  final String question;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            question,
            style: CText.poppins(14, FontWeight.w300),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        TextButton(
          onPressed: onTap,
          child: Text(action, style: CText.poppins(14, FontWeight.w600)),
        ),
      ],
    );
  }
}

String? validateEmail(String? value, RegExp pattern) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return 'Enter your email address';
  if (!pattern.hasMatch(text)) return 'Enter a valid email address';
  return null;
}
