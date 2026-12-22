import '../../../../core/network/api_client.dart';
import '../models/wishlist_item_model.dart';
import '../models/wishlist_model.dart';

class WishlistRemoteDataSource {
  WishlistRemoteDataSource({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<WishlistModel> fetchWishlist(String _) async {
    final response = await _apiClient.get('/wishlists');
    final body = response.data;
    final data = body is Map ? body['data'] : null;
    final items = data is Map ? data['items'] : null;
    if (items is! List) {
      throw const FormatException('Wishlist response is invalid.');
    }
    return WishlistModel(
      items: items
          .whereType<Map>()
          .map(
            (item) =>
                WishlistItemModel.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList(),
      updatedAt: DateTime.now(),
    );
  }

  Future<void> addToWishlist(String productId) async {
    await _apiClient.post('/wishlists', data: {'productId': productId});
  }

  Future<void> removeFromWishlist(String productId) async {
    await _apiClient.delete('/wishlists/${Uri.encodeComponent(productId)}');
  }
}
