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
    });

    expect(product.id, 'product-1');
    expect(product.compareAtPrice, 30);
    expect(product.toJson()['stock'], 7);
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
