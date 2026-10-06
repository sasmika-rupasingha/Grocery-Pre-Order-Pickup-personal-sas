import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'core/app_theme.dart';
import 'core/customer_theme.dart';
import 'models/app_user.dart';
import 'screens/auth/onboarding_screen.dart';
import 'screens/auth/welcome_screen.dart';
import 'screens/customer/customer_shell.dart';
import 'screens/shop_owner/shop_owner_shell.dart';
import 'services/app_session.dart';
import 'services/auth_service.dart';
import 'services/demo_database.dart';
import 'services/firebase_auth_service.dart';
import 'services/firestore_market_repository.dart';
import 'services/firestore_shop_repository.dart';
import 'services/market_repository.dart';
import 'services/mock_auth_service.dart';
import 'services/mock_market_repository.dart';
import 'services/mock_shop_repository.dart';
import 'services/shop_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final backend = await Backend.create();
  runApp(LocalGroceryApp(backend: backend));
}

/// The three services the app talks to: login, the shop owner side and the
/// customer side.
class Backend {
  const Backend({
    required this.auth,
    required this.shops,
    required this.market,
  });

  final AuthService auth;
  final ShopRepository shops;
  final MarketRepository market;

  /// Uses Firebase when it is set up for this app, and falls back to
  /// in-memory demo data when it is not, so the app can run before the
  /// Firebase project is connected. The screens show a banner in demo mode.
  static Future<Backend> create() async {
    try {
      // If your team uses the generated firebase_options.dart, change this
      // to:
      //   await Firebase.initializeApp(
      //     options: DefaultFirebaseOptions.currentPlatform,
      //   );
      await Firebase.initializeApp();
      return Backend(
        auth: FirebaseAuthService(),
        shops: FirestoreShopRepository(),
        market: FirestoreMarketRepository(),
      );
    } catch (error) {
      debugPrint('Firebase is not configured, using demo data. ($error)');
      // One shared in-memory database, so an order placed as a customer
      // reaches the shop owner side and status changes come back.
      final database = DemoDatabase();
      return Backend(
        auth: MockAuthService(database),
        shops: MockShopRepository(database),
        market: MockMarketRepository(database),
      );
    }
  }
}

class LocalGroceryApp extends StatefulWidget {
  const LocalGroceryApp({super.key, required this.backend});

  final Backend backend;

  @override
  State<LocalGroceryApp> createState() => _LocalGroceryAppState();
}

class _LocalGroceryAppState extends State<LocalGroceryApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final AppSession _session = AppSession(widget.backend.auth);

  /// Who the screens were last built for, to notice logins and logouts.
  String? _shownUserId;

  @override
  void initState() {
    super.initState();
    _session.addListener(_onSessionChanged);
  }

  @override
  void dispose() {
    _session.removeListener(_onSessionChanged);
    _session.dispose();
    super.dispose();
  }

  /// After a login or logout, closes every screen opened on top of the
  /// first one (for example the Login screen, or an order that was open),
  /// so the person lands on the right home screen.
  void _onSessionChanged() {
    final userId = _session.user?.id;
    if (userId == _shownUserId) return;
    _shownUserId = userId;
    _navigatorKey.currentState?.popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _session,
      builder: (context, child) {
        final isOwner = _session.user?.isShopOwner ?? false;
        return MaterialApp(
          title: 'Local Grocery',
          debugShowCheckedModeBanner: false,
          navigatorKey: _navigatorKey,
          // The shop owner screens use the dark green Inter theme from their
          // Figma frames; onboarding, login and the customer screens use
          // the lime green Poppins theme from theirs.
          theme: isOwner ? AppTheme.light() : CustomerTheme.light(),
          home: _StartScreen(session: _session, backend: widget.backend),
        );
      },
    );
  }
}

/// The app's first screen. It shows the side that matches who is logged in:
///
///   nobody       -> onboarding, then Welcome (login and sign up)
///   a customer   -> the customer side
///   a shop owner -> the shop owner side, for the owner's own shop
class _StartScreen extends StatefulWidget {
  const _StartScreen({required this.session, required this.backend});

  final AppSession session;
  final Backend backend;

  @override
  State<_StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<_StartScreen> {
  /// The onboarding pages are shown once each time the app is opened by
  /// someone who is not logged in.
  bool _onboardingDone = false;

  @override
  Widget build(BuildContext context) {
    final session = widget.session;

    return ListenableBuilder(
      listenable: session,
      builder: (context, child) {
        if (session.restoring) return const _SplashScreen();

        final AppUser? user = session.user;
        if (user == null) {
          if (!_onboardingDone) {
            return OnboardingScreen(
              onDone: () => setState(() => _onboardingDone = true),
            );
          }
          return WelcomeScreen(session: session);
        }

        // Someone who has logged in does not need the introduction again
        // after logging out.
        _onboardingDone = true;

        if (user.isShopOwner) {
          return ShopOwnerShell(
            // The key gives each owner fresh screens and data.
            key: ValueKey('owner_${user.id}'),
            repository: widget.backend.shops,
            // One owner has one shop, and the shop uses the owner's id.
            shopId: user.id,
            onLogout: session.signOut,
          );
        }
        return CustomerShell(
          key: ValueKey('customer_${user.id}'),
          repository: widget.backend.market,
          session: session,
          user: user,
        );
      },
    );
  }
}

/// Shown for a moment while the app checks whether someone is logged in.
class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CColors.surface,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: const BoxDecoration(
                gradient: CColors.buttonGradient,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.shopping_basket_outlined,
                size: 48,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 20),
            Text('Local Grocery', style: CText.display),
            const SizedBox(height: 4),
            Text('Pre-order and pickup', style: CText.bodyGrey),
            const SizedBox(height: 24),
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
          ],
        ),
      ),
    );
  }
}
