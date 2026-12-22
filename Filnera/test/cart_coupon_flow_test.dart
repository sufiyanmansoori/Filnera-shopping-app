import 'package:flutter_test/flutter_test.dart';

import 'package:filnera/features/cart/data/models/cart_item_model.dart';
import 'package:filnera/features/cart/data/models/cart_model.dart';
import 'package:filnera/features/cart/data/models/coupon_model.dart' as cart;
import 'package:filnera/features/cart/data/repositories/cart_repository_impl.dart';
import 'package:filnera/features/cart/presentation/providers/cart_provider.dart';
import 'package:filnera/features/checkout/data/models/coupon_model.dart';
import 'package:filnera/features/checkout/data/repositories/coupon_repository.dart';

class _FakeCartRepository implements CartRepository {
  final cartValue = CartModel(
    items: const [
      CartItemModel(
        id: 'item-1',
        productId: 'product-1',
        productName: 'Headphones',
        productImage: '',
        price: 500,
        quantity: 1,
        variant: 'Default',
        seller: 'Filnera',
      ),
    ],
    couponCode: '',
    discount: 0,
    deliveryFee: 0,
  );

  @override
  Future<CartModel> fetchCart(String userId) async => cartValue;

  @override
  Future<CartModel> updateCart(CartModel cart) async => cart;

  @override
  Future<List<cart.CouponModel>> fetchCoupons() async =>
      const <cart.CouponModel>[];
}

class _FakeCouponRepository extends CouponRepository {
  _FakeCouponRepository(this.coupon);

  final CouponModel Function(String code, double total) coupon;
  String? validatedCode;
  double? validatedTotal;

  @override
  Future<CouponModel> validateCoupon(String code, double cartTotal) async {
    validatedCode = code;
    validatedTotal = cartTotal;
    return coupon(code, cartTotal);
  }
}

void main() {
  test('applies the server-validated discount to the cart total', () async {
    final couponRepository = _FakeCouponRepository(
      (_, _) => const CouponModel(
        code: 'SAVE10',
        discountPercent: 10,
        maxDiscountAmount: 25,
        minOrderValue: 100,
        isActive: true,
        discountAmount: 25,
      ),
    );
    final provider = CartProvider(
      repository: _FakeCartRepository(),
      couponRepository: couponRepository,
    );

    await provider.fetchCart('user-1');
    await provider.applyCoupon(' save10 ');

    expect(couponRepository.validatedCode, 'SAVE10');
    expect(couponRepository.validatedTotal, 500);
    expect(provider.appliedCoupon?.code, 'SAVE10');
    expect(provider.cart.discount, 25);
    expect(provider.finalPrice, 475);
  });

  test('keeps buy-now coupon totals separate from the saved cart coupon', () async {
    final couponRepository = _FakeCouponRepository(
      (code, _) => CouponModel(
        code: code,
        discountPercent: 10,
        maxDiscountAmount: 25,
        minOrderValue: 100,
        isActive: true,
        discountAmount: code == 'SAVE10' ? 25 : 20,
      ),
    );
    final provider = CartProvider(
      repository: _FakeCartRepository(),
      couponRepository: couponRepository,
    );

    await provider.fetchCart('user-1');
    await provider.applyCoupon('SAVE10');
    await provider.applyCoupon('BUY10', cartTotal: 200);

    expect(provider.cart.discount, 25);
    expect(provider.appliedCoupon?.code, 'SAVE10');
    expect(provider.checkoutCouponFor(200)?.code, 'BUY10');
    expect(provider.checkoutDiscountFor(200), 20);
    expect(provider.checkoutCouponFor(300), isNull);
  });
}
