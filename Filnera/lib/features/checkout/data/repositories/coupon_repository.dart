import 'package:dio/dio.dart';

import '../../../../core/network/api_client.dart';
import '../models/coupon_model.dart';

class CouponValidationException implements Exception {
  const CouponValidationException(this.message);

  final String message;

  @override
  String toString() => message;
}

class CouponRepository {
  CouponRepository({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<CouponModel> validateCoupon(String code, double cartTotal) async {
    final normalizedCode = code.trim().toUpperCase();
    if (normalizedCode.isEmpty) {
      throw const CouponValidationException('Enter a coupon code.');
    }
    if (!cartTotal.isFinite || cartTotal <= 0) {
      throw const CouponValidationException(
        'Add items to your cart before applying a coupon.',
      );
    }

    try {
      final response = await _apiClient.post(
        '/coupons/validate',
        data: {'code': normalizedCode, 'cartTotal': cartTotal},
      );
      final body = response.data;
      final data = body is Map ? body['data'] : null;
      if (data is! Map) {
        throw const FormatException('Coupon validation response is invalid.');
      }

      final coupon = CouponModel.fromJson(Map<String, dynamic>.from(data));
      if (coupon.code.isEmpty || coupon.discountAmount == null) {
        throw const FormatException(
          'Coupon validation response is missing its discount.',
        );
      }
      if (!coupon.isActive) {
        throw const CouponValidationException('This coupon is inactive.');
      }
      if (coupon.expiryDate != null &&
          !coupon.expiryDate!.isAfter(DateTime.now())) {
        throw const CouponValidationException('This coupon has expired.');
      }
      if (cartTotal < coupon.minOrderValue) {
        throw CouponValidationException(
          'Add items worth ₹${coupon.minOrderValue.toStringAsFixed(0)} to use this coupon.',
        );
      }
      return coupon;
    } on DioException catch (error) {
      throw CouponValidationException(_messageFrom(error));
    }
  }

  String _messageFrom(DioException error) {
    final response = error.response?.data;
    if (response is Map && response['message'] is String) {
      return response['message'] as String;
    }
    return 'Could not validate this coupon. Check your connection and try again.';
  }
}
