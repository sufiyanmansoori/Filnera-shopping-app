import 'package:filnera/features/seller/data/models/seller_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('seller product maps API document into an editable product', () {
    final product = SellerProduct.fromJson({
      '_id': 'product-1',
      'name': 'Desk lamp',
      'description': 'LED lamp',
      'category': 'Home',
      'imageUrl': 'https://storage.example.com/lamp.jpg',
      'price': 25,
      'compareAtPrice': 30,
      'stock': 7,
      'isActive': true,
      'brand': 'Filnera Home',
      'images': [
        'https://storage.example.com/lamp.jpg',
        'https://storage.example.com/lamp-side.jpg',
      ],
      'variants': [
        {'size': 'M', 'color': 'Black', 'price': 27, 'stock': 3},
      ],
    });

    expect(product.id, 'product-1');
    expect(product.compareAtPrice, 30);
    expect(product.toJson()['stock'], 7);
    expect(product.brand, 'Filnera Home');
    expect(product.images, hasLength(2));
    expect(product.variants.single['color'], 'Black');
  });

  test('seller profile includes the saved settings fields', () {
    final profile = SellerProfile.fromJson({
      'id': 'seller-1',
      'displayName': 'Shop owner',
      'shopName': 'Filnera Home',
      'phone': '+911234567890',
      'description': 'Home goods',
      'gstNumber': 'GST-123',
      'returnPolicy': 'Returns accepted within 7 days.',
      'pickupAddress': 'Bengaluru',
    });

    expect(profile.gstNumber, 'GST-123');
    expect(profile.returnPolicy, 'Returns accepted within 7 days.');
    expect(profile.pickupAddress, 'Bengaluru');
  });

  test(
    'seller order parses the filtered seller items and buyer delivery data',
    () {
      final order = SellerOrder.fromJson({
        'id': 'order-1',
        'orderNumber': 'FLN-TEST',
        'status': 'out_for_delivery',
        'createdAt': '2026-12-18T10:00:00.000Z',
        'estimatedDelivery': '2026-12-23T10:00:00.000Z',
        'trackingCode': 'TRK-TEST-001',
        'total': 50,
        'shippingAddress': {
          'name': 'Customer',
          'house': '12 Main Street',
          'city': 'Bengaluru',
          'state': 'Karnataka',
          'pincode': '560001',
        },
        'items': [
          {'productName': 'Desk lamp', 'quantity': 2, 'unitPrice': 25},
        ],
      });

      expect(order.buyerName, 'Customer');
      expect(
        order.deliveryAddress,
        '12 Main Street, Bengaluru, Karnataka, 560001',
      );
      expect(order.items.single.quantity, 2);
      expect(order.total, 50);
      expect(order.status, 'out_for_delivery');
      expect(order.trackingCode, 'TRK-TEST-001');
      expect(
        order.estimatedDelivery,
        DateTime.parse('2026-12-23T10:00:00.000Z'),
      );
    },
  );
}
