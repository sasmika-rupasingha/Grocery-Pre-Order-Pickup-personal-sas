/// Which side of the app an account uses. [value] is what is saved in
/// Firestore (`users/{userId}.role`).
enum UserRole {
  customer('customer', 'Customer'),
  shopOwner('shop_owner', 'Shop Owner');

  const UserRole(this.value, this.label);

  final String value;
  final String label;

  static UserRole fromValue(String? value) {
    return value == UserRole.shopOwner.value
        ? UserRole.shopOwner
        : UserRole.customer;
  }
}

/// A logged-in person, saved in `users/{userId}`.
///
/// Shop owners and customers share this document. The shop owner screens
/// read the same `fullName`, `email`, `phoneNumber` and `photoUrl` fields
/// through `OwnerProfile`.
class AppUser {
  const AppUser({
    required this.id,
    required this.role,
    this.fullName = '',
    this.email = '',
    this.phoneNumber = '',
    this.photoUrl,
    this.favourites = const <String>[],
    this.searchHistory = const <String>[],
  });

  final String id;
  final UserRole role;
  final String fullName;
  final String email;
  final String phoneNumber;

  /// Either a web link, or a small photo stored as a `data:` URI.
  final String? photoUrl;

  /// Ids of the products the customer marked with the heart.
  final List<String> favourites;

  /// What the customer searched for, newest first.
  final List<String> searchHistory;

  bool get isShopOwner => role == UserRole.shopOwner;

  /// One owner has one shop, and the shop uses the owner's id.
  String? get shopId => isShopOwner ? id : null;

  /// "Nimasha Perera" -> "Nimasha". Falls back to "there" for greetings.
  String get firstName {
    final trimmed = fullName.trim();
    if (trimmed.isEmpty) return 'there';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  /// "Nimasha Perera" -> "NP".
  String get initials {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    final first = parts.first[0];
    final last = parts.length > 1 ? parts.last[0] : '';
    return (first + last).toUpperCase();
  }

  AppUser copyWith({
    String? fullName,
    String? email,
    String? phoneNumber,
    String? photoUrl,
    bool removePhoto = false,
    List<String>? favourites,
    List<String>? searchHistory,
  }) {
    return AppUser(
      id: id,
      role: role,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      photoUrl: removePhoto ? null : (photoUrl ?? this.photoUrl),
      favourites: favourites ?? this.favourites,
      searchHistory: searchHistory ?? this.searchHistory,
    );
  }

  factory AppUser.fromMap(String id, Map<String, dynamic> map) {
    List<String> texts(String key) {
      final raw = map[key] as List<dynamic>? ?? const <dynamic>[];
      return raw.whereType<String>().toList();
    }

    return AppUser(
      id: id,
      role: UserRole.fromValue(map['role'] as String?),
      fullName: map['fullName'] as String? ?? '',
      email: map['email'] as String? ?? '',
      phoneNumber: map['phoneNumber'] as String? ?? '',
      photoUrl: map['photoUrl'] as String?,
      favourites: texts('favourites'),
      searchHistory: texts('searchHistory'),
    );
  }

  /// The personal details only. Favourites and search history are saved by
  /// their own actions so one cannot overwrite the other.
  Map<String, dynamic> toProfileMap() {
    return {
      'fullName': fullName,
      'email': email,
      'phoneNumber': phoneNumber,
      'photoUrl': photoUrl,
      'role': role.value,
      if (isShopOwner) 'shopId': id,
    };
  }
}
