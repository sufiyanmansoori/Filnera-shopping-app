import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:filnera/features/products/data/datasources/product_local_datasource.dart';
import 'package:filnera/features/products/data/datasources/product_remote_datasource.dart';
import 'package:filnera/features/products/data/models/product_detail_model.dart';
import 'package:filnera/features/products/data/models/product_model.dart';
import 'package:filnera/features/products/data/repositories/product_repository_impl.dart';
import 'package:filnera/features/products/presentation/providers/product_provider.dart';
import 'package:filnera/features/products/presentation/screens/product_detail_screen.dart';
import 'package:filnera/features/auth/presentation/providers/auth_provider.dart';
import 'package:filnera/features/wishlist/data/repositories/wishlist_repository_impl.dart';
import 'package:filnera/features/wishlist/presentation/providers/wishlist_provider.dart';

void main() {
  group('ProductRepositoryImpl offline details', () {
    test(
      'refreshes cached product details when the API is available',
      () async {
        final cached = _product('p1', price: 90);
        final latest = _product('p1', price: 120);
        final cache = _MemoryProductCache();
        await cache.cacheProduct(cached);
        final repository = ProductRepositoryImpl(
          remoteDataSource: _SuccessfulProductRemoteDataSource(latest),
          localDataSource: cache,
        );

        final details = await repository.fetchProductDetails('p1');

        expect(details.product.price, 120);
      },
    );

    test('loads bundled product details when the API is unreachable', () async {
      final repository = ProductRepositoryImpl(
        remoteDataSource: _FailingProductRemoteDataSource(
          _connectionError('/products/p1'),
        ),
        localDataSource: _MemoryProductCache(),
      );

      final details = await repository.fetchProductDetails('p1');

      expect(details.product.name, 'AeroSmart Watch');
      expect(details.product.description, isNotEmpty);
      expect(details.images, hasLength(3));
    });

    test('still reports connection failures for unknown products', () async {
      final repository = ProductRepositoryImpl(
        remoteDataSource: _FailingProductRemoteDataSource(
          _connectionError('/products/missing'),
        ),
        localDataSource: _MemoryProductCache(),
      );

      await expectLater(
        repository.fetchProductDetails('missing'),
        throwsA(isA<DioException>()),
      );
    });

    test(
      'loads bundled catalog products when the API returns not found',
      () async {
        final repository = ProductRepositoryImpl(
          remoteDataSource: _FailingProductRemoteDataSource(
            _notFoundError('/products/pdf-p01'),
          ),
          localDataSource: _MemoryProductCache(),
        );

        final product = await repository.fetchProductById('pdf-p01');

        expect(product.name, 'Astra Wireless Headphones');
        expect(product.description, isNotEmpty);
        expect(product.images, isNotEmpty);
      },
    );

    test('does not hide unexpected server errors with sample data', () async {
      final request = RequestOptions(path: '/products/p1');
      final repository = ProductRepositoryImpl(
        remoteDataSource: _FailingProductRemoteDataSource(
          DioException(
            requestOptions: request,
            type: DioExceptionType.badResponse,
            response: Response<dynamic>(
              requestOptions: request,
              statusCode: 500,
            ),
          ),
        ),
        localDataSource: _MemoryProductCache(),
      );

      await expectLater(
        repository.fetchProductDetails('p1'),
        throwsA(isA<DioException>()),
      );
    });
  });

  testWidgets('renders bundled product details with a dark theme', (
    tester,
  ) async {
    final provider = ProductProvider(
      repository: ProductRepositoryImpl(
        remoteDataSource: _FailingProductRemoteDataSource(
          _connectionError('/products/pdf-p01'),
        ),
        localDataSource: _MemoryProductCache(),
      ),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => AuthProvider()),
          ChangeNotifierProvider<WishlistProvider>(
            create: (_) =>
                WishlistProvider(repository: WishlistRepositoryImpl()),
          ),
          ChangeNotifierProvider<ProductProvider>.value(value: provider),
        ],
        child: MaterialApp(
          theme: ThemeData.dark(),
          home: const ProductDetailScreen(productId: 'pdf-p01'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Astra Wireless Headphones'), findsOneWidget);
    expect(find.text('About this item'), findsOneWidget);
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, ThemeData.dark().scaffoldBackgroundColor);
  });
}

DioException _connectionError(String path) => DioException(
  requestOptions: RequestOptions(path: path),
  type: DioExceptionType.connectionError,
);

DioException _notFoundError(String path) {
  final request = RequestOptions(path: path);
  return DioException(
    requestOptions: request,
    type: DioExceptionType.badResponse,
    response: Response<dynamic>(requestOptions: request, statusCode: 404),
  );
}

class _FailingProductRemoteDataSource extends ProductRemoteDataSource {
  _FailingProductRemoteDataSource(this.error);

  final DioException error;

  @override
  Future<ProductDetailModel> fetchProductDetails(String id) =>
      Future<ProductDetailModel>.error(error);

  @override
  Future<ProductModel> fetchProductById(String id) =>
      Future<ProductModel>.error(error);

  @override
  Future<List<ProductModel>> fetchSimilarProducts(String productId) async =>
      <ProductModel>[];
}

class _SuccessfulProductRemoteDataSource extends ProductRemoteDataSource {
  _SuccessfulProductRemoteDataSource(this.product);

  final ProductModel product;

  @override
  Future<ProductDetailModel> fetchProductDetails(String id) async =>
      ProductDetailModel(
        product: product,
        variants: product.variants,
        specifications: const [],
        reviews: product.reviews,
        sellerName: product.sellerName,
        deliveryMessage: 'Free delivery available',
        offers: product.offers,
        images: product.images,
      );
}

class _MemoryProductCache extends ProductLocalDataSource {
  final Map<String, ProductModel> _products = <String, ProductModel>{};

  @override
  Future<ProductModel?> getCachedProduct(String id) async => _products[id];

  @override
  Future<void> cacheProduct(ProductModel product) async {
    _products[product.id] = product;
  }
}

ProductModel _product(String id, {required double price}) => ProductModel(
  id: id,
  name: 'Test product',
  description: 'Test product description',
  price: price,
  compareAtPrice: price,
  category: 'Test',
  brand: 'Filnera',
  imageUrl: 'https://example.test/product.png',
);
