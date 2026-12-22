import 'dart:math' as math;

class CouponModel {
  const CouponModel({
    required this.code,
    required this.discountPercent,
    required this.maxDiscountAmount,
    required this.minOrderValue,
    required this.isActive,
    this.expiryDate,
    this.discountAmount,
  });

  final String code;
  final double discountPercent;
  final double maxDiscountAmount;
  final double minOrderValue;
  final DateTime? expiryDate;
  final bool isActive;
  final double? discountAmount;

  double calculateDiscount(double cartTotal) {
    if (!isActive ||
        (expiryDate != null && !expiryDate!.isAfter(DateTime.now())) ||
        cartTotal <= 0 ||
        cartTotal < minOrderValue) {
      return 0;
    }
    final percentage = cartTotal * discountPercent / 100;
    final capped = maxDiscountAmount > 0
        ? math.min(percentage, maxDiscountAmount)
        : percentage;
    return (math.min(capped, cartTotal) * 100).roundToDouble() / 100;
  }

  factory CouponModel.fromJson(Map<String, dynamic> json) => CouponModel(
    code: (json['code'] ?? '').toString(),
    discountPercent: _number(
      json['discountPercent'] ?? json['discount_percent'],
    ),
    maxDiscountAmount: _number(
      json['maxDiscountAmount'] ?? json['max_discount_amount'],
    ),
    minOrderValue: _number(json['minOrderValue'] ?? json['min_order_value']),
    expiryDate: DateTime.tryParse(
      (json['expiryDate'] ?? json['expiry_date'])?.toString() ?? '',
    ),
    isActive: json['isActive'] as bool? ?? json['is_active'] as bool? ?? true,
    discountAmount: _nullableNumber(
      json['discountAmount'] ?? json['discount_amount'] ?? json['discount'],
    ),
  );

  static double _number(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  static double? _nullableNumber(dynamic value) {
    if (value == null) return null;
    return _number(value);
  }
}
