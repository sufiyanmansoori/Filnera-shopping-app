class ProductVariantModel {
  const ProductVariantModel({
    required this.id,
    required this.name,
    required this.sku,
    required this.priceDelta,
    required this.stock,
    required this.imageUrl,
    this.attributes = const <String, String>{},
    this.price,
    this.size = '',
    this.color = '',
  });

  final String id;
  final String name;
  final String sku;
  final double priceDelta;
  final int stock;
  final String imageUrl;
  final Map<String, String> attributes;
  final double? price;
  final String size;
  final String color;

  String get displayName {
    final label = [size, color].where((value) => value.isNotEmpty).join(' / ');
    return label.isEmpty ? name : label;
  }

  double priceFor(double basePrice) => price ?? basePrice + priceDelta;

  factory ProductVariantModel.fromJson(Map<String, dynamic> json) {
    final rawPrice = json['price'];
    final parsedPrice = rawPrice == null
        ? null
        : double.tryParse(rawPrice.toString());
    final id = (json['id'] ?? json['_id'])?.toString() ?? '';
    final size = json['size']?.toString() ?? '';
    final color = json['color']?.toString() ?? '';
    final sku = json['sku']?.toString() ?? '';
    final name =
        json['name']?.toString() ??
        [size, color].where((value) => value.isNotEmpty).join(' / ');
    return ProductVariantModel(
      id: id,
      name: name.isEmpty ? (sku.isEmpty ? 'Variant' : sku) : name,
      sku: sku,
      priceDelta:
          double.tryParse(
            json['price_delta']?.toString() ??
                json['priceDelta']?.toString() ??
                '0',
          ) ??
          0,
      price: parsedPrice,
      stock: int.tryParse(json['stock']?.toString() ?? '0') ?? 0,
      imageUrl:
          json['image_url']?.toString() ?? json['imageUrl']?.toString() ?? '',
      attributes:
          (json['attributes'] as Map<String, dynamic>? ??
                  const <String, dynamic>{})
              .map((key, value) => MapEntry(key, value?.toString() ?? '')),
      size: size,
      color: color,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    '_id': id,
    'name': name,
    'sku': sku,
    'price_delta': priceDelta,
    if (price != null) 'price': price,
    'stock': stock,
    'image_url': imageUrl,
    'size': size,
    'color': color,
    'attributes': attributes,
  };
}
