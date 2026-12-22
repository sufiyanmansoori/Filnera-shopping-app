import 'package:dio/dio.dart';
import 'package:filnera/core/network/api_client.dart';
import 'package:filnera/features/checkout/data/stripe_checkout_repository.dart';
import 'package:filnera/features/orders/data/repositories/order_api_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakePaymentApiClient extends ApiClient {
  _FakePaymentApiClient(this.body);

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
  test('reads Stripe availability from the backend', () async {
    final client = _FakePaymentApiClient({
      'success': true,
      'data': {'stripeEnabled': true},
    });

    final enabled = await StripeCheckoutRepository(apiClient: client)
        .isStripeEnabled();

    expect(enabled, isTrue);
    expect(client.requestedPath, '/payments/config');
  });

  test('creates a checkout session using the order API contract', () async {
    final client = _FakePaymentApiClient({
      'success': true,
      'data': {
        'checkoutUrl': 'https://checkout.stripe.com/c/pay/cs_test_session',
        'sessionId': 'cs_test_session',
        'order': {'id': 'order-123'},
      },
    });

    final session = await StripeCheckoutRepository(apiClient: client)
        .createCheckout(
          items: const [
            {'productId': 'product-1', 'quantity': 1},
          ],
          shippingAddress: const {'name': 'Customer'},
          buyNow: false,
          smsOptIn: true,
          couponCode: 'SAVE10',
        );

    expect(session.orderId, 'order-123');
    expect(session.sessionId, 'cs_test_session');
    expect(client.requestedPath, '/payments/checkout');
    expect(client.postedData?['smsOptIn'], isTrue);
    expect(client.postedData?['couponCode'], 'SAVE10');
  });

  test(
    'sends the coupon code to the order API for server-side validation',
    () async {
      final client = _FakePaymentApiClient({
        'success': true,
        'data': {
          'order': {'id': 'order-123', 'total': 475, 'items': []},
        },
      });

      await OrderApiRepository(apiClient: client).placeOrder(
        items: const [
          {'productId': 'product-1', 'quantity': 1},
        ],
        shippingAddress: const {'name': 'Customer'},
        couponCode: 'SAVE10',
      );

      expect(client.requestedPath, '/orders');
      expect(client.postedData?['couponCode'], 'SAVE10');
    },
  );
}
