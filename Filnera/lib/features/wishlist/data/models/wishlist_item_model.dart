class WishlistItemModel {
  const WishlistItemModel({
    required this.id,
    required this.productId,
    required this.productName,
    required this.productImage,
    required this.price,
    required this.category,
    required this.rating,
  });

  final String id;
  final String productId;
  final String productName;
  final String productImage;
  final double price;
  final String category;
  final double rating;

  factory WishlistItemModel.fromJson(Map<String, dynamic> json) {
    final productId =
        (json['productId'] ?? json['product_id'] ?? json['id'] ?? json['_id'])
            ?.toString() ??
        '';
    return WishlistItemModel(
      id: (json['wishlistItemId'] ?? json['id'] ?? productId).toString(),
      productId: productId,
      productName:
          json['productName']?.toString() ??
          json['product_name']?.toString() ??
          json['name']?.toString() ??
          'Product',
      productImage:
          json['productImage']?.toString() ??
          json['product_image']?.toString() ??
          json['image_url']?.toString() ??
          json['imageUrl']?.toString() ??
          '',
      price: _number(json['price']),
      category: json['category']?.toString() ?? '',
      rating: _number(
        json['avgRating'] ?? json['avg_rating'] ?? json['rating'],
      ),
    );
  }

  static double _number(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'productId': productId,
    'productName': productName,
    'productImage': productImage,
    'price': price,
    'category': category,
    'rating': rating,
  };
}
