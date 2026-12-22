import 'package:filnera/features/products/data/models/product_model.dart';
import 'package:filnera/features/products/data/models/product_variant_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses MongoDB product variants and average ratings', () {
    final product = ProductModel.fromJson({
      '_id': 'product-1',
      'name': 'Shirt',
      'price': 500,
      'avgRating': 4.5,
      'reviewCount': 12,
      'variants': [
        {
          '_id': 'variant-1',
          'sku': 'SHIRT-BLUE-M',
          'size': 'M',
          'color': 'Blue',
          'price': 550,
          'stock': 3,
          'imageUrl': 'https://example.test/blue-shirt.png',
        },
      ],
      'highlights': ['Cotton'],
      'specifications': {'Fabric': 'Cotton'},
    });

    expect(product.id, 'product-1');
    expect(product.avgRating, 4.5);
    expect(product.reviewCount, 12);
    expect(product.highlights, ['Cotton']);
    expect(product.specifications['Fabric'], 'Cotton');
    expect(product.variants.single.displayName, 'M / Blue');
    expect(product.variants.single.priceFor(product.price), 550);
    expect(product.variants.single.stock, 3);
  });

  test('keeps older price-delta variant payloads compatible', () {
    final variant = ProductVariantModel.fromJson({
      'id': 'variant-old',
      'name': 'Large',
      'price_delta': 25,
      'stock': 2,
    });

    expect(variant.priceFor(500), 525);
    expect(variant.displayName, 'Large');
  });
}
