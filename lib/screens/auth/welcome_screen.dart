import 'package:flutter/material.dart';

import '../../core/customer_theme.dart';
import '../../services/app_session.dart';
import '../customer/widgets/common.dart';
import 'auth_widgets.dart';
import 'login_screen.dart';
import 'signup_screen.dart';

/// First screen for someone who is not logged in: create an account or
/// log in. Shown after the onboarding pages.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, required this.session});

  final AppSession session;

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (context) => screen),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      photoAsset: 'assets/images/welcome.jpg',
      photoFraction: 0.55,
      showBack: false,
      children: [
        Text('Welcome', style: CText.display),
        const SizedBox(height: 4),
        Text(
          'Start your fresh shopping journey,\n'
          'groceries are just a tap away.',
          style: CText.poppins(
            15,
            FontWeight.w500,
            color: CColors.textGrey,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 28),
        GradientButton(
          label: 'Create an account',
          icon: Icons.person_add_alt_1_outlined,
          onPressed: () => _open(context, SignupScreen(session: session)),
        ),
        const SizedBox(height: 12),
        SoftButton(
          label: 'Log in',
          color: CColors.text,
          onPressed: () => _open(context, LoginScreen(session: session)),
        ),
        const SizedBox(height: 12),
        Text(
          'One app for customers and shop owners.',
          textAlign: TextAlign.center,
          style: CText.caption,
        ),
        if (session.isDemo) ...[
          const SizedBox(height: 16),
          const DemoModeNote(),
        ],
      ],
    );
  }
}

/// Explains that the app is running on demo data (Firebase not connected).
class DemoModeNote extends StatelessWidget {
  const DemoModeNote({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: CColors.tint,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 18, color: CColors.deepGreen),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Demo data. Firebase is not connected yet, so accounts and '
              'orders are lost when the app restarts.',
              style: CText.poppins(
                12,
                FontWeight.w500,
                color: CColors.deepGreen,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
