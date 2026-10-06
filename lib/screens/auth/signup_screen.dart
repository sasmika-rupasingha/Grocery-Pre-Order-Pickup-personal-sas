import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/customer_theme.dart';
import '../../models/app_user.dart';
import '../../services/app_session.dart';
import '../../services/auth_service.dart';
import '../customer/widgets/common.dart';
import 'auth_widgets.dart';
import 'login_screen.dart';

/// Create an account as a customer or as a shop owner.
///
/// The Figma screen asked for email, phone and password. The full name was
/// added because the shop needs to know whose order it is packing, and a
/// shop owner also names their shop, because every shop on the app has its
/// own products and orders.
class SignupScreen extends StatefulWidget {
  const SignupScreen({
    super.key,
    required this.session,
    this.initialRole = UserRole.customer,
  });

  final AppSession session;
  final UserRole initialRole;

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  static final RegExp _phonePattern = RegExp(r'^\+?[0-9]{9,12}$');

  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _shopName = TextEditingController();
  final TextEditingController _shopAddress = TextEditingController();

  late UserRole _role = widget.initialRole;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    _shopName.dispose();
    _shopAddress.dispose();
    super.dispose();
  }

  String? _required(String? value, String message) {
    return (value == null || value.trim().isEmpty) ? message : null;
  }

  String? _validatePhone(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'[\s-]'), '');
    if (digits.isEmpty) return 'Enter your phone number';
    if (!_phonePattern.hasMatch(digits)) {
      return 'Enter a valid phone number, for example 0771234567';
    }
    return null;
  }

  Future<void> _submit() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    if (!(_form.currentState?.validate() ?? false)) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.session.register(
        RegistrationDetails(
          role: _role,
          fullName: _name.text,
          email: _email.text,
          phoneNumber: _phone.text,
          password: _password.text,
          shopName: _shopName.text,
          shopAddress: _shopAddress.text,
        ),
      );
      // Success: the app's first screen now shows the right side and
      // closes this screen.
    } on AuthFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } catch (error) {
      debugPrint('Sign up failed: $error');
      if (mounted) {
        setState(
          () => _error = 'Could not create the account. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openLogin() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (context) => LoginScreen(
          session: widget.session,
          initialRole: _role,
          initialEmail: _email.text.trim(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    final isOwner = _role == UserRole.shopOwner;
    const gap = SizedBox(height: 8);

    return AuthScaffold(
      photoAsset: 'assets/images/signup.jpg',
      photoFraction: 0.26,
      children: [
        Text('Create account', style: CText.display),
        Text(
          isOwner ? 'Open your shop for pre-orders' : 'Quickly create account',
          style: CText.poppins(15, FontWeight.w400, color: CColors.textGrey),
        ),
        const SizedBox(height: 16),
        RoleToggle(
          role: _role,
          onChanged: (role) => setState(() {
            _role = role;
            _error = null;
          }),
        ),
        const SizedBox(height: 12),
        Form(
          key: _form,
          child: AutofillGroup(
            child: Column(
              children: [
                TextFormField(
                  controller: _name,
                  style: CText.field,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.name],
                  inputFormatters: [LengthLimitingTextInputFormatter(60)],
                  validator: (value) => _required(value, 'Enter your name'),
                  decoration: CDecor.field(
                    hint: 'Full name',
                    icon: Icons.person_outline,
                  ),
                ),
                gap,
                TextFormField(
                  controller: _email,
                  style: CText.field,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  autofillHints: const [AutofillHints.email],
                  validator: (value) => validateEmail(value, kEmailPattern),
                  decoration: CDecor.field(
                    hint: 'Email address',
                    icon: Icons.mail_outline,
                  ),
                ),
                gap,
                TextFormField(
                  controller: _phone,
                  style: CText.field,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s-]')),
                    LengthLimitingTextInputFormatter(16),
                  ],
                  validator: _validatePhone,
                  decoration: CDecor.field(
                    hint: 'Phone number',
                    icon: Icons.phone_outlined,
                  ),
                ),
                gap,
                PasswordField(
                  controller: _password,
                  autofillHints: const [AutofillHints.newPassword],
                  textInputAction:
                      isOwner ? TextInputAction.next : TextInputAction.done,
                  onSubmitted: isOwner ? null : _submit,
                  validator: (value) =>
                      (value == null || value.length < kMinPasswordLength)
                          ? 'Use at least $kMinPasswordLength characters'
                          : null,
                ),
                if (isOwner) ...[
                  const SizedBox(height: 16),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Your shop', style: CText.section),
                  ),
                  gap,
                  TextFormField(
                    controller: _shopName,
                    style: CText.field,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    inputFormatters: [LengthLimitingTextInputFormatter(50)],
                    validator: (value) =>
                        _required(value, 'Enter the name of your shop'),
                    decoration: CDecor.field(
                      hint: 'Shop name',
                      icon: Icons.storefront_outlined,
                    ),
                  ),
                  gap,
                  TextFormField(
                    controller: _shopAddress,
                    style: CText.field,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.done,
                    inputFormatters: [LengthLimitingTextInputFormatter(120)],
                    onFieldSubmitted: (_) => _submit(),
                    validator: (value) => _required(
                      value,
                      'Enter the address customers collect from',
                    ),
                    decoration: CDecor.field(
                      hint: 'Shop address',
                      icon: Icons.location_on_outlined,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Opening hours, pickup slots and products are set up '
                    'after you sign up.',
                    style: CText.caption,
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (error != null) ...[
          AuthErrorBox(error),
          const SizedBox(height: 12),
        ],
        GradientButton(
          label: isOwner ? 'Sign up and open shop' : 'Sign up',
          busy: _busy,
          onPressed: _submit,
        ),
        const SizedBox(height: 4),
        AuthSwitchLine(
          question: 'Already have an account ?',
          action: 'Login',
          onTap: _openLogin,
        ),
      ],
    );
  }
}
