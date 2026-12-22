import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:filnera/core/network/api_client.dart';
import 'package:filnera/data/repositories/catalog_repository.dart';

class _FakeApiClient extends ApiClient {
  _FakeApiClient(this.body);

  final Map<String, dynamic> body;
  Map<String, dynamic>? requestedParameters;

  @override
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    requestedParameters = queryParameters;
    return Response(
      requestOptions: RequestOptions(path: path),
      data: body,
    );
  }
}

void main() {
  test('requests paginated catalog data and retains brand matches', () async {
    final client = _FakeApiClient({
      'success': true,
      'data': {
        'items': [
          {
            'id': '507f1f77bcf86cd799439011',
            'name': 'Wireless Headphones',
            'category': 'Electronics',
            'price': 725,
            'originalPrice': 900,
            'rating': 4.5,
            'reviewCount': 18,
            'imageUrl': 'https://example.test/headphones.png',
            'gallery': ['https://example.test/headphones.png'],
            'description': 'Wireless audio',
            'features': ['Bluetooth'],
            'isFeatured': false,
            'stock': 8,
            'brand': 'Luma',
            'tags': ['audio'],
          },
        ],
      },
    });
    final repository = CatalogRepository(client: client);

    final products = await repository.fetchProducts(
      query: 'Luma',
      category: 'Electronics',
      page: 2,
      pageSize: 15,
    );

    expect(client.requestedParameters, {
      'q': 'Luma',
      'category': 'Electronics',
      'page': 2,
      'page_size': 15,
    });
    expect(products, hasLength(1));
    expect(products.single.brand, 'Luma');
  });

  test(
    'reports an invalid catalog response instead of returning empty data',
    () async {
      final repository = CatalogRepository(
        client: _FakeApiClient({'success': true, 'data': {}}),
      );

      await expectLater(
        repository.fetchProducts(),
        throwsA(isA<FormatException>()),
      );
    },
  );
}
