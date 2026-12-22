class SellerProfile {
  const SellerProfile({
    required this.id,
    required this.displayName,
    required this.shopName,
    required this.email,
    required this.phone,
    required this.description,
    this.gstNumber = '',
    this.returnPolicy = '',
    this.pickupAddress = '',
  });

  final String id;
  final String displayName;
  final String shopName;
  final String email;
  final String phone;
  final String description;
  final String gstNumber;
  final String returnPolicy;
  final String pickupAddress;

  factory SellerProfile.fromJson(Map<String, dynamic> json) => SellerProfile(
    id: (json['id'] ?? json['_id'])?.toString() ?? '',
    displayName: json['displayName']?.toString() ?? '',
    shopName: json['shopName']?.toString() ?? '',
    email: json['email']?.toString() ?? '',
    phone: json['phone']?.toString() ?? '',
    description: json['description']?.toString() ?? '',
    gstNumber: json['gstNumber']?.toString() ?? '',
    returnPolicy: json['returnPolicy']?.toString() ?? '',
    pickupAddress: json['pickupAddress']?.toString() ?? '',
  );
}

class SellerProduct {
  const SellerProduct({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.imageUrl,
    required this.price,
    required this.compareAtPrice,
    required this.stock,
    required this.isActive,
    this.brand = '',
    this.images = const [],
    this.variants = const [],
  });

  final String id;
  final String name;
  final String description;
  final String category;
  final String imageUrl;
  final double price;
  final double compareAtPrice;
  final int stock;
  final bool isActive;
  final String brand;
  final List<String> images;
  final List<Map<String, dynamic>> variants;

  factory SellerProduct.fromJson(Map<String, dynamic> json) {
    final imageUrl = (json['imageUrl'] ?? json['image_url'])?.toString() ?? '';
    final images = (json['images'] as List? ?? const <dynamic>[])
        .map((image) => image.toString())
        .toList();
    return SellerProduct(
      id: (json['id'] ?? json['_id'])?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      imageUrl: imageUrl.isEmpty && images.isNotEmpty ? images.first : imageUrl,
      price: (json['price'] as num?)?.toDouble() ?? 0,
      compareAtPrice:
          (json['compareAtPrice'] ?? json['originalPrice'] as num?)
              ?.toDouble() ??
          0,
      stock: (json['stock'] as num?)?.toInt() ?? 0,
      isActive: json['isActive'] as bool? ?? true,
      brand: json['brand']?.toString() ?? '',
      images: images.isEmpty && imageUrl.isNotEmpty ? [imageUrl] : images,
      variants: (json['variants'] as List? ?? const <dynamic>[])
          .whereType<Map>()
          .map((variant) => Map<String, dynamic>.from(variant))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'description': description,
    'category': category,
    'imageUrl': imageUrl,
    'price': price,
    'compareAtPrice': compareAtPrice,
    'stock': stock,
    'brand': brand,
    'images': images,
    'variants': variants,
  };
}

class SellerDashboardStats {
  const SellerDashboardStats({
    required this.totalProducts,
    required this.grossOrderValue,
    required this.todayOrderValue,
    required this.pendingOrders,
    this.totalOrders = 0,
  });

  final int totalProducts;
  final double grossOrderValue;
  final double todayOrderValue;
  final int pendingOrders;
  final int totalOrders;

  factory SellerDashboardStats.fromJson(Map<String, dynamic> json) =>
      SellerDashboardStats(
        totalProducts: (json['totalProducts'] as num?)?.toInt() ?? 0,
        grossOrderValue: (json['grossOrderValue'] as num?)?.toDouble() ?? 0,
        todayOrderValue: (json['todayOrderValue'] as num?)?.toDouble() ?? 0,
        pendingOrders: (json['pendingOrders'] as num?)?.toInt() ?? 0,
        totalOrders: (json['totalOrders'] as num?)?.toInt() ?? 0,
      );
}

class SellerOrder {
  const SellerOrder({
    required this.id,
    required this.orderNumber,
    required this.status,
    required this.createdAt,
    required this.estimatedDelivery,
    required this.trackingCode,
    required this.buyerName,
    required this.deliveryAddress,
    required this.items,
    required this.total,
    this.statusHistory = const [],
  });

  final String id;
  final String orderNumber;
  final String status;
  final DateTime? createdAt;
  final DateTime? estimatedDelivery;
  final String trackingCode;
  final String buyerName;
  final String deliveryAddress;
  final List<SellerOrderItem> items;
  final double total;
  final List<Map<String, dynamic>> statusHistory;

  factory SellerOrder.fromJson(Map<String, dynamic> json) {
    final shippingAddress = json['shippingAddress'] is Map
        ? Map<String, dynamic>.from(json['shippingAddress'] as Map)
        : const <String, dynamic>{};
    final items = json['items'] is List
        ? (json['items'] as List)
              .whereType<Map>()
              .map(
                (item) =>
                    SellerOrderItem.fromJson(Map<String, dynamic>.from(item)),
              )
              .toList()
        : <SellerOrderItem>[];
    final addressParts = [
      shippingAddress['house'],
      shippingAddress['city'],
      shippingAddress['state'],
      shippingAddress['pincode'],
    ].whereType<String>().where((part) => part.isNotEmpty).toList();
    return SellerOrder(
      id: (json['id'] ?? json['_id'])?.toString() ?? '',
      orderNumber: json['orderNumber']?.toString() ?? '',
      status: json['status']?.toString() ?? 'confirmed',
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
      estimatedDelivery: DateTime.tryParse(
        json['estimatedDelivery']?.toString() ?? '',
      ),
      trackingCode: json['trackingCode']?.toString() ?? '',
      buyerName: shippingAddress['name']?.toString() ?? 'Customer',
      deliveryAddress: addressParts.join(', '),
      items: items,
      total: (json['total'] as num?)?.toDouble() ?? 0,
      statusHistory: (json['statusHistory'] as List? ?? const <dynamic>[])
          .whereType<Map>()
          .map((event) => Map<String, dynamic>.from(event))
          .toList(),
    );
  }
}

class SellerOrderItem {
  const SellerOrderItem({
    required this.name,
    required this.quantity,
    required this.unitPrice,
  });

  final String name;
  final int quantity;
  final double unitPrice;

  factory SellerOrderItem.fromJson(Map<String, dynamic> json) =>
      SellerOrderItem(
        name: json['productName']?.toString() ?? 'Product',
        quantity: (json['quantity'] as num?)?.toInt() ?? 0,
        unitPrice: (json['unitPrice'] as num?)?.toDouble() ?? 0,
      );
}
