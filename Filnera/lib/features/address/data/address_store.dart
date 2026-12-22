import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/api_client.dart';

class DeliveryAddress {
  const DeliveryAddress({
    required this.id,
    required this.name,
    required this.phone,
    required this.house,
    required this.city,
    required this.state,
    required this.pincode,
    this.label = 'Home',
    this.isDefault = false,
  });

  final String id;
  final String name;
  final String phone;
  final String house;
  final String city;
  final String state;
  final String pincode;
  final String label;
  final bool isDefault;

  String get formatted => '$house, $city, $state - $pincode';

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'house': house,
    'city': city,
    'state': state,
    'pincode': pincode,
    'label': label,
    'isDefault': isDefault,
  };

  factory DeliveryAddress.fromJson(Map<String, dynamic> json) =>
      DeliveryAddress(
        id: (json['id'] ?? json['_id'])?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        phone: json['phone']?.toString() ?? '',
        house: json['house']?.toString() ?? '',
        city: json['city']?.toString() ?? '',
        state: json['state']?.toString() ?? '',
        pincode: (json['pincode'] ?? json['postalCode'])?.toString() ?? '',
        label: json['label']?.toString() ?? 'Home',
        isDefault: json['isDefault'] as bool? ?? false,
      );
}

class AddressStore {
  static final _apiClient = ApiClient();
  static final addresses = ValueNotifier<List<DeliveryAddress>>([]);
  static final selected = ValueNotifier<DeliveryAddress?>(null);

  static Future<void> load() async {
    addresses.value = const <DeliveryAddress>[];
    selected.value = null;
    final response = await _apiClient.get('/addresses');
    final body = response.data;
    final data = body is Map ? body['data'] : null;
    final items = data is Map ? data['items'] : null;
    if (items is! List) {
      throw const FormatException('The saved addresses response is invalid.');
    }

    final decoded = items.map((item) {
      if (item is! Map) {
        throw const FormatException('A saved address entry is invalid.');
      }
      return DeliveryAddress.fromJson(Map<String, dynamic>.from(item));
    }).toList();
    addresses.value = decoded;
    final preferences = await SharedPreferences.getInstance();
    final selectedId = preferences.getString('selected_delivery_address');
    selected.value = _findAddress(decoded, selectedId) ??
        _findAddress(decoded, null);
  }

  static Future<void> save(DeliveryAddress address) async {
    final response = await _apiClient.post(
      '/addresses',
      data: {
        ...address.toJson(),
        'isDefault': addresses.value.isEmpty || address.isDefault,
      },
    );
    final body = response.data;
    final data = body is Map ? body['data'] : null;
    final item = data is Map ? data['item'] : null;
    if (item is! Map) {
      throw const FormatException('The saved address response is invalid.');
    }
    final saved = DeliveryAddress.fromJson(Map<String, dynamic>.from(item));
    addresses.value = _sortDefaultFirst([
      ...addresses.value.where((entry) => entry.id != saved.id),
      saved,
    ]);
    selected.value = saved;
    await _persistSelected();
  }

  static Future<void> remove(String id) async {
    final response = await _apiClient.delete('/addresses/$id');
    final body = response.data;
    final data = body is Map ? body['data'] : null;
    final items = data is Map ? data['items'] : null;
    if (items is! List) {
      throw const FormatException('The address removal response is invalid.');
    }
    addresses.value = _sortDefaultFirst(
      items.map((item) {
        if (item is! Map) {
          throw const FormatException('A saved address entry is invalid.');
        }
        return DeliveryAddress.fromJson(Map<String, dynamic>.from(item));
      }).toList(),
    );
    if (selected.value?.id == id) {
      selected.value = _findAddress(addresses.value, null);
    }
    await _persistSelected();
  }

  static Future<void> choose(DeliveryAddress address) async {
    selected.value = address;
    await _persistSelected();
  }

  static Future<void> setDefault(String id) async {
    final response = await _apiClient.patch('/addresses/$id/default');
    final body = response.data;
    final data = body is Map ? body['data'] : null;
    final item = data is Map ? data['item'] : null;
    if (item is! Map) {
      throw const FormatException('The default address response is invalid.');
    }
    final saved = DeliveryAddress.fromJson(Map<String, dynamic>.from(item));
    addresses.value = _sortDefaultFirst(
      addresses.value
          .map((address) => address.id == id
              ? saved
              : DeliveryAddress(
                  id: address.id,
                  name: address.name,
                  phone: address.phone,
                  house: address.house,
                  city: address.city,
                  state: address.state,
                  pincode: address.pincode,
                  label: address.label,
                  isDefault: false,
                ))
          .toList(),
    );
    selected.value = saved;
    await _persistSelected();
  }

  static DeliveryAddress? _findAddress(
    List<DeliveryAddress> values,
    String? id,
  ) {
    if (id != null) {
      for (final address in values) {
        if (address.id == id) return address;
      }
    }
    for (final address in values) {
      if (address.isDefault) return address;
    }
    return values.isEmpty ? null : values.first;
  }

  static List<DeliveryAddress> _sortDefaultFirst(
    List<DeliveryAddress> values,
  ) => values
    ..sort((a, b) {
      if (a.isDefault == b.isDefault) return 0;
      return a.isDefault ? -1 : 1;
    });

  static Future<void> _persistSelected() async {
    final preferences = await SharedPreferences.getInstance();
    final id = selected.value?.id;
    if (id == null) {
      await preferences.remove('selected_delivery_address');
    } else {
      await preferences.setString('selected_delivery_address', id);
    }
  }
}
