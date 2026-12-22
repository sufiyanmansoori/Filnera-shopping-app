import '../../../../core/network/api_client.dart';
import '../models/order_model.dart';

class OrderApiRepository {
  OrderApiRepository({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<OrderModel> placeOrder({
    required List<Map<String, dynamic>> items,
    required Map<String, dynamic> shippingAddress,
    String paymentMethod = 'cod',
    bool buyNow = false,
    bool smsOptIn = false,
    String? couponCode,
  }) async {
    final response = await _apiClient.post(
      '/orders',
      data: {
        'items': items,
        'shippingAddress': shippingAddress,
        'paymentMethod': paymentMethod,
        'buyNow': buyNow,
        'smsOptIn': smsOptIn,
        if (couponCode != null && couponCode.trim().isNotEmpty)
          'couponCode': couponCode.trim().toUpperCase(),
      },
    );
    final body = response.data;
    final data = body is Map ? body['data'] : null;
    final order = data is Map ? data['order'] : null;
    if (order is! Map) {
      throw const FormatException(
        'The order service returned an invalid response.',
      );
    }
    return OrderModel.fromJson(Map<String, dynamic>.from(order));
  }

  Future<List<OrderModel>> fetchOrders() async {
    final response = await _apiClient.get('/orders');
    final body = response.data;
    final data = body is Map ? body['data'] : null;
    final items = data is Map ? data['items'] : null;
    if (items is! List) {
      throw const FormatException(
        'The orders service returned an invalid response.',
      );
    }
    return items
        .whereType<Map>()
        .map((item) => OrderModel.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<OrderModel> fetchOrder(String id) async {
    final response = await _apiClient.get('/orders/$id');
    final body = response.data;
    final data = body is Map ? body['data'] : null;
    if (data is! Map) {
      throw const FormatException(
        'The order service returned an invalid response.',
      );
    }
    return OrderModel.fromJson(Map<String, dynamic>.from(data));
  }

  Future<OrderModel> updateOrderStatus(String id, String status) async {
    final response = await _apiClient.patch(
      '/orders/$id/status',
      data: {'status': status},
    );
    final body = response.data;
    final data = body is Map ? body['data'] : null;
    if (data is! Map) {
      throw const FormatException(
        'The order service returned an invalid response.',
      );
    }
    return OrderModel.fromJson(Map<String, dynamic>.from(data));
  }

  Future<OrderModel> retryNotifications(String id) async {
    final response = await _apiClient.post('/orders/$id/notifications/retry');
    final body = response.data;
    final data = body is Map ? body['data'] : null;
    if (data is! Map) {
      throw const FormatException(
        'The notification service returned an invalid response.',
      );
    }
    return OrderModel.fromJson(Map<String, dynamic>.from(data));
  }
}
