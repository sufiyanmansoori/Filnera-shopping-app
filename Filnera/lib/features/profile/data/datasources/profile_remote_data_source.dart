import '../../../../core/network/api_client.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/address_model.dart';
import '../models/user_profile_model.dart';

class ProfileRemoteDataSource {
  const ProfileRemoteDataSource({this.apiClient});

  final ApiClient? apiClient;
  ApiClient get _client => apiClient ?? ApiClient();

  Future<UserProfileModel> fetchProfile() async {
    final response = await _client.get('/users/profile');
    final user = _profileFromResponse(response.data);
    return UserProfileModel.fromJson(user);
  }

  Future<UserProfileModel> updateProfile(UserProfileModel profile) async {
    final response = await _client.put(
      '/users/profile',
      data: {'fullName': profile.fullName, 'phone': profile.phone},
    );
    final user = _profileFromResponse(response.data);
    return UserProfileModel.fromJson(user);
  }

  Future<List<AddressModel>> fetchAddresses() async {
    final response = await _client.get('/addresses');
    final body = response.data;
    final data = body is Map ? body['data'] : null;
    final items = data is Map ? data['items'] : null;
    if (items is! List) {
      throw const FormatException('The saved addresses response is invalid.');
    }
    return items.map((item) {
      if (item is! Map) {
        throw const FormatException('A saved address entry is invalid.');
      }
      return AddressModel.fromJson(Map<String, dynamic>.from(item));
    }).toList();
  }

  Future<AddressModel> addAddress(AddressModel address) async {
    final response = await _client.post('/addresses', data: address.toJson());
    return _addressFromResponse(response.data);
  }

  Future<AddressModel> updateAddress(AddressModel address) async {
    final response = await _client.put(
      '/addresses/${address.id}',
      data: address.toJson(),
    );
    return _addressFromResponse(response.data);
  }

  Future<List<AddressModel>> removeAddress(String id) async {
    final response = await _client.delete('/addresses/$id');
    final body = response.data;
    final data = body is Map ? body['data'] : null;
    final items = data is Map ? data['items'] : null;
    if (items is! List) {
      throw const FormatException('The address removal response is invalid.');
    }
    return items.map((item) {
      if (item is! Map) {
        throw const FormatException('A saved address entry is invalid.');
      }
      return AddressModel.fromJson(Map<String, dynamic>.from(item));
    }).toList();
  }

  Future<List<AddressModel>> setDefaultAddress(String id) async {
    await _client.patch('/addresses/$id/default');
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove('selected_delivery_address');
    return fetchAddresses();
  }

  AddressModel _addressFromResponse(dynamic body) {
    final data = body is Map ? body['data'] : null;
    final item = data is Map ? data['item'] : null;
    if (item is! Map) {
      throw const FormatException('The saved address response is invalid.');
    }
    return AddressModel.fromJson(Map<String, dynamic>.from(item));
  }

  Map<String, dynamic> _profileFromResponse(dynamic body) {
    final data = body is Map ? body['data'] : null;
    final user = data is Map ? data['user'] : null;
    if (user is! Map) {
      throw const FormatException('The profile response is invalid.');
    }
    return Map<String, dynamic>.from(user);
  }
}
