import 'dart:typed_data';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/network/api_client.dart';
import 'models/seller_models.dart';

class SellerRepository {
  SellerRepository({ApiClient? apiClient, SupabaseClient? supabaseClient})
    : _apiClient = apiClient ?? ApiClient(),
      _supabaseClient = supabaseClient ?? Supabase.instance.client;

  final ApiClient _apiClient;
  final SupabaseClient _supabaseClient;

  Future<SellerProfile?> getProfile() async {
    final response = await _apiClient.get('/sellers/me');
    final item = _data(response.data)['item'];
    if (item == null) return null;
    if (item is! Map) {
      throw const FormatException('The seller profile response is invalid.');
    }
    return SellerProfile.fromJson(Map<String, dynamic>.from(item));
  }

  Future<SellerProfile> register({
    required String displayName,
    required String shopName,
    required String phone,
    String description = '',
    String gstNumber = '',
    String returnPolicy = '',
    String pickupAddress = '',
  }) async {
    final response = await _apiClient.post(
      '/sellers/register',
      data: {
        'displayName': displayName,
        'shopName': shopName,
        'phone': phone,
        'description': description,
        'gstNumber': gstNumber,
        'returnPolicy': returnPolicy,
        'pickupAddress': pickupAddress,
      },
    );
    return SellerProfile.fromJson(_item(response.data));
  }

  Future<SellerProfile> updateProfile({
    required String displayName,
    required String shopName,
    required String phone,
    String description = '',
    String gstNumber = '',
    String returnPolicy = '',
    String pickupAddress = '',
  }) async {
    final response = await _apiClient.patch(
      '/sellers/profile',
      data: {
        'displayName': displayName,
        'shopName': shopName,
        'phone': phone,
        'description': description,
        'gstNumber': gstNumber,
        'returnPolicy': returnPolicy,
        'pickupAddress': pickupAddress,
      },
    );
    return SellerProfile.fromJson(_item(response.data));
  }

  Future<SellerDashboardStats> getDashboard() async {
    final response = await _apiClient.get('/sellers/dashboard');
    final stats = _data(response.data)['stats'];
    if (stats is! Map) {
      throw const FormatException('The seller dashboard response is invalid.');
    }
    return SellerDashboardStats.fromJson(Map<String, dynamic>.from(stats));
  }

  Future<List<SellerProduct>> getProducts() async {
    final response = await _apiClient.get('/sellers/products');
    return _list(
      _data(response.data)['items'],
      'seller products',
    ).map(SellerProduct.fromJson).toList();
  }

  Future<SellerProduct> createProduct(Map<String, dynamic> product) async {
    final response = await _apiClient.post('/sellers/products', data: product);
    return SellerProduct.fromJson(_item(response.data));
  }

  Future<SellerProduct> updateProduct(
    String id,
    Map<String, dynamic> product,
  ) async {
    final response = await _apiClient.put(
      '/sellers/products/$id',
      data: product,
    );
    return SellerProduct.fromJson(_item(response.data));
  }

  Future<void> deleteProduct(String id) async {
    await _apiClient.delete('/sellers/products/$id');
  }

  Future<List<SellerOrder>> getOrders() async {
    final response = await _apiClient.get('/sellers/orders');
    return _list(
      _data(response.data)['items'],
      'seller orders',
    ).map(SellerOrder.fromJson).toList();
  }

  Future<void> updateOrderStatus(
    String orderId, {
    required String status,
    String trackingCode = '',
  }) async {
    await _apiClient.patch(
      '/sellers/orders/$orderId/status',
      data: {'status': status, 'trackingCode': trackingCode},
    );
  }

  Future<String> uploadProductImage(XFile file) async {
    final bytes = await file.readAsBytes();
    final chosenExtension = file.name.contains('.')
        ? file.name.split('.').last.toLowerCase()
        : 'jpg';
    final extension = RegExp(r'^[a-z0-9]{1,8}$').hasMatch(chosenExtension)
        ? chosenExtension
        : 'jpg';
    final user = _supabaseClient.auth.currentUser;
    if (user == null) {
      throw StateError('Sign in before uploading a product image.');
    }
    final path =
        '${user.id}/${DateTime.now().microsecondsSinceEpoch}.$extension';
    final bucket =
        dotenv.env['SUPABASE_PRODUCT_IMAGE_BUCKET'] ?? 'product-images';
    await _supabaseClient.storage
        .from(bucket)
        .uploadBinary(
          path,
          Uint8List.fromList(bytes),
          fileOptions: FileOptions(
            contentType: file.mimeType ?? 'image/jpeg',
            upsert: false,
          ),
        );
    return _supabaseClient.storage.from(bucket).getPublicUrl(path);
  }

  Map<String, dynamic> _data(dynamic response) {
    if (response is Map && response['data'] is Map) {
      return Map<String, dynamic>.from(response['data'] as Map);
    }
    throw const FormatException('The server returned an invalid response.');
  }

  Map<String, dynamic> _item(dynamic response) {
    final value = _data(response)['item'];
    if (value is! Map) {
      throw const FormatException('The server returned an invalid item.');
    }
    return Map<String, dynamic>.from(value);
  }

  List<Map<String, dynamic>> _list(dynamic value, String field) {
    if (value is! List) {
      throw FormatException('The server returned an invalid $field list.');
    }
    return value.map((entry) {
      if (entry is! Map) {
        throw FormatException('The server returned an invalid $field item.');
      }
      return Map<String, dynamic>.from(entry);
    }).toList();
  }
}
