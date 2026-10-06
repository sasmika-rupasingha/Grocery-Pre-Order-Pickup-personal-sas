import 'package:flutter/material.dart';

import '../../core/customer_theme.dart';
import '../../services/app_session.dart';
import '../../services/auth_service.dart';
import '../customer/widgets/common.dart';
import 'auth_widgets.dart';

/// Password Recovery: the person enters their email and receives a link for
/// choosing a new password.
///
/// The Figma flow had "Send code", a code screen and a "Change Password"
/// screen. Firebase Authentication sends a secure link instead of a code
/// and shows its own page for the new password, so those two screens became
/// the confirmation shown here after sending.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({
    super.key,
    required this.session,
    this.initialEmail = '',
  });

  final AppSession session;
  final String initialEmail;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  late final TextEditingController _email =
      TextEditingController(text: widget.initialEmail);

  bool _busy = false;
  String? _error;

  /// The address the link was sent to. Null until it has been sent.
  String? _sentTo;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    if (!(_form.currentState?.validate() ?? false)) return;

    final email = _email.text.trim();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.session.auth.sendPasswordReset(email);
      if (mounted) setState(() => _sentTo = email);
    } on AuthFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } catch (error) {
      debugPrint('Password reset failed: $error');
      if (mounted) {
        setState(() => _error = 'Could not send the email. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sentTo = _sentTo;

    return Scaffold(
      backgroundColor: CColors.background,
      appBar: AppBar(
        backgroundColor: CColors.background,
        title: Text(
          'Password Recovery',
          style: CText.poppins(20, FontWeight.w500),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 40, 16, 24),
          child: sentTo == null ? _buildForm() : _buildSent(sentTo),
        ),
      ),
    );
  }

  Widget _buildForm() {
    final error = _error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Forgot Password',
          textAlign: TextAlign.center,
          style: CText.display,
        ),
        const SizedBox(height: 8),
        Text(
          'A fresh start is just ahead,\nregain access to your account.',
          textAlign: TextAlign.center,
          style: CText.poppins(
            15,
            FontWeight.w500,
            color: CColors.textGrey,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 28),
        Form(
          key: _form,
          child: TextFormField(
            controller: _email,
            style: CText.field,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autocorrect: false,
            autofillHints: const [AutofillHints.email],
            onFieldSubmitted: (_) => _submit(),
            validator: (value) => validateEmail(value, kEmailPattern),
            decoration: CDecor.field(
              hint: 'Email Address',
              icon: Icons.mail_outline,
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (error != null) ...[
          AuthErrorBox(error),
          const SizedBox(height: 12),
        ],
        GradientButton(
          label: 'Send reset link',
          busy: _busy,
          onPressed: _submit,
        ),
      ],
    );
  }

  Widget _buildSent(String email) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 96,
            height: 96,
            decoration: const BoxDecoration(
              color: CColors.tint,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.mark_email_read_outlined,
              size: 44,
              color: CColors.deepGreen,
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Check your email',
          textAlign: TextAlign.center,
          style: CText.display,
        ),
        const SizedBox(height: 8),
        Text(
          widget.session.isDemo
              ? 'In demo mode no email is sent. With Firebase connected, a '
                  'link for choosing a new password goes to $email.'
              : 'If $email has an account, a link for choosing a new '
                  'password is on its way. Open it, set your new password, '
                  'then log in here.',
          textAlign: TextAlign.center,
          style: CText.poppins(
            14,
            FontWeight.w400,
            color: CColors.textGrey,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 28),
        GradientButton(
          label: 'Back to Login',
          onPressed: () => Navigator.of(context).pop(),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => setState(() => _sentTo = null),
          child: Text('Use a different email', style: CText.link),
        ),
      ],
    );
  }
}
