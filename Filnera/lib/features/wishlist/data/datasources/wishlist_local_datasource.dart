import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/wishlist_model.dart';

class WishlistLocalDataSource {
  static const String _wishlistKey = 'wishlist_cache_v2';

  Future<WishlistModel?> getWishlist(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_wishlistKey:$userId');
    if (raw == null || raw.isEmpty) return null;
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw const FormatException('Cached wishlist data is invalid.');
    }
    return WishlistModel.fromJson(Map<String, dynamic>.from(decoded));
  }

  Future<void> saveWishlist(String userId, WishlistModel model) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_wishlistKey:$userId', jsonEncode(model.toJson()));
  }
}
