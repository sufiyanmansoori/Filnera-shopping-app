import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:filnera/core/network/api_client.dart';
import 'package:filnera/features/products/data/datasources/product_remote_datasource.dart';

class _FakeApiClient extends ApiClient {
  _FakeApiClient(this.body);

  final dynamic body;

  @override
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    return Response(
      requestOptions: RequestOptions(path: path),
      data: body,
    );
  }
}

void main() {
  test('parses products from the backend success envelope', () async {
    final dataSource = ProductRemoteDataSource(
      apiClient: _FakeApiClient({
        'success': true,
        'data': {
          'items': [
            {
              'id': 'product-1',
              'name': 'Wireless Headphones',
              'price': 100,
              'variants': [
                {
                  'id': 'variant-1',
                  'size': 'Large',
                  'color': 'Black',
                  'price': 125,
                  'stock': 3,
                  'sku': 'HEADPHONES-L-BLK',
                },
              ],
            },
          ],
        },
      }),
    );

    final products = await dataSource.fetchProducts();

    expect(products, hasLength(1));
    expect(products.single.variants.single.size, 'Large');
    expect(products.single.variants.single.priceFor(100), 125);
  });

  test('parses product details from the backend success envelope', () async {
    final dataSource = ProductRemoteDataSource(
      apiClient: _FakeApiClient({
        'success': true,
        'data': {
          'id': 'product-1',
          'name': 'Wireless Headphones',
          'price': 100,
          'variants': [
            {
              'id': 'variant-1',
              'size': 'Large',
              'color': 'Black',
              'price': 125,
              'stock': 3,
              'sku': 'HEADPHONES-L-BLK',
            },
          ],
        },
      }),
    );

    final product = await dataSource.fetchProductDetails('product-1');

    expect(product.product.id, 'product-1');
    expect(product.variants.single.size, 'Large');
    expect(product.variants.single.priceFor(product.product.price), 125);
  });
}
