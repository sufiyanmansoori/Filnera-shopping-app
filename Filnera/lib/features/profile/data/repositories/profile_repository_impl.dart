import '../datasources/profile_local_data_source.dart';
import '../datasources/profile_remote_data_source.dart';
import '../models/address_model.dart';
import '../models/user_profile_model.dart';

class ProfileRepositoryImpl {
  const ProfileRepositoryImpl({
    required this.remoteDataSource,
    required this.localDataSource,
  });

  final ProfileRemoteDataSource remoteDataSource;
  final ProfileLocalDataSource localDataSource;

  Future<UserProfileModel> getProfile() async {
    final remoteProfile = await remoteDataSource.fetchProfile();
    await localDataSource.saveProfile(remoteProfile);
    return remoteProfile;
  }

  Future<UserProfileModel> updateProfile(UserProfileModel profile) async {
    final updatedProfile = await remoteDataSource.updateProfile(profile);
    await localDataSource.saveProfile(updatedProfile);
    return updatedProfile;
  }

  Future<List<AddressModel>> getAddresses() async {
    return remoteDataSource.fetchAddresses();
  }

  Future<List<AddressModel>> addAddress(AddressModel address) async {
    await remoteDataSource.addAddress(address);
    return getAddresses();
  }

  Future<List<AddressModel>> updateAddress(AddressModel address) async {
    await remoteDataSource.updateAddress(address);
    return getAddresses();
  }

  Future<List<AddressModel>> removeAddress(String id) async {
    return remoteDataSource.removeAddress(id);
  }

  Future<List<AddressModel>> setDefaultAddress(String id) async {
    return remoteDataSource.setDefaultAddress(id);
  }
}
