import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:filnera/core/network/api_client.dart';
import 'package:filnera/features/checkout/data/models/coupon_model.dart';
import 'package:filnera/features/checkout/data/repositories/coupon_repository.dart';

class _FakeApiClient extends ApiClient {
  _FakeApiClient(this.body);

  final dynamic body;
  String? requestedPath;
  Map<String, dynamic>? requestData;
  DioException? postFailure;

  @override
  Future<Response> post(String path, {dynamic data}) async {
    requestedPath = path;
    requestData = Map<String, dynamic>.from(data as Map);
    final failure = postFailure;
    if (failure != null) throw failure;
    return Response(
      requestOptions: RequestOptions(path: path),
      data: body,
    );
  }
}

void main() {
  test('validates coupons through the backend and normalizes their code', () async {
    final client = _FakeApiClient({
      'success': true,
      'data': {
        'code': 'SAVE10',
        'discountPercent': 10,
        'discount': 25,
        'subtotal': 500,
        'total': 475,
      },
    });

    final coupon = await CouponRepository(
      apiClient: client,
    ).validateCoupon(' save10 ', 500);

    expect(client.requestedPath, '/coupons/validate');
    expect(client.requestData, {'code': 'SAVE10', 'cartTotal': 500});
    expect(coupon.discountAmount, 25);
  });

  test('calculates the percentage discount up to its configured cap', () {
    final coupon = CouponModel.fromJson({
      'code': 'SAVE10',
      'discountPercent': 10,
      'maxDiscountAmount': 25,
      'minOrderValue': 150,
      'isActive': true,
      'expiryDate': DateTime.now().add(const Duration(days: 1)).toIso8601String(),
    });

    expect(coupon.calculateDiscount(500), 25);
    expect(coupon.calculateDiscount(100), 0);
  });

  test('shows the server validation message for invalid coupons', () async {
    final client = _FakeApiClient({});
    client.postFailure = DioException(
      requestOptions: RequestOptions(path: '/coupons/validate'),
      response: Response(
        requestOptions: RequestOptions(path: '/coupons/validate'),
        statusCode: 404,
        data: {'message': 'This coupon is invalid or has expired.'},
      ),
    );

    await expectLater(
      CouponRepository(apiClient: client).validateCoupon('BADCODE', 100),
      throwsA(
        isA<CouponValidationException>().having(
          (error) => error.message,
          'message',
          'This coupon is invalid or has expired.',
        ),
      ),
    );
  });
}
