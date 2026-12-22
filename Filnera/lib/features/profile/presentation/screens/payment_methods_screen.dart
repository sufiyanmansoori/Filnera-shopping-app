import 'package:material_ui/material_ui.dart';

import '../../../checkout/data/stripe_checkout_repository.dart';

class PaymentMethodsScreen extends StatefulWidget {
  const PaymentMethodsScreen({super.key});

  @override
  State<PaymentMethodsScreen> createState() => _PaymentMethodsScreenState();
}

class _PaymentMethodsScreenState extends State<PaymentMethodsScreen> {
  final _repository = StripeCheckoutRepository();
  bool _isLoading = true;
  bool _stripeEnabled = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPaymentOptions();
  }

  Future<void> _loadPaymentOptions() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final enabled = await _repository.isStripeEnabled();
      if (!mounted) return;
      setState(() {
        _stripeEnabled = enabled;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Unable to check online payment availability: $error';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Payment methods')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFE8F5E9),
                child: Icon(Icons.local_shipping_outlined, color: Colors.green),
              ),
              title: const Text('Cash on Delivery'),
              subtitle: const Text('Available at checkout'),
              trailing: const Icon(Icons.check_circle, color: Colors.green),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFFFF3E0),
                child: Icon(Icons.lock_outline, color: Color(0xFFEF6C00)),
              ),
              title: const Text('Online payment'),
              subtitle: Text(
                _isLoading
                    ? 'Checking availability...'
                    : _error ??
                          (_stripeEnabled
                              ? 'Stripe Checkout is available. The payment methods shown depend on your region and Stripe configuration.'
                              : 'Stripe Checkout is not configured. Cash on Delivery is still available.'),
              ),
              trailing: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : IconButton(
                      tooltip: 'Refresh availability',
                      onPressed: _loadPaymentOptions,
                      icon: const Icon(Icons.refresh),
                    ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: _loadPaymentOptions,
              child: const Text('Try again'),
            ),
          ],
          const SizedBox(height: 12),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              'Payment details are entered securely on Stripe Checkout. Filnera does not save card details. Gift cards and EMI are not available yet.',
              style: TextStyle(color: Colors.black54),
            ),
          ),
        ],
      ),
    );
  }
}
