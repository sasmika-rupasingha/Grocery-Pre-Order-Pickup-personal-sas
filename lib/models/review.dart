import 'firestore_dates.dart';

/// A customer's rating of a shop after collecting an order, saved in
/// `reviews/{reviewId}`. One order can have one review.
class Review {
  const Review({
    required this.id,
    required this.shopId,
    required this.orderId,
    required this.userId,
    required this.userName,
    required this.rating,
    this.orderNumber = '',
    this.comment = '',
    this.createdAt,
    this.updatedAt,
  });

  /// Firestore document id. Empty for a review that is not saved yet.
  final String id;
  final String shopId;
  final String orderId;
  final String orderNumber;
  final String userId;
  final String userName;

  /// 1 to 5 stars.
  final int rating;
  final String comment;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get hasComment => comment.trim().isNotEmpty;

  /// True when the customer changed the review after posting it.
  bool get wasEdited {
    final created = createdAt;
    final updated = updatedAt;
    if (created == null || updated == null) return false;
    return updated.difference(created).inSeconds > 5;
  }

  Review copyWith({
    String? id,
    int? rating,
    String? comment,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Review(
      id: id ?? this.id,
      shopId: shopId,
      orderId: orderId,
      orderNumber: orderNumber,
      userId: userId,
      userName: userName,
      rating: rating ?? this.rating,
      comment: comment ?? this.comment,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory Review.fromMap(String id, Map<String, dynamic> map) {
    final rating = (map['rating'] as num?)?.toInt() ?? 5;
    return Review(
      id: id,
      shopId: map['shopId'] as String? ?? '',
      orderId: map['orderId'] as String? ?? '',
      orderNumber: map['orderNumber'] as String? ?? '',
      userId: map['userId'] as String? ?? '',
      userName: map['userName'] as String? ?? 'Customer',
      rating: rating < 1 ? 1 : (rating > 5 ? 5 : rating),
      comment: map['comment'] as String? ?? '',
      createdAt: readDate(map['createdAt']),
      updatedAt: readDate(map['updatedAt']),
    );
  }

  /// The dates are left out on purpose: the repository sets them.
  Map<String, dynamic> toMap() {
    return {
      'shopId': shopId,
      'orderId': orderId,
      'orderNumber': orderNumber,
      'userId': userId,
      'userName': userName,
      'rating': rating,
      'comment': comment,
    };
  }
}

/// Average and spread of a shop's reviews.
class RatingSummary {
  const RatingSummary(
      {required this.count, required this.average, required this.perStar});

  factory RatingSummary.of(Iterable<Review> reviews) {
    final perStar = <int, int>{1: 0, 2: 0, 3: 0, 4: 0, 5: 0};
    var total = 0;
    var count = 0;
    for (final review in reviews) {
      perStar[review.rating] = (perStar[review.rating] ?? 0) + 1;
      total += review.rating;
      count++;
    }
    return RatingSummary(
      count: count,
      average: count == 0 ? 0 : total / count,
      perStar: perStar,
    );
  }

  final int count;

  /// 0 when there are no reviews yet.
  final double average;

  /// How many reviews gave 1, 2, 3, 4 and 5 stars.
  final Map<int, int> perStar;

  bool get isEmpty => count == 0;

  /// "4.8", or "New" for a shop nobody has rated yet.
  String get averageLabel => isEmpty ? 'New' : average.toStringAsFixed(1);

  String get countLabel => count == 1 ? '1 review' : '$count reviews';
}
