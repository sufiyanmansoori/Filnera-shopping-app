class ProductReviewModel {
  const ProductReviewModel({
    required this.id,
    required this.reviewerName,
    required this.rating,
    required this.title,
    required this.comment,
    required this.createdAt,
    this.verified = false,
    this.helpfulCount = 0,
    this.userId = '',
    this.images = const <String>[],
  });

  final String id;
  final String reviewerName;
  final double rating;
  final String title;
  final String comment;
  final DateTime createdAt;
  final bool verified;
  final int helpfulCount;
  final String userId;
  final List<String> images;

  factory ProductReviewModel.fromJson(Map<String, dynamic> json) {
    final user = json['user'];
    final userMap = user is Map ? Map<String, dynamic>.from(user) : null;
    return ProductReviewModel(
      id: (json['id'] ?? json['_id'])?.toString() ?? '',
      reviewerName:
          json['userName']?.toString() ??
          json['user_name']?.toString() ??
          userMap?['name']?.toString() ??
          json['reviewer_name']?.toString() ??
          json['reviewerName']?.toString() ??
          'Verified buyer',
      rating: double.tryParse(json['rating']?.toString() ?? '0') ?? 0,
      title: json['title']?.toString() ?? 'Review',
      comment: json['comment']?.toString() ?? json['review']?.toString() ?? '',
      createdAt:
          DateTime.tryParse(
            json['created_at']?.toString() ??
                json['createdAt']?.toString() ??
                '',
          ) ??
          DateTime.now(),
      verified: json['verified'] as bool? ?? false,
      helpfulCount:
          int.tryParse(
            json['helpful_count']?.toString() ??
                json['helpfulCount']?.toString() ??
                '0',
          ) ??
          0,
      userId:
          json['userId']?.toString() ??
          json['user_id']?.toString() ??
          userMap?['id']?.toString() ??
          '',
      images: (json['images'] as List? ?? const <dynamic>[])
          .map((image) => image.toString())
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'reviewer_name': reviewerName,
    'rating': rating,
    'title': title,
    'comment': comment,
    'created_at': createdAt.toIso8601String(),
    'verified': verified,
    'helpful_count': helpfulCount,
    'user_id': userId,
    'images': images,
  };
}
