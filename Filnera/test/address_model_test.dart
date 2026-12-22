import 'package:filnera/features/address/data/address_store.dart';
import 'package:filnera/features/profile/data/models/address_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const serverAddress = <String, dynamic>{
    'id': '507f1f77bcf86cd799439011',
    'label': 'Home',
    'name': 'Customer Name',
    'phone': '+15555550123',
    'house': '12 Main Street',
    'city': 'Springfield',
    'state': 'CA',
    'country': 'USA',
    'pincode': '90210',
    'isDefault': true,
  };

  test('profile address model reads the account address API contract', () {
    final address = AddressModel.fromJson(serverAddress);

    expect(address.id, '507f1f77bcf86cd799439011');
    expect(address.fullName, 'Customer Name');
    expect(address.street, '12 Main Street');
    expect(address.postalCode, '90210');
    expect(address.isDefault, isTrue);
  });

  test('checkout address model reads the account address API contract', () {
    final address = DeliveryAddress.fromJson(serverAddress);

    expect(address.id, '507f1f77bcf86cd799439011');
    expect(address.name, 'Customer Name');
    expect(address.house, '12 Main Street');
    expect(address.pincode, '90210');
    expect(address.isDefault, isTrue);
  });
}
