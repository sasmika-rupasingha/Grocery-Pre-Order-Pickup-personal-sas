import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import 'auth_service.dart';

/// Who is logged in on this phone.
///
/// The app's first screen listens to this: nobody logged in shows the
/// onboarding and login screens, a customer gets the customer side and a
/// shop owner gets the shop owner side.
class AppSession extends ChangeNotifier {
  AppSession(this.auth) {
    _restore();
  }

  final AuthService auth;

  /// Null when nobody is logged in.
  AppUser? user;

  /// True while the app checks whether someone is still logged in.
  bool restoring = true;

  bool get isDemo => auth.isDemo;

  Future<void> _restore() async {
    user = await auth.restore();
    restoring = false;
    notifyListeners();
  }

  /// Throws [AuthFailure] with a message to show when it fails.
  Future<void> signIn({
    required String email,
    required String password,
    required UserRole role,
  }) async {
    user = await auth.signIn(email: email, password: password, role: role);
    notifyListeners();
  }

  /// Throws [AuthFailure] with a message to show when it fails.
  Future<void> register(RegistrationDetails details) async {
    user = await auth.register(details);
    notifyListeners();
  }

  Future<void> signOut() async {
    try {
      await auth.signOut();
    } catch (error) {
      debugPrint('signOut failed: $error');
    }
    user = null;
    notifyListeners();
  }
}
