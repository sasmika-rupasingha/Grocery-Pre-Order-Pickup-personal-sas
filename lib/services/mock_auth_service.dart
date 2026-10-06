import '../models/app_user.dart';
import '../models/shop_profile.dart';
import 'auth_service.dart';
import 'demo_database.dart';

/// Login against the built-in demo accounts. Used automatically while
/// Firebase is not connected. New accounts work too, until the app restarts.
class MockAuthService implements AuthService {
  MockAuthService(this._db);

  final DemoDatabase _db;

  @override
  bool get isDemo => true;

  AppUser? _findByEmail(String email) {
    final wanted = email.trim().toLowerCase();
    for (final user in _db.users.values) {
      if (user.email.toLowerCase() == wanted) return user;
    }
    return null;
  }

  @override
  Future<AppUser?> restore() async {
    final id = _db.signedInUserId;
    return id == null ? null : _db.users[id];
  }

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
    required UserRole role,
  }) async {
    await Future<void>.delayed(DemoDatabase.latency);
    final user = _findByEmail(email);
    if (user == null || _db.passwords[user.id] != password) {
      throw const AuthFailure('The email or password is not correct.');
    }
    if (user.role != role) throw AuthFailure(wrongSideMessage(user.role));
    _db.signedInUserId = user.id;
    return user;
  }

  @override
  Future<AppUser> register(RegistrationDetails details) async {
    await Future<void>.delayed(DemoDatabase.latency);
    if (_findByEmail(details.email) != null) {
      throw const AuthFailure(
        'An account with this email already exists. Try logging in.',
      );
    }
    final user = AppUser(
      id: _db.newId('user'),
      role: details.role,
      fullName: details.fullName.trim(),
      email: details.email.trim(),
      phoneNumber: details.phoneNumber.trim(),
    );
    _db.users[user.id] = user;
    _db.passwords[user.id] = details.password;
    if (user.isShopOwner) {
      _db.saveShop(
        ShopProfile(
          id: user.id,
          name: details.shopName.trim(),
          address: details.shopAddress.trim(),
          mobile: details.phoneNumber.trim(),
        ),
      );
    }
    _db.signedInUserId = user.id;
    _db.changed();
    return user;
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    await Future<void>.delayed(DemoDatabase.latency);
    // Like Firebase, this does not reveal whether the email has an account.
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await Future<void>.delayed(DemoDatabase.latency);
    final id = _db.signedInUserId;
    if (id == null) throw const AuthFailure('Please log in again.');
    if (_db.passwords[id] != currentPassword) {
      throw const AuthFailure('Your current password is not correct.');
    }
    _db.passwords[id] = newPassword;
  }

  @override
  Future<void> signOut() async {
    _db.signedInUserId = null;
  }
}

/// Shown when someone picks the wrong side on the login screen.
String wrongSideMessage(UserRole actualRole) {
  return actualRole == UserRole.shopOwner
      ? 'This is a shop owner account. Choose "Shop Owner" above and log in '
          'again.'
      : 'This is a customer account. Choose "Customer" above and log in '
          'again.';
}
