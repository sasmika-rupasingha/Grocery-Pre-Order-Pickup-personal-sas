import '../models/app_user.dart';

/// Thrown when logging in, registering or changing a password fails, with a
/// message that is safe to show to the person using the app.
class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// What a new account needs. Shop owners also give their shop's details,
/// which become the `shops/{userId}` document.
class RegistrationDetails {
  const RegistrationDetails({
    required this.role,
    required this.fullName,
    required this.email,
    required this.phoneNumber,
    required this.password,
    this.shopName = '',
    this.shopAddress = '',
  });

  final UserRole role;
  final String fullName;
  final String email;
  final String phoneNumber;
  final String password;
  final String shopName;
  final String shopAddress;
}

/// Login, registration and passwords (NFR-03: protect user and order
/// information from unauthorized access).
///
/// The screens use this class only, so they work the same with Firebase
/// Authentication (FirebaseAuthService) and with the built-in demo accounts
/// (MockAuthService).
abstract class AuthService {
  /// True when the accounts are in-memory demo accounts.
  bool get isDemo;

  /// The person who was still logged in when the app started, or null.
  Future<AppUser?> restore();

  /// Logs in. [role] is the side chosen on the login screen; an account that
  /// belongs to the other side is refused with a message saying so.
  Future<AppUser> signIn({
    required String email,
    required String password,
    required UserRole role,
  });

  /// Creates the account, and the shop for a shop owner, then logs in.
  Future<AppUser> register(RegistrationDetails details);

  /// Emails a link for choosing a new password.
  Future<void> sendPasswordReset(String email);

  /// Changes the password of the logged-in person after checking the
  /// current one.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  Future<void> signOut();
}

final RegExp kEmailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Shortest password accepted (Firebase's own minimum is 6).
const int kMinPasswordLength = 6;
