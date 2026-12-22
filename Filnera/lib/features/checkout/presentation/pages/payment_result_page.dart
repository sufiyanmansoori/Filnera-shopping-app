import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../cart/presentation/providers/cart_provider.dart';
import '../../data/checkout_intent_store.dart';
import '../../data/stripe_checkout_repository.dart';
import '../../../orders/data/models/order_model.dart';

class PaymentResultPage extends StatefulWidget {
  const PaymentResultPage({
    super.key,
    required this.orderId,
    this.sessionId,
    this.cancelled = false,
  });

  final String orderId;
  final String? sessionId;
  final bool cancelled;

  @override
  State<PaymentResultPage> createState() => _PaymentResultPageState();
}

class _PaymentResultPageState extends State<PaymentResultPage> {
  final _repository = StripeCheckoutRepository();
  bool _isLoading = false;
  bool _isRetrying = false;
  String? _errorMessage;
  OrderModel? _order;

  @override
  void initState() {
    super.initState();
    if (!widget.cancelled) _verifyPayment();
  }

  Future<void> _verifyPayment() async {
    final sessionId = widget.sessionId;
    if (sessionId == null || sessionId.isEmpty || widget.orderId.isEmpty) {
      setState(() {
        _errorMessage =
            'Payment return details are missing. Check your orders.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final order = await _repository.verifyCheckout(
        orderId: widget.orderId,
        sessionId: sessionId,
      );
      if (!mounted) return;
      if (order.paymentStatus != 'paid') {
        setState(() {
          _errorMessage = 'Stripe has not confirmed this payment yet. Refresh to check again.';
        });
        return;
      }
      context.read<CartProvider>().resetLocal();
      CheckoutIntentStore.clear();
      setState(() => _order = order);
    } on DioException catch (error) {
      if (!mounted) return;
      final response = error.response?.data;
      final message = response is Map && response['message'] is String
          ? response['message'] as String
          : 'We could not verify the payment. Refresh to check again.';
      setState(() => _errorMessage = message);
    } on FormatException catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } catch (error) {
      if (mounted) setState(() => _errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _retryPayment() async {
    if (_isRetrying || widget.orderId.isEmpty) return;
    setState(() {
      _isRetrying = true;
      _errorMessage = null;
    });
    try {
      final session = await _repository.retryCheckout(widget.orderId);
      final uri = Uri.tryParse(session.checkoutUrl);
      if (uri == null ||
          uri.scheme != 'https' ||
          uri.host != 'checkout.stripe.com') {
        throw const FormatException('Stripe returned an invalid checkout URL.');
      }
      final launched = await launchUrl(
        uri,
        mode: kIsWeb
            ? LaunchMode.platformDefault
            : LaunchMode.externalApplication,
        webOnlyWindowName: kIsWeb ? '_self' : null,
      );
      if (!launched) {
        throw StateError('Could not open Stripe checkout in this browser.');
      }
    } on DioException catch (error) {
      if (!mounted) return;
      final response = error.response?.data;
      setState(() {
        _errorMessage = response is Map && response['message'] is String
            ? response['message'] as String
            : 'Could not restart checkout. Please try again.';
      });
    } on FormatException catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } catch (error) {
      if (mounted) setState(() => _errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => _isRetrying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final paid = _order?.paymentStatus == 'paid';
    final cancelled = widget.cancelled;
    final title = paid
        ? 'Payment successful'
        : cancelled
        ? 'Payment not completed'
        : _isLoading
        ? 'Verifying your payment'
        : 'Payment status';
    final message = paid
        ? 'Your payment was verified and your order is confirmed.'
        : cancelled
        ? 'Online payment was not completed. No payment was confirmed, and your cart is unchanged.'
        : _errorMessage ?? 'We are checking your payment with Stripe.';

    return Scaffold(
      appBar: AppBar(title: const Text('Payment status')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_isLoading)
                  const CircularProgressIndicator()
                else
                  Icon(
                    paid
                        ? Icons.check_circle_outline_rounded
                        : cancelled
                        ? Icons.info_outline_rounded
                        : Icons.error_outline_rounded,
                    size: 72,
                    color: paid
                        ? AppColors.success
                        : cancelled
                        ? AppColors.secondary
                        : AppColors.error,
                  ),
                const SizedBox(height: 18),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
                if (widget.orderId.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Order: ${_order?.orderNumber.isNotEmpty == true ? _order!.orderNumber : widget.orderId}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                if (paid)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => context.go(
                        '/order/${_order!.id}',
                        extra: {'order': _order, 'justPlaced': true},
                      ),
                      child: const Text('View order'),
                    ),
                  )
                else if (cancelled && widget.orderId.isNotEmpty)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _isRetrying ? null : _retryPayment,
                      child: Text(
                        _isRetrying ? 'Opening Stripe…' : 'Retry payment',
                      ),
                    ),
                  )
                else if (!cancelled)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _isLoading ? null : _verifyPayment,
                      child: const Text('Refresh payment status'),
                    ),
                  ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => context.go(cancelled ? '/cart' : '/'),
                    child: Text(
                      cancelled ? 'Return to cart' : 'Continue shopping',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
