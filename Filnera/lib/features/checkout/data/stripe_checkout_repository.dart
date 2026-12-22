import '../../../../core/network/api_client.dart';
import '../../orders/data/models/order_model.dart';

class StripeCheckoutSession {
  const StripeCheckoutSession({
    required this.checkoutUrl,
    required this.sessionId,
    required this.orderId,
  });

  final String checkoutUrl;
  final String sessionId;
  final String orderId;

  factory StripeCheckoutSession.fromJson(Map<String, dynamic> json) {
    final order = json['order'];
    if (order is! Map ||
        json['checkoutUrl'] is! String ||
        json['sessionId'] is! String ||
        order['id'] is! String) {
      throw const FormatException('Stripe checkout response is invalid.');
    }
    return StripeCheckoutSession(
      checkoutUrl: json['checkoutUrl'] as String,
      sessionId: json['sessionId'] as String,
      orderId: order['id'] as String,
    );
  }
}

class StripeCheckoutRepository {
  StripeCheckoutRepository({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<bool> isStripeEnabled() async {
    final response = await _apiClient.get('/payments/config');
    final data = _data(response.data);
    if (data['stripeEnabled'] is! bool) {
      throw const FormatException('Payment configuration response is invalid.');
    }
    return data['stripeEnabled'] as bool;
  }

  Future<StripeCheckoutSession> createCheckout({
    required List<Map<String, dynamic>> items,
    required Map<String, dynamic> shippingAddress,
    required bool buyNow,
    required bool smsOptIn,
    String? couponCode,
  }) async {
    final response = await _apiClient.post(
      '/payments/checkout',
      data: {
        'items': items,
        'shippingAddress': shippingAddress,
        'buyNow': buyNow,
        'smsOptIn': smsOptIn,
        if (couponCode != null && couponCode.trim().isNotEmpty)
          'couponCode': couponCode.trim().toUpperCase(),
      },
    );
    return StripeCheckoutSession.fromJson(_data(response.data));
  }

  Future<StripeCheckoutSession> retryCheckout(String orderId) async {
    final response = await _apiClient.post(
      '/payments/checkout',
      data: {'orderId': orderId},
    );
    return StripeCheckoutSession.fromJson(_data(response.data));
  }

  Future<OrderModel> verifyCheckout({
    required String orderId,
    required String sessionId,
  }) async {
    final response = await _apiClient.post(
      '/payments/verify',
      data: {'orderId': orderId, 'sessionId': sessionId},
    );
    final order = _data(response.data)['order'];
    if (order is! Map) {
      throw const FormatException('Verified order response is invalid.');
    }
    return OrderModel.fromJson(Map<String, dynamic>.from(order));
  }

  Map<String, dynamic> _data(dynamic body) {
    final data = body is Map ? body['data'] : null;
    if (data is! Map) {
      throw const FormatException('Payment response is invalid.');
    }
    return Map<String, dynamic>.from(data);
  }
}
