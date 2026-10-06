import 'package:flutter/material.dart';

import '../../core/customer_theme.dart';
import '../../models/app_user.dart';
import '../../services/app_session.dart';
import '../../services/auth_service.dart';
import '../../services/demo_data.dart';
import '../customer/widgets/common.dart';
import 'auth_widgets.dart';
import 'forgot_password_screen.dart';
import 'signup_screen.dart';

/// Login with email and password (NFR-03).
///
/// The "Shop Owner / Customer" switch from the Figma file chooses which
/// side of the app to open. After a successful login the app's first screen
/// swaps to that side by itself.
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.session,
    this.initialRole = UserRole.customer,
    this.initialEmail = '',
  });

  final AppSession session;
  final UserRole initialRole;
  final String initialEmail;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  late final TextEditingController _email =
      TextEditingController(text: widget.initialEmail);
  final TextEditingController _password = TextEditingController();

  late UserRole _role = widget.initialRole;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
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
      await widget.session.signIn(
        email: _email.text,
        password: _password.text,
        role: _role,
      );
      // Success: the app's first screen now shows the right side and
      // closes this screen.
    } on AuthFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } catch (error) {
      debugPrint('Login failed: $error');
      if (mounted) {
        setState(() => _error = 'Could not log in. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _useDemoAccount(DemoAccount account) {
    setState(() {
      _role = account.user.role;
      _email.text = account.user.email;
      _password.text = kDemoPassword;
      _error = null;
    });
  }

  void _openSignup() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (context) =>
            SignupScreen(session: widget.session, initialRole: _role),
      ),
    );
  }

  void _openForgotPassword() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => ForgotPasswordScreen(
          session: widget.session,
          initialEmail: _email.text.trim(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;

    return AuthScaffold(
      photoAsset: 'assets/images/login.jpg',
      photoFraction: 0.34,
      children: [
        Text('Welcome back !', style: CText.display),
        Text(
          'Sign in to your account',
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
                  controller: _email,
                  style: CText.field,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  autofillHints: const [AutofillHints.email],
                  validator: (value) => validateEmail(value, kEmailPattern),
                  decoration: CDecor.field(
                    hint: 'Email Address',
                    icon: Icons.mail_outline,
                  ),
                ),
                const SizedBox(height: 8),
                PasswordField(
                  controller: _password,
                  onSubmitted: _submit,
                  validator: (value) => (value == null || value.isEmpty)
                      ? 'Enter your password'
                      : null,
                ),
              ],
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _busy ? null : _openForgotPassword,
            child: Text('Forgot password', style: CText.link),
          ),
        ),
        if (error != null) ...[
          AuthErrorBox(error),
          const SizedBox(height: 12),
        ],
        GradientButton(
          label: _role == UserRole.shopOwner ? 'Login as Shop Owner' : 'Login',
          busy: _busy,
          onPressed: _submit,
        ),
        const SizedBox(height: 4),
        AuthSwitchLine(
          question: 'Don’t have an account ?',
          action: 'Sign up',
          onTap: _openSignup,
        ),
        if (widget.session.isDemo) _DemoAccounts(onPick: _useDemoAccount),
      ],
    );
  }
}

/// Shown only while Firebase is not connected: one tap fills in a built-in
/// account so both sides of the app can be tried.
class _DemoAccounts extends StatelessWidget {
  const _DemoAccounts({required this.onPick});

  final ValueChanged<DemoAccount> onPick;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: CColors.tint,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Demo accounts (password: $kDemoPassword)',
            style: CText.poppins(
              12,
              FontWeight.w600,
              color: CColors.deepGreen,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final account in demoAccounts())
                ActionChip(
                  avatar: Icon(
                    account.user.isShopOwner
                        ? Icons.storefront_outlined
                        : Icons.person_outline,
                    size: 16,
                    color: CColors.deepGreen,
                  ),
                  label: Text(
                    account.shop?.name ?? account.user.fullName,
                    style: CText.poppins(12, FontWeight.w500),
                  ),
                  backgroundColor: CColors.surface,
                  side: const BorderSide(color: CColors.line),
                  onPressed: () => onPick(account),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
