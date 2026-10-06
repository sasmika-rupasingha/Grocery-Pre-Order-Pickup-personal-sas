import 'package:flutter/material.dart';

import '../../core/customer_theme.dart';
import '../customer/widgets/common.dart';
import 'auth_widgets.dart';

class _Page {
  const _Page(this.asset, this.title, this.text, this.icon);

  final String asset;
  final String title;
  final String text;
  final IconData icon;
}

/// The three introduction pages from the Figma file (Buy Grocery, Easy
/// Pickup, Enjoy Quality Food) with Skip and Next.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onDone});

  /// Called when the person taps Skip or "Get Started".
  final VoidCallback onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const List<_Page> _pages = [
    _Page(
      'assets/images/onboarding1.jpg',
      'Buy Grocery',
      'Fresh groceries from the small shops near you, at your fingertips.',
      Icons.shopping_cart_outlined,
    ),
    _Page(
      'assets/images/onboarding2.jpg',
      'Easy Pickup',
      'Pre-order, choose a pickup time and collect without the queue.',
      Icons.schedule,
    ),
    _Page(
      'assets/images/onboarding3.jpg',
      'Enjoy Quality Food',
      'See what is in stock before you leave home, every time.',
      Icons.restaurant_outlined,
    ),
  ];

  final PageController _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    _controller.nextPage(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _index == _pages.length - 1;
    final bottom = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      backgroundColor: CColors.surface,
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _controller,
              itemCount: _pages.length,
              onPageChanged: (index) => setState(() => _index = index),
              itemBuilder: (context, index) {
                final page = _pages[index];
                return Column(
                  children: [
                    Expanded(
                      flex: 11,
                      child: SizedBox(
                        width: double.infinity,
                        child: AuthPhoto(
                          asset: page.asset,
                          fallbackIcon: page.icon,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 6,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(32, 28, 32, 0),
                        child: Column(
                          children: [
                            Text(
                              page.title,
                              textAlign: TextAlign.center,
                              style: CText.poppins(25, FontWeight.w700),
                            ),
                            const SizedBox(height: 12),
                            Flexible(
                              child: Text(
                                page.text,
                                textAlign: TextAlign.center,
                                overflow: TextOverflow.fade,
                                style: CText.poppins(
                                  17,
                                  FontWeight.w400,
                                  color: const Color(0xFF6E6A6A),
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < _pages.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: i == _index ? 22 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: i == _index ? CColors.deepGreen : CColors.neutral,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ],
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(24, 16, 24, 20 + bottom),
            child: SizedBox(
              height: 56,
              child: isLast
                  ? GradientButton(
                      label: 'Get Started',
                      onPressed: widget.onDone,
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton(
                          onPressed: widget.onDone,
                          child: Text(
                            'Skip',
                            style: CText.poppins(
                              18,
                              FontWeight.w700,
                              color: const Color(0xFF938F8F),
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _next,
                          child: Text(
                            'Next',
                            style: CText.poppins(
                              18,
                              FontWeight.w700,
                              color: CColors.primaryDark,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
