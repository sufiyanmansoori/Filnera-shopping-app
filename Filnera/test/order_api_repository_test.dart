import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:filnera/core/network/api_client.dart';
import 'package:filnera/features/orders/data/models/order_model.dart';
import 'package:filnera/features/orders/data/repositories/order_api_repository.dart';

class _FakeOrderApiClient extends ApiClient {
  _FakeOrderApiClient(this.body);

  final Map<String, dynamic> body;
  String? requestedPath;
  Map<String, dynamic>? postedData;

  @override
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    requestedPath = path;
    return Response(
      requestOptions: RequestOptions(path: path),
      data: body,
    );
  }

  @override
  Future<Response> post(String path, {dynamic data}) async {
    requestedPath = path;
    if (data is Map) postedData = Map<String, dynamic>.from(data);
    return Response(
      requestOptions: RequestOptions(path: path),
      data: body,
    );
  }
}

void main() {
  test('parses Stripe payment state on an order', () {
    final order = OrderModel.fromJson({
      'id': 'order-1',
      'userId': 'user-1',
      'status': 'pending_payment',
      'createdAt': '2026-12-21T08:00:00.000Z',
      'total': 725,
      'items': const [],
      'shippingAddress': '',
      'trackingCode': '',
      'paymentMethod': 'stripe',
      'paymentStatus': 'pending',
    });

    expect(order.paymentMethod, 'stripe');
    expect(order.paymentStatus, 'pending');
    expect(order.status, 'pending_payment');
  });

  test('submits checkout and parses order timeline and items', () async {
    final apiClient = _FakeOrderApiClient({
      'success': true,
      'data': {
        'order': {
          'id': 'order-1',
          'orderNumber': 'FLN-20261207-ABC123',
          'status': 'confirmed',
          'createdAt': '2026-12-07T08:00:00.000Z',
          'estimatedDelivery': '2026-12-12T08:00:00.000Z',
          'total': 725,
          'trackingCode': 'TRK-ABC123',
          'shippingAddress': {
            'house': '12 Main Street',
            'city': 'Springfield',
            'state': 'CA',
            'pincode': '90210',
          },
          'items': [
            {
              'productId': 'product-1',
              'productName': 'Wireless Headphones',
              'productImage': 'https://example.test/headphones.png',
              'unitPrice': 725,
              'quantity': 1,
              'variant': 'Default',
              'seller': 'Filnera Store',
            },
          ],
          'statusHistory': [
            {
              'status': 'confirmed',
              'message': 'Your order has been confirmed.',
              'at': '2026-12-07T08:00:00.000Z',
            },
          ],
          'notifications': [
            {
              'channel': 'email',
              'status': 'sent',
              'destination': 'customer@example.test',
            },
          ],
        },
        'notifications': [],
      },
    });
    final repository = OrderApiRepository(apiClient: apiClient);

    final order = await repository.placeOrder(
      items: [
        {'productId': 'product-1', 'quantity': 1},
      ],
      shippingAddress: {'name': 'Customer', 'phone': '+15555550123'},
      buyNow: true,
    );

    expect(apiClient.requestedPath, '/orders');
    expect(apiClient.postedData?['buyNow'], isTrue);
    expect(order.orderNumber, 'FLN-20261207-ABC123');
    expect(order.estimatedDelivery, DateTime.parse('2026-12-12T08:00:00.000Z'));
    expect(order.shippingAddress, '12 Main Street, Springfield, CA, 90210');
    expect(order.items.single.productName, 'Wireless Headphones');
    expect(order.items.single.price, 725);
    expect(order.statusHistory.single['status'], 'confirmed');
    expect(order.notifications.single['status'], 'sent');
  });

  test(
    'retries failed order notifications through the authenticated API',
    () async {
      final apiClient = _FakeOrderApiClient({
        'success': true,
        'data': {
          'id': 'order-1',
          'orderNumber': 'FLN-TEST',
          'status': 'confirmed',
          'createdAt': '2026-12-07T08:00:00.000Z',
          'total': 725,
          'items': [],
          'notifications': [
            {'channel': 'email', 'status': 'sent'},
          ],
        },
      });

      final order = await OrderApiRepository(apiClient: apiClient)
          .retryNotifications('order-1');

      expect(apiClient.requestedPath, '/orders/order-1/notifications/retry');
      expect(order.notifications.single['status'], 'sent');
    },
  );

  test('shows only the latest notification result for each channel', () async {
    final apiClient = _FakeOrderApiClient({
      'success': true,
      'data': {
        'id': 'order-1',
        'createdAt': '2026-12-07T08:00:00.000Z',
        'notifications': [
          {'channel': 'email', 'status': 'failed'},
          {'channel': 'sms', 'status': 'skipped'},
          {'channel': 'email', 'status': 'sent'},
          {'channel': 'sms', 'status': 'failed'},
        ],
      },
    });

    final order = await OrderApiRepository(apiClient: apiClient)
        .fetchOrder('order-1');

    expect(order.latestCustomerNotifications, [
      {'channel': 'email', 'status': 'sent'},
      {'channel': 'sms', 'status': 'failed'},
    ]);
  });
}
