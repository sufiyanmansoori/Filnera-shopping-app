import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../data/models/cart_item_model.dart';
import '../../data/models/cart_model.dart';
import '../../data/repositories/cart_repository_impl.dart';
import '../../../checkout/data/models/coupon_model.dart';
import '../../../checkout/data/repositories/coupon_repository.dart';

class CartProvider extends ChangeNotifier {
  CartProvider({
    CartRepository? repository,
    CouponRepository? couponRepository,
  }) : _repository = repository ?? CartRepositoryImpl(),
       _couponRepository = couponRepository ?? CouponRepository();

  final CartRepository _repository;
  final CouponRepository _couponRepository;

  bool _isLoading = false;
  bool _isApplyingCoupon = false;
  String? _error;
  String? _couponError;
  CartModel _cart = CartModel.empty();
  CouponModel? _appliedCoupon;
  double _appliedDiscount = 0;
  CouponModel? _checkoutCoupon;
  double _checkoutDiscount = 0;
  double? _checkoutCouponSubtotal;
  int _cartRevision = 0;

  bool get isLoading => _isLoading;
  bool get isApplyingCoupon => _isApplyingCoupon;
  String? get error => _error;
  String? get couponError => _couponError;
  CartModel get cart => _cart;
  CouponModel? get appliedCoupon => _appliedCoupon;
  double get appliedDiscount => _appliedDiscount;

  CouponModel? checkoutCouponFor(double subtotal) =>
      _checkoutCouponSubtotal == subtotal ? _checkoutCoupon : null;

  double checkoutDiscountFor(double subtotal) =>
      _checkoutCouponSubtotal == subtotal ? _checkoutDiscount : 0;

  double get subtotal => _cart.subtotal;
  double get deliveryFee => _cart.deliveryFee;
  double get discount => _cart.discount;
  double get total => _cart.total;
  double get finalPrice => _cart.total;

  Future<void> fetchCart(String userId) async {
    final revision = _cartRevision;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final fetchedCart = await _repository.fetchCart(userId);
      if (revision == _cartRevision) {
        _cart = fetchedCart;
        _clearCouponFields();
      }
    } catch (e) {
      _error = e.toString();
      _cart = CartModel.empty();
      _clearCouponFields();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> addItem(CartItemModel item) async {
    final previousCart = _cart;
    final previousCoupon = _appliedCoupon;
    final previousDiscount = _appliedDiscount;
    final currentItems = List<CartItemModel>.from(_cart.items);
    final index = currentItems.indexWhere(
      (entry) =>
          entry.productId == item.productId && entry.variant == item.variant,
    );

    if (index >= 0) {
      final existing = currentItems[index];
      currentItems[index] = existing.copyWith(
        quantity: existing.quantity + item.quantity,
      );
    } else {
      currentItems.add(item);
    }

    _cart = _cart.copyWith(
      items: currentItems,
      couponCode: '',
      discount: 0,
    );
    _clearCouponFields();
    notifyListeners();

    await updateCart(
      _cart,
      rollbackCart: previousCart,
      rollbackCoupon: previousCoupon,
      rollbackDiscount: previousDiscount,
    );
  }

  Future<void> updateQuantity(String productId, {required int quantity}) async {
    if (quantity <= 0) {
      await removeItem(productId);
      return;
    }

    final previousCart = _cart;
    final currentItems = List<CartItemModel>.from(_cart.items);
    final index = currentItems.indexWhere(
      (item) => item.productId == productId,
    );
    if (index == -1) return;

    currentItems[index] = currentItems[index].copyWith(quantity: quantity);
    final previousCoupon = _appliedCoupon;
    final previousDiscount = _appliedDiscount;
    _cart = _cart.copyWith(
      items: currentItems,
      couponCode: '',
      discount: 0,
    );
    _clearCouponFields();
    notifyListeners();

    await updateCart(
      _cart,
      rollbackCart: previousCart,
      rollbackCoupon: previousCoupon,
      rollbackDiscount: previousDiscount,
    );
  }

  Future<void> removeItem(String productId) async {
    final previousCart = _cart;
    final currentItems = _cart.items
        .where((item) => item.productId != productId)
        .toList();
    final previousCoupon = _appliedCoupon;
    final previousDiscount = _appliedDiscount;
    _cart = _cart.copyWith(
      items: currentItems,
      couponCode: '',
      discount: 0,
    );
    _clearCouponFields();
    notifyListeners();

    await updateCart(
      _cart,
      rollbackCart: previousCart,
      rollbackCoupon: previousCoupon,
      rollbackDiscount: previousDiscount,
    );
  }

  Future<void> clearCart() async {
    final previousCart = _cart;
    _cart = CartModel.empty();
    _error = null;
    final previousCoupon = _appliedCoupon;
    final previousDiscount = _appliedDiscount;
    _clearCouponFields();
    notifyListeners();
    await updateCart(
      _cart,
      rollbackCart: previousCart,
      rollbackCoupon: previousCoupon,
      rollbackDiscount: previousDiscount,
    );
  }

  void resetLocal() {
    _cartRevision++;
    _cart = CartModel.empty();
    _clearCouponFields();
    _error = null;
    _isLoading = false;
    _isApplyingCoupon = false;
    _couponError = null;
    _clearCheckoutCoupon();
    notifyListeners();
  }

  Future<void> applyCoupon(String code, {double? cartTotal}) async {
    final normalized = code.trim().toUpperCase();
    if (normalized.isEmpty) {
      _couponError = 'Enter a coupon code.';
      notifyListeners();
      return;
    }
    if (_isApplyingCoupon) return;
    final amount = cartTotal ?? _cart.subtotal;
    if (amount <= 0) {
      _couponError = 'Add items to your cart before applying a coupon.';
      notifyListeners();
      return;
    }

    _isApplyingCoupon = true;
    _couponError = null;
    notifyListeners();
    try {
      final coupon = await _couponRepository.validateCoupon(normalized, amount);
      if (cartTotal == null) {
        _appliedCoupon = coupon;
        _appliedDiscount =
            coupon.discountAmount ?? coupon.calculateDiscount(amount);
        _cart = _cart.copyWith(
          couponCode: coupon.code,
          discount: _appliedDiscount,
        );
      } else {
        _checkoutCoupon = coupon;
        _checkoutDiscount =
            coupon.discountAmount ?? coupon.calculateDiscount(amount);
        _checkoutCouponSubtotal = amount;
      }
    } catch (error) {
      _couponError = error is CouponValidationException
          ? error.message
          : 'Could not apply this coupon. Please try again.';
    } finally {
      _isApplyingCoupon = false;
      notifyListeners();
    }
  }

  Future<void> removeCoupon() async {
    _cart = _cart.copyWith(couponCode: '', discount: 0);
    _clearCouponFields();
    notifyListeners();
  }

  void removeCheckoutCoupon() {
    _clearCheckoutCoupon();
    _couponError = null;
    notifyListeners();
  }

  Future<void> updateCart(
    CartModel cart, {
    CartModel? rollbackCart,
    CouponModel? rollbackCoupon,
    double rollbackDiscount = 0,
  }) async {
    final revision = ++_cartRevision;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final updatedCart = await _repository.updateCart(cart);
      if (revision == _cartRevision) _cart = updatedCart;
    } catch (error) {
      if (revision == _cartRevision) {
        _error = _cartErrorMessage(error);
        if (rollbackCart != null) {
          _cart = rollbackCart;
          _appliedCoupon = rollbackCoupon;
          _appliedDiscount = rollbackDiscount;
        }
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  String _cartErrorMessage(Object error) {
    if (error is DioException) {
      final statusCode = error.response?.statusCode;
      if (statusCode == 404) {
        return 'This product is no longer available. Refresh and try again.';
      }
      if (statusCode == 409) {
        final response = error.response?.data;
        if (response is Map && response['message'] is String) {
          return response['message'] as String;
        }
        return 'There is not enough stock for this quantity.';
      }
      if (statusCode == 401 || statusCode == 403) {
        return 'Please sign in again to update your cart.';
      }
    }
    return 'Could not update your cart. Please try again.';
  }

  void clearError() {
    _error = null;
    _couponError = null;
    notifyListeners();
  }

  void _clearCouponFields() {
    _appliedCoupon = null;
    _appliedDiscount = 0;
    _couponError = null;
  }

  void _clearCheckoutCoupon() {
    _checkoutCoupon = null;
    _checkoutDiscount = 0;
    _checkoutCouponSubtotal = null;
  }
}
