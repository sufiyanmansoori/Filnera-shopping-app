import 'package:dio/dio.dart';
import 'package:filnera/features/cart/data/models/cart_item_model.dart';
import 'package:filnera/features/cart/data/models/cart_model.dart';
import 'package:filnera/features/cart/data/models/coupon_model.dart';
import 'package:filnera/features/cart/data/repositories/cart_repository_impl.dart';
import 'package:filnera/features/cart/presentation/providers/cart_provider.dart';
import 'package:flutter_test/flutter_test.dart';

class _FailingCartRepository implements CartRepository {
  @override
  Future<CartModel> fetchCart(String userId) async => CartModel.empty();

  @override
  Future<List<CouponModel>> fetchCoupons() async => const [];

  @override
  Future<CartModel> updateCart(CartModel cart) async {
    final request = RequestOptions(path: '/cart/items');
    throw DioException(
      requestOptions: request,
      response: Response<dynamic>(requestOptions: request, statusCode: 404),
    );
  }
}

class _MemoryCartRepository implements CartRepository {
  _MemoryCartRepository(this.cart);

  final CartModel cart;
  int updateCalls = 0;

  @override
  Future<CartModel> fetchCart(String userId) async => cart;

  @override
  Future<List<CouponModel>> fetchCoupons() async => const [];

  @override
  Future<CartModel> updateCart(CartModel cart) async {
    updateCalls++;
    return cart;
  }
}

void main() {
  test(
    'rolls back optimistic cart additions when the server rejects them',
    () async {
      final provider = CartProvider(repository: _FailingCartRepository());

      await provider.addItem(
        const CartItemModel(
          id: 'pdf-p01',
          productId: 'pdf-p01',
          productName: 'Astra Wireless Headphones',
          productImage: '',
          price: 1299,
          quantity: 1,
          variant: 'Default',
          seller: 'Filnera',
        ),
      );

      expect(provider.cart.items, isEmpty);
      expect(
        provider.error,
        'This product is no longer available. Refresh and try again.',
      );
    },
  );

  test(
    'resetLocal clears account cart without making a backend request',
    () async {
      final repository = _MemoryCartRepository(
        CartModel(
          items: const [
            CartItemModel(
              id: 'pdf-p01',
              productId: 'pdf-p01',
              productName: 'Astra Wireless Headphones',
              productImage: '',
              price: 1299,
              quantity: 1,
              variant: 'Default',
              seller: 'Filnera',
            ),
          ],
          couponCode: 'SAVE',
          discount: 100,
          deliveryFee: 0,
        ),
      );
      final provider = CartProvider(repository: repository);
      await provider.fetchCart('user-123');

      provider.resetLocal();

      expect(provider.cart.items, isEmpty);
      expect(provider.cart.couponCode, isEmpty);
      expect(provider.cart.discount, 0);
      expect(repository.updateCalls, 0);
    },
  );
}
