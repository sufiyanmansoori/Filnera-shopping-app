import 'package:material_ui/material_ui.dart';

import '../../data/models/coupon_model.dart';

class CouponSuggestionWidget extends StatelessWidget {
  const CouponSuggestionWidget({
    super.key,
    required this.coupon,
    required this.onApply,
  });

  final CouponModel coupon;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.local_offer_outlined),
        title: Text(coupon.code),
        subtitle: Text(coupon.description),
        trailing: FilledButton.tonal(
          onPressed: onApply,
          child: const Text('Apply'),
        ),
      ),
    );
  }
}
