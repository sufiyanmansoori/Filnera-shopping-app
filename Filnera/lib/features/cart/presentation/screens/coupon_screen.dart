import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/models/coupon_model.dart';
import '../providers/cart_provider.dart';
import '../widgets/coupon_input_widget.dart';
import '../widgets/coupon_suggestion_widget.dart';

class CouponScreen extends StatelessWidget {
  const CouponScreen({super.key, required this.coupons});

  final List<CouponModel> coupons;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CartProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Apply Coupon')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            CouponInputWidget(
              onApply: provider.applyCoupon,
              onRemove: provider.removeCoupon,
              isLoading: provider.isApplyingCoupon,
              appliedCode: provider.appliedCoupon?.code,
              error: provider.couponError,
            ),
            const SizedBox(height: 16),
            ...coupons.map(
              (coupon) => CouponSuggestionWidget(
                coupon: coupon,
                onApply: () => provider.applyCoupon(coupon.code),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
