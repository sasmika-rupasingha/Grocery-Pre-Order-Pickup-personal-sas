import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../models/shop_profile.dart';
import 'auth_service.dart';
import 'mock_auth_service.dart' show wrongSideMessage;

/// Real login with Firebase Authentication (email and password).
///
/// The account itself lives in Firebase Authentication. The person's name,
/// phone number and role are saved in `users/{userId}`, and a shop owner's
/// shop in `shops/{userId}`.
class FirebaseAuthService implements AuthService {
  FirebaseAuthService({FirebaseAuth? auth, FirebaseFirestore? firestore})
      : _auth = auth ?? FirebaseAuth.instance,
        _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  static const Duration _timeout = Duration(seconds: 12);

  DocumentReference<Map<String, dynamic>> _userDoc(String id) =>
      _db.collection('users').doc(id);

  DocumentReference<Map<String, dynamic>> _shopDoc(String id) =>
      _db.collection('shops').doc(id);

  @override
  bool get isDemo => false;

  @override
  Future<AppUser?> restore() async {
    try {
      // The first event says whether someone is still logged in from the
      // last time the app was open.
      final user = await _auth.authStateChanges().first.timeout(_timeout);
      if (user == null) return null;
      return await _loadProfile(user, fallbackRole: UserRole.customer);
    } catch (error) {
      debugPrint('Restoring the session failed: $error');
      return null;
    }
  }

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
    required UserRole role,
  }) async {
    final User user;
    try {
      final result = await _auth
          .signInWithEmailAndPassword(email: email.trim(), password: password)
          .timeout(_timeout);
      user = result.user!;
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_message(error));
    } catch (error) {
      debugPrint('signIn failed: $error');
      throw const AuthFailure(
        'Could not log in. Check your internet connection and try again.',
      );
    }

    final AppUser profile;
    try {
      profile = await _loadProfile(user, fallbackRole: role);
    } catch (error) {
      debugPrint('Loading the profile failed: $error');
      await _auth.signOut();
      throw const AuthFailure(
        'Logged in, but your profile could not be loaded. Check your '
        'internet connection and try again.',
      );
    }
    if (profile.role != role) {
      await _auth.signOut();
      throw AuthFailure(wrongSideMessage(profile.role));
    }
    return profile;
  }

  @override
  Future<AppUser> register(RegistrationDetails details) async {
    final User user;
    try {
      final result = await _auth
          .createUserWithEmailAndPassword(
            email: details.email.trim(),
            password: details.password,
          )
          .timeout(_timeout);
      user = result.user!;
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(_message(error));
    } catch (error) {
      debugPrint('register failed: $error');
      throw const AuthFailure(
        'Could not create the account. Check your internet connection and '
        'try again.',
      );
    }

    final profile = AppUser(
      id: user.uid,
      role: details.role,
      fullName: details.fullName.trim(),
      email: details.email.trim(),
      phoneNumber: details.phoneNumber.trim(),
    );

    try {
      final batch = _db.batch();
      final data = profile.toProfileMap();
      data['createdAt'] = FieldValue.serverTimestamp();
      batch.set(_userDoc(user.uid), data, SetOptions(merge: true));
      if (profile.isShopOwner) {
        batch.set(
          _shopDoc(user.uid),
          _newShop(
            user.uid,
            name: details.shopName,
            address: details.shopAddress,
            mobile: details.phoneNumber,
          ),
          SetOptions(merge: true),
        );
      }
      await batch.commit().timeout(_timeout);
      await user.updateDisplayName(profile.fullName);
    } catch (error) {
      // The account exists but its details were not saved. Logging in again
      // repairs this (see _loadProfile), so the person is told to do that.
      debugPrint('Saving the new profile failed: $error');
      await _auth.signOut();
      throw const AuthFailure(
        'Your account was created, but your details could not be saved. '
        'Check your internet connection, then log in to finish.',
      );
    }
    return profile;
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim()).timeout(_timeout);
    } on FirebaseAuthException catch (error) {
      // Not saying "no such account" keeps other people's emails private.
      if (error.code == 'user-not-found') return;
      throw AuthFailure(_message(error));
    } catch (error) {
      debugPrint('sendPasswordReset failed: $error');
      throw const AuthFailure(
        'Could not send the email. Check your internet connection and try '
        'again.',
      );
    }
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      throw const AuthFailure('Please log in again.');
    }
    try {
      // Firebase only changes a password right after the person has proved
      // who they are, so the current password is checked first.
      await user
          .reauthenticateWithCredential(
            EmailAuthProvider.credential(
              email: email,
              password: currentPassword,
            ),
          )
          .timeout(_timeout);
      await user.updatePassword(newPassword).timeout(_timeout);
    } on FirebaseAuthException catch (error) {
      if (error.code == 'wrong-password' ||
          error.code == 'invalid-credential') {
        throw const AuthFailure('Your current password is not correct.');
      }
      throw AuthFailure(_message(error));
    } catch (error) {
      debugPrint('changePassword failed: $error');
      throw const AuthFailure(
        'Could not change the password. Check your internet connection and '
        'try again.',
      );
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();

  /// Reads `users/{userId}`. An account with no document yet (for example
  /// one created in the Firebase console) gets one with [fallbackRole].
  Future<AppUser> _loadProfile(
    User user, {
    required UserRole fallbackRole,
  }) async {
    final snapshot = await _userDoc(user.uid).get().timeout(_timeout);
    final data = snapshot.data();
    if (data != null && data['role'] is String) {
      return AppUser.fromMap(user.uid, data);
    }

    final profile = AppUser(
      id: user.uid,
      role: fallbackRole,
      fullName: data?['fullName'] as String? ?? user.displayName ?? '',
      email: data?['email'] as String? ?? user.email ?? '',
      phoneNumber: data?['phoneNumber'] as String? ?? '',
    );
    await _userDoc(user.uid)
        .set(profile.toProfileMap(), SetOptions(merge: true))
        .timeout(_timeout);
    if (profile.isShopOwner) {
      final shop = await _shopDoc(user.uid).get().timeout(_timeout);
      if (!shop.exists) {
        await _shopDoc(user.uid)
            .set(_newShop(user.uid, name: '', address: '', mobile: ''))
            .timeout(_timeout);
      }
    }
    return profile;
  }

  Map<String, dynamic> _newShop(
    String ownerId, {
    required String name,
    required String address,
    required String mobile,
  }) {
    final shop = ShopProfile(
      id: ownerId,
      name: name.trim().isEmpty ? 'My Grocery Shop' : name.trim(),
      address: address.trim(),
      mobile: mobile.trim(),
    );
    return shop.toMap()
      ..['ownerId'] = ownerId
      ..['createdAt'] = FieldValue.serverTimestamp();
  }

  /// Turns Firebase's error codes into plain sentences.
  String _message(FirebaseAuthException error) {
    switch (error.code) {
      case 'invalid-email':
        return 'That email address does not look right.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
      case 'invalid-login-credentials':
        return 'The email or password is not correct.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'email-already-in-use':
        return 'An account with this email already exists. Try logging in.';
      case 'weak-password':
        return 'Choose a stronger password of at least '
            '$kMinPasswordLength characters.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a few minutes and try again.';
      case 'network-request-failed':
        return 'No internet connection. Please try again when you are '
            'online.';
      case 'operation-not-allowed':
        return 'Email and password login is not switched on in the Firebase '
            'console yet.';
      case 'requires-recent-login':
        return 'Please log out, log in again, and then retry.';
    }
    debugPrint('Unhandled auth error: ${error.code} ${error.message}');
    return 'Something went wrong (${error.code}). Please try again.';
  }
}
