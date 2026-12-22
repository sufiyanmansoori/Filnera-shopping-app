import 'package:dio/dio.dart';
import 'package:filnera/core/network/api_client.dart';
import 'package:filnera/features/wishlist/data/datasources/wishlist_remote_datasource.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeWishlistApiClient extends ApiClient {
  _FakeWishlistApiClient(this.body);

  final Map<String, dynamic> body;
  final paths = <String>[];
  final methods = <String>[];
  final postedBodies = <Map<String, dynamic>>[];

  @override
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    paths.add(path);
    methods.add('GET');
    return Response(
      requestOptions: RequestOptions(path: path),
      data: body,
    );
  }

  @override
  Future<Response> post(String path, {dynamic data}) async {
    paths.add(path);
    methods.add('POST');
    if (data is Map) postedBodies.add(Map<String, dynamic>.from(data));
    return Response(
      requestOptions: RequestOptions(path: path),
      data: const {'success': true},
    );
  }

  @override
  Future<Response> delete(String path) async {
    paths.add(path);
    methods.add('DELETE');
    return Response(
      requestOptions: RequestOptions(path: path),
      data: const {'success': true},
    );
  }
}

void main() {
  test(
    'uses authenticated backend wishlist API for reads and mutations',
    () async {
      final api = _FakeWishlistApiClient({
        'success': true,
        'data': {
          'items': [
            {
              'id': 'product-1',
              'name': 'Shirt',
              'price': 500,
              'imageUrl': 'https://example.test/shirt.png',
            },
          ],
        },
      });
      final source = WishlistRemoteDataSource(apiClient: api);

      final wishlist = await source.fetchWishlist('auth-user');
      await source.addToWishlist('product-2');
      await source.removeFromWishlist('product-1');

      expect(api.paths, ['/wishlists', '/wishlists', '/wishlists/product-1']);
      expect(api.methods, ['GET', 'POST', 'DELETE']);
      expect(api.postedBodies.single, {'productId': 'product-2'});
      expect(wishlist.items.single.productId, 'product-1');
      expect(wishlist.items.single.productName, 'Shirt');
    },
  );

  test(
    'does not silently treat an invalid wishlist response as empty',
    () async {
      final source = WishlistRemoteDataSource(
        apiClient: _FakeWishlistApiClient({'success': true, 'data': {}}),
      );

      await expectLater(
        source.fetchWishlist('auth-user'),
        throwsFormatException,
      );
    },
  );
}
