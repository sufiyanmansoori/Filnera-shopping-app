import '../../../../core/network/api_client.dart';

import 'package:dio/dio.dart';

import '../datasources/product_local_datasource.dart';
import '../datasources/product_remote_datasource.dart';
import '../datasources/storefront_product_fallback_data_source.dart';
import '../models/category_model.dart';
import '../models/product_detail_model.dart';
import '../models/product_model.dart';
import '../models/product_specification_model.dart';

abstract class ProductRepository {
  Future<List<ProductModel>> fetchProducts({
    String category,
    int page,
    int pageSize,
  });
  Future<ProductModel> fetchProductById(String id);
  Future<ProductDetailModel> fetchProductDetails(String id);
  Future<List<ProductModel>> fetchSimilarProducts(String productId);
  Future<List<CategoryModel>> fetchCategories();
}

class ProductRepositoryImpl implements ProductRepository {
  ProductRepositoryImpl({
    ApiClient? apiClient,
    ProductRemoteDataSource? remoteDataSource,
    ProductLocalDataSource? localDataSource,
    StorefrontProductFallbackDataSource? fallbackDataSource,
  }) : _remoteDataSource =
           remoteDataSource ?? ProductRemoteDataSource(apiClient: apiClient),
       _localDataSource = localDataSource ?? ProductLocalDataSource(),
       _fallbackDataSource =
           fallbackDataSource ?? StorefrontProductFallbackDataSource();

  final ProductRemoteDataSource _remoteDataSource;
  final ProductLocalDataSource _localDataSource;
  final StorefrontProductFallbackDataSource _fallbackDataSource;

  @override
  Future<List<ProductModel>> fetchProducts({
    String category = 'all',
    int page = 1,
    int pageSize = 20,
  }) async {
    final cached = await _localDataSource.getCachedProducts();
    try {
      final products = await _remoteDataSource.fetchProducts(
        category: category,
        page: page,
        pageSize: pageSize,
      );
      await _localDataSource.cacheProducts(products);
      return products;
    } on DioException catch (error) {
      if (cached.isNotEmpty && _canUseOfflineFallback(error)) return cached;
      rethrow;
    }
  }

  @override
  Future<ProductModel> fetchProductById(String id) async {
    final cached = await _localDataSource.getCachedProduct(id);
    try {
      final product = await _remoteDataSource.fetchProductById(id);
      await _localDataSource.cacheProduct(product);
      return product;
    } on DioException catch (error) {
      if (cached != null && _canUseOfflineFallback(error)) return cached;
      final fallback = _fallbackDataSource.findById(id);
      if (fallback == null || !_canUseOfflineFallback(error)) rethrow;
      await _localDataSource.cacheProduct(fallback);
      return fallback;
    }
  }

  @override
  Future<ProductDetailModel> fetchProductDetails(String id) async {
    final cachedProduct = await _localDataSource.getCachedProduct(id);
    try {
      final product = await _remoteDataSource.fetchProductDetails(id);
      await _localDataSource.cacheProduct(product.product);
      return product;
    } on DioException catch (error) {
      if (cachedProduct != null && _canUseOfflineFallback(error)) {
        return _detailsFor(cachedProduct);
      }
      final fallbackProduct = _fallbackDataSource.findById(id);
      if (fallbackProduct == null || !_canUseOfflineFallback(error)) rethrow;
      await _localDataSource.cacheProduct(fallbackProduct);
      return _detailsFor(fallbackProduct);
    }
  }

  bool _canUseOfflineFallback(DioException error) =>
      error.response?.statusCode == 404 ||
      error.type == DioExceptionType.connectionError ||
      error.type == DioExceptionType.connectionTimeout ||
      error.type == DioExceptionType.receiveTimeout;

  ProductDetailModel _detailsFor(ProductModel product) => ProductDetailModel(
    product: product,
    variants: product.variants,
    specifications: product.specifications.entries
        .map(
          (entry) => ProductSpecificationModel(
            name: entry.key,
            value: entry.value.toString(),
          ),
        )
        .toList(),
    reviews: product.reviews,
    sellerName: product.sellerName,
    deliveryMessage: 'Free delivery available',
    offers: product.offers,
    images: product.images,
  );

  @override
  Future<List<ProductModel>> fetchSimilarProducts(String productId) async {
    return await _remoteDataSource.fetchSimilarProducts(productId);
  }

  @override
  Future<List<CategoryModel>> fetchCategories() async {
    return await _remoteDataSource.fetchCategories();
  }
}
