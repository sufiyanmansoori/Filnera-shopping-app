import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:filnera/features/products/data/models/product_model.dart';
import 'package:filnera/features/wishlist/data/models/wishlist_item_model.dart';
import 'package:filnera/features/wishlist/data/models/wishlist_model.dart';
import 'package:filnera/features/wishlist/data/repositories/wishlist_repository_impl.dart';
import 'package:filnera/features/wishlist/presentation/providers/wishlist_provider.dart';

class _FakeWishlistRepository implements WishlistRepository {
  final List<WishlistItemModel> items = [];
  Completer<void>? addGate;
  bool failAdd = false;

  @override
  Future<WishlistModel> fetchWishlist(String userId) async => WishlistModel(
    items: List<WishlistItemModel>.of(items),
    updatedAt: DateTime.now(),
  );

  @override
  Future<void> addToWishlist(String userId, String productId) async {
    if (addGate != null) await addGate!.future;
    if (failAdd) throw Exception('Add failed');
    items.add(_item(productId));
  }

  @override
  Future<void> removeFromWishlist(String userId, String productId) async {
    items.removeWhere((item) => item.productId == productId);
  }

  WishlistItemModel _item(String productId) => WishlistItemModel(
    id: productId,
    productId: productId,
    productName: 'Headphones',
    productImage: 'https://example.test/headphones.png',
    price: 99,
    category: 'Electronics',
    rating: 4.5,
  );
}

void main() {
  test('shows an added product immediately while saving to the backend', () async {
    final repository = _FakeWishlistRepository()
      ..addGate = Completer<void>();
    final provider = WishlistProvider(repository: repository);
    await provider.fetchWishlist('user-1');

    final operation = provider.toggleWishlist(
      userId: 'user-1',
      productId: 'product-1',
      product: _product(),
    );

    expect(provider.isInWishlist('product-1'), isTrue);
    expect(provider.isMutating('product-1'), isTrue);

    repository.addGate!.complete();
    expect(await operation, isTrue);
    expect(provider.isInWishlist('product-1'), isTrue);
    expect(provider.isMutating('product-1'), isFalse);

    provider.dispose();
  });

  test('rolls back optimistic state when saving fails', () async {
    final repository = _FakeWishlistRepository()..failAdd = true;
    final provider = WishlistProvider(repository: repository);
    await provider.fetchWishlist('user-1');

    final saved = await provider.toggleWishlist(
      userId: 'user-1',
      productId: 'product-1',
      product: _product(),
    );

    expect(saved, isFalse);
    expect(provider.isInWishlist('product-1'), isFalse);
    expect(provider.error, contains('Add failed'));

    provider.dispose();
  });
}

ProductModel _product() => const ProductModel(
  id: 'product-1',
  name: 'Headphones',
  description: 'Wireless headphones',
  price: 99,
  compareAtPrice: 119,
  category: 'Electronics',
  brand: 'Filnera',
  imageUrl: 'https://example.test/headphones.png',
  rating: 4.5,
);
