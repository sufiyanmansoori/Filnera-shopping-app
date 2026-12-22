import 'package:dio/dio.dart';

import 'package:filnera/features/auth/data/models/auth_response_model.dart';
import 'package:filnera/features/auth/presentation/auth_return_handler.dart';
import 'package:filnera/features/auth/data/phone_number.dart';
import 'package:filnera/features/auth/presentation/widgets/otp_input.dart';
import 'package:filnera/features/cart/data/models/cart_model.dart';
import 'package:filnera/features/cart/data/models/coupon_model.dart';
import 'package:filnera/features/cart/data/repositories/cart_repository_impl.dart';
import 'package:filnera/features/cart/presentation/providers/cart_provider.dart';
import 'package:filnera/features/products/data/models/category_model.dart';
import 'package:filnera/features/products/data/models/product_detail_model.dart';
import 'package:filnera/features/products/data/models/product_model.dart';
import 'package:filnera/features/products/data/repositories/product_repository_impl.dart';
import 'package:filnera/features/products/presentation/providers/product_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('OTP input accepts digits only', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OtpInput(controller: controller, onChanged: (_) {}),
        ),
      ),
    );

    await tester.enterText(find.byType(TextFormField), '12a456');

    expect(controller.text, '12456');
  });

  group('normalizePhoneNumber', () {
    test('adds India country code to a 10-digit mobile number', () {
      expect(normalizePhoneNumber('96281 90680'), '+919628190680');
      expect(normalizePhoneNumber('+91 96281 90680'), '+919628190680');
    });

    test('rejects invalid phone numbers before requesting an OTP', () {
      expect(() => normalizePhoneNumber('12345'), throwsFormatException);
    });
  });

  group('AuthResponseModel', () {
    test('parses the backend session envelope', () {
      final session = AuthResponseModel.fromJson({
        'token': 'signed-token',
        'user': {
          'id': 'user-123',
          'email': 'shopper@example.com',
          'phone': '+919628190680',
          'fullName': 'Shopper',
          'roles': ['customer'],
        },
      });

      expect(session.accessToken, 'signed-token');
      expect(session.userId, 'user-123');
      expect(session.email, 'shopper@example.com');
      expect(session.phone, '+919628190680');
      expect(session.fullName, 'Shopper');
      expect(session.roles, ['customer']);
    });

    test('rejects a successful-looking response without a token', () {
      expect(
        () => AuthResponseModel.fromJson({
          'user': {'id': 'user-123'},
        }),
        throwsFormatException,
      );
    });
  });

  group('AuthReturnHandler.safeLocation', () {
    test('preserves an internal purchase intent', () {
      expect(
        AuthReturnHandler.safeLocation('/product/p-1?purchase=buy'),
        '/product/p-1?purchase=buy',
      );
    });

    test('rejects external and protocol-relative destinations', () {
      expect(AuthReturnHandler.safeLocation('https://example.com'), '/');
      expect(AuthReturnHandler.safeLocation('//example.com'), '/');
    });
  });

  testWidgets('returns to the store if the requested product is missing', (
    tester,
  ) async {
    await tester.pumpWidget(
      _authReturnHarness(productRepository: _TestProductRepository()),
    );

    await tester.tap(find.text('Complete sign-in'));
    await tester.pumpAndSettle();

    expect(find.text('Store home'), findsOneWidget);
    expect(
      find.textContaining('You are signed in, but this product is no longer'),
      findsOneWidget,
    );
    expect(find.textContaining('DioException'), findsNothing);
  });

  testWidgets('returns to the store if adding the requested product fails', (
    tester,
  ) async {
    await tester.pumpWidget(
      _authReturnHarness(
        productRepository: _TestProductRepository(product: _testProduct),
        cartRepository: _FailingCartRepository(),
      ),
    );

    await tester.tap(find.text('Complete sign-in'));
    await tester.pumpAndSettle();

    expect(find.text('Store home'), findsOneWidget);
    expect(
      find.textContaining(
        'You are signed in, but this item could not be added',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('DioException'), findsNothing);
  });
}

const _testProduct = ProductModel(
  id: 'product-1',
  name: 'Test product',
  description: '',
  price: 10,
  compareAtPrice: 10,
  category: 'test',
  brand: 'Filnera',
  imageUrl: '',
);

Widget _authReturnHarness({
  required ProductRepository productRepository,
  CartRepository? cartRepository,
}) {
  final router = GoRouter(
    initialLocation: '/login',
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => Scaffold(
          body: Builder(
            builder: (buttonContext) => ElevatedButton(
              onPressed: () async => AuthReturnHandler.complete(
                buttonContext,
                returnTo: '/product/product-1?purchase=add',
              ),
              child: const Text('Complete sign-in'),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/',
        builder: (context, state) =>
            const Scaffold(body: Center(child: Text('Store home'))),
      ),
    ],
  );

  return MultiProvider(
    providers: [
      ChangeNotifierProvider(
        create: (_) => ProductProvider(repository: productRepository),
      ),
      if (cartRepository != null)
        ChangeNotifierProvider(
          create: (_) => CartProvider(repository: cartRepository),
        ),
    ],
    child: MaterialApp.router(routerConfig: router),
  );
}

class _TestProductRepository implements ProductRepository {
  _TestProductRepository({this.product});

  final ProductModel? product;

  @override
  Future<ProductModel> fetchProductById(String id) async {
    if (product == null) {
      final requestOptions = RequestOptions(path: '/products/$id');
      throw DioException(
        requestOptions: requestOptions,
        response: Response(
          requestOptions: requestOptions,
          statusCode: 404,
          data: {'message': 'Product not found'},
        ),
      );
    }
    return product!;
  }

  @override
  Future<List<ProductModel>> fetchProducts({
    String category = 'all',
    int page = 1,
    int pageSize = 20,
  }) async => const [];

  @override
  Future<ProductDetailModel> fetchProductDetails(String id) async =>
      throw UnimplementedError();

  @override
  Future<List<ProductModel>> fetchSimilarProducts(String productId) async =>
      const [];

  @override
  Future<List<CategoryModel>> fetchCategories() async => const [];
}

class _FailingCartRepository implements CartRepository {
  @override
  Future<CartModel> fetchCart(String userId) async => CartModel.empty();

  @override
  Future<CartModel> updateCart(CartModel cart) async {
    final requestOptions = RequestOptions(path: '/cart/items');
    throw DioException(
      requestOptions: requestOptions,
      response: Response(
        requestOptions: requestOptions,
        statusCode: 404,
        data: {'message': 'Product not found'},
      ),
    );
  }

  @override
  Future<List<CouponModel>> fetchCoupons() async => const [];
}
