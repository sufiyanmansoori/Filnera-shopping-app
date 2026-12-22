import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../address/data/address_store.dart';
import '../../../cart/presentation/providers/cart_provider.dart';
import '../../../orders/data/repositories/order_api_repository.dart';
import '../../data/checkout_intent_store.dart';
import '../../data/stripe_checkout_repository.dart';

enum CheckoutPaymentMethod { stripe, cod }

class PaymentPage extends StatefulWidget {
  const PaymentPage({super.key, this.buyNow = false});

  final bool buyNow;

  @override
  State<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends State<PaymentPage> {
  CheckoutPaymentMethod? _expanded;
  bool _amountExpanded = false;
  bool _isPlacingOrder = false;
  bool _isCheckingStripe = true;
  bool _stripeEnabled = false;
  bool _smsUpdatesEnabled = false;
  String? _stripeStatusError;
  final _orderRepository = OrderApiRepository();
  final _stripeRepository = StripeCheckoutRepository();

  @override
  void initState() {
    super.initState();
    _checkStripeAvailability();
  }

  Future<void> _checkStripeAvailability() async {
    try {
      final enabled = await _stripeRepository.isStripeEnabled();
      if (mounted) setState(() => _stripeEnabled = enabled);
    } catch (_) {
      if (mounted) {
        setState(() {
          _stripeStatusError = 'Could not check online payment setup. Cash on Delivery is still available.';
        });
      }
    } finally {
      if (mounted) setState(() => _isCheckingStripe = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cartProvider = context.watch<CartProvider>();
    final cart = cartProvider.cart;
    final buyNowItem = widget.buyNow ? CheckoutIntentStore.buyNowItem : null;
    final items = widget.buyNow
        ? (buyNowItem == null ? const [] : [buyNowItem])
        : cart.items;
    final hasItems = items.isNotEmpty;
    final subtotal = widget.buyNow ? buyNowItem?.subtotal ?? 0 : cart.subtotal;
    final discount = widget.buyNow
        ? cartProvider.checkoutDiscountFor(subtotal)
        : cart.discount;
    const deliveryFee = 0.0;
    final total = subtotal - discount + deliveryFee;

    return Theme(
      data: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF4F6F8),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF1A2232),
          foregroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppColors.border),
          ),
        ),
        textTheme: ThemeData.light().textTheme.apply(
          bodyColor: AppColors.textPrimary,
          displayColor: AppColors.textPrimary,
        ),
      ),
      child: Scaffold(
        body: CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              title: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Step 3 of 3', style: TextStyle(fontSize: 12)),
                  Text('Payment'),
                ],
              ),
              actions: const [
                Padding(
                  padding: EdgeInsets.only(right: 16),
                  child: Row(
                    children: [
                      Icon(Icons.lock_outline, size: 16),
                      SizedBox(width: 4),
                      Text('Secure checkout', style: TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _amountBanner(subtotal, discount, deliveryFee, total),
                  const SizedBox(height: 12),
                  if (hasItems) ...[
                    _paymentStatusBanner(),
                    const SizedBox(height: 20),
                    const Text(
                      'Choose payment method',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _methodCard(
                      CheckoutPaymentMethod.stripe,
                      Icons.credit_card_outlined,
                      'Pay online with Stripe',
                      _stripeSubtitle,
                      disabled: !_stripeEnabled,
                    ),
                    _methodCard(
                      CheckoutPaymentMethod.cod,
                      Icons.payments_outlined,
                      'Cash on Delivery',
                      'Pay the order total when your delivery arrives',
                    ),
                    if (_expanded == CheckoutPaymentMethod.cod)
                      _cashOnDeliveryDetails(),
                    if (_expanded == CheckoutPaymentMethod.stripe &&
                        _stripeEnabled)
                      _stripeDetails(),
                    const SizedBox(height: 16),
                    _unavailableMethods(),
                  ] else
                    _emptyOrderState(),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String get _stripeSubtitle {
    if (_isCheckingStripe) return 'Checking online payment availability…';
    if (_stripeEnabled) {
      return 'Cards and payment options enabled for your Stripe account';
    }
    return _stripeStatusError ?? 'Online payment setup is not complete';
  }

  Widget _amountBanner(
    double subtotal,
    double discount,
    double deliveryFee,
    double total,
  ) => Card(
    color: const Color(0xFFE8F0FE),
    child: Column(
      children: [
        ListTile(
          title: const Text(
            'Total amount',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                AppFormatters.currency(total),
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Icon(_amountExpanded ? Icons.expand_less : Icons.expand_more),
            ],
          ),
          onTap: () => setState(() => _amountExpanded = !_amountExpanded),
        ),
        if (_amountExpanded) ...[
          _summary('Subtotal', AppFormatters.currency(subtotal)),
          _summary(
            'Discount',
            '-${AppFormatters.currency(discount)}',
            color: AppColors.success,
          ),
          _summary('Delivery and fees', AppFormatters.currency(deliveryFee)),
        ],
      ],
    ),
  );

  Widget _paymentStatusBanner() => Card(
    color: _stripeEnabled ? const Color(0xFFEAF7EF) : const Color(0xFFFFF4E5),
    child: ListTile(
      leading: Icon(
        _stripeEnabled ? Icons.verified_user_outlined : Icons.info_outline,
        color: _stripeEnabled ? AppColors.success : Colors.deepOrange,
      ),
      title: Text(
        _stripeEnabled
            ? 'Secure online checkout is ready'
            : 'Cash on Delivery is available',
        style: const TextStyle(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(
        _stripeEnabled
            ? 'Online payments are processed by Stripe. Supported options '
                  'depend on your Stripe account and region.'
            : 'Online checkout is unavailable until Stripe is configured.',
        style: const TextStyle(color: AppColors.textSecondary),
      ),
    ),
  );

  Widget _methodCard(
    CheckoutPaymentMethod method,
    IconData icon,
    String title,
    String subtitle, {
    bool disabled = false,
  }) {
    final selected = _expanded == method;
    return Card(
      color: disabled ? const Color(0xFFF1F2F4) : Colors.white,
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: !disabled,
        enabled: !disabled,
        label: '$title${disabled ? ', unavailable' : ''}',
        child: ListTile(
          enabled: !disabled,
          leading: CircleAvatar(
            backgroundColor: disabled
                ? const Color(0xFFE2E5E9)
                : const Color(0xFFE8F0FE),
            child: Icon(
              icon,
              color: disabled ? AppColors.muted : AppColors.secondary,
            ),
          ),
          title: Text(
            title,
            style: TextStyle(
              color: disabled ? AppColors.muted : AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          subtitle: Text(
            subtitle,
            style: TextStyle(
              color: disabled ? AppColors.muted : AppColors.textSecondary,
            ),
          ),
          trailing: disabled
              ? const Icon(Icons.lock_outline, color: AppColors.muted)
              : Icon(
                  selected ? Icons.expand_less : Icons.expand_more,
                  color: AppColors.textSecondary,
                ),
          onTap: disabled
              ? null
              : () => setState(() => _expanded = selected ? null : method),
        ),
      ),
    );
  }

  Widget _cashOnDeliveryDetails() => Padding(
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Text(
            'Pay the order total when your delivery arrives.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
        CheckboxListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
          value: _smsUpdatesEnabled,
          onChanged: _isPlacingOrder
              ? null
              : (enabled) =>
                    setState(() => _smsUpdatesEnabled = enabled ?? false),
          title: const Text(
            'Send order updates by SMS',
            style: TextStyle(color: AppColors.textPrimary),
          ),
          subtitle: Text(
            AddressStore.selected.value?.phone ?? 'Delivery phone number',
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          controlAffinity: ListTileControlAffinity.leading,
        ),
        const SizedBox(height: 8),
        _orderButton(
          _isPlacingOrder ? 'Placing order…' : 'Place order',
          _isPlacingOrder ? null : _placeCodOrder,
        ),
      ],
    ),
  );

  Widget _stripeDetails() => Padding(
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(12, 4, 12, 12),
          child: Text(
            'You will be redirected to Stripe to complete payment. '
            'Only methods enabled in your Stripe account will be shown.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
        _orderButton(
          _isPlacingOrder ? 'Opening secure checkout…' : 'Continue to Stripe',
          _isPlacingOrder ? null : _startStripeCheckout,
        ),
      ],
    ),
  );

  Widget _unavailableMethods() => Card(
    child: ExpansionTile(
      leading: const Icon(Icons.more_horiz, color: AppColors.textSecondary),
      title: const Text(
        'Other payment services',
        style: TextStyle(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: const Text(
        'Gift cards and EMI are not available yet',
        style: TextStyle(color: AppColors.textSecondary),
      ),
      children: const [
        ListTile(
          leading: Icon(Icons.card_giftcard_outlined, color: AppColors.muted),
          title: Text('Filnera gift cards'),
          subtitle: Text('Not available yet'),
          enabled: false,
        ),
        ListTile(
          leading: Icon(Icons.calendar_month_outlined, color: AppColors.muted),
          title: Text('EMI'),
          subtitle: Text('Not available yet'),
          enabled: false,
        ),
      ],
    ),
  );

  Widget _emptyOrderState() => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const Icon(
            Icons.shopping_bag_outlined,
            color: AppColors.secondary,
            size: 44,
          ),
          const SizedBox(height: 10),
          const Text(
            'No products to pay for',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 17,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Add a product to your cart before continuing to checkout.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 14),
          _orderButton('Continue shopping', () => context.go('/')),
        ],
      ),
    ),
  );

  Widget _orderButton(String label, VoidCallback? action) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      onPressed: action,
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFFFF9F00),
        foregroundColor: Colors.white,
        disabledBackgroundColor: const Color(0xFFB7BEC8),
        disabledForegroundColor: Colors.white,
      ),
      child: Text(label),
    ),
  );

  Widget _summary(String label, String value, {Color? color}) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: AppColors.textSecondary)),
        Text(
          value,
          style: TextStyle(
            color: color ?? AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );

  Future<void> _placeCodOrder() async {
    final address = AddressStore.selected.value;
    if (address == null) {
      _message('Add a delivery address before placing your order.');
      return;
    }
    if (_isPlacingOrder) return;

    final cartProvider = context.read<CartProvider>();
    final cart = cartProvider.cart;
    final buyNowItem = widget.buyNow ? CheckoutIntentStore.buyNowItem : null;
    final items = buyNowItem == null ? cart.items : [buyNowItem];
    final subtotal = widget.buyNow ? buyNowItem?.subtotal ?? 0 : cart.subtotal;
    final couponCode = widget.buyNow
        ? cartProvider.checkoutCouponFor(subtotal)?.code
        : cartProvider.appliedCoupon?.code;
    if (items.isEmpty) {
      _message('Your cart is empty.');
      return;
    }

    setState(() => _isPlacingOrder = true);
    try {
      final result = await _orderRepository.placeOrder(
        items: items.map((item) => item.toJson()).toList(),
        shippingAddress: address.toJson(),
        paymentMethod: 'cod',
        buyNow: widget.buyNow,
        smsOptIn: _smsUpdatesEnabled,
        couponCode: couponCode,
      );
      if (widget.buyNow) {
        cartProvider.removeCheckoutCoupon();
      } else {
        cartProvider.resetLocal();
      }
      CheckoutIntentStore.clear();
      if (mounted) {
        context.go(
          '/order/${result.id}',
          extra: {'order': result, 'justPlaced': true},
        );
      }
    } on DioException catch (error) {
      final retryOrderId = _retryableOrderId(error);
      if (mounted && retryOrderId != null) {
        context.go(
          Uri(
            path: '/payment-result',
            queryParameters: {'cancelled': 'true', 'order_id': retryOrderId},
          ).toString(),
        );
      } else if (mounted) {
        _message(_apiErrorMessage(error));
      }
    } on FormatException catch (error) {
      if (mounted) _message(error.message);
    } catch (error) {
      if (mounted) _message('Order could not be placed: $error');
    } finally {
      if (mounted) setState(() => _isPlacingOrder = false);
    }
  }

  Future<void> _startStripeCheckout() async {
    if (!_stripeEnabled) {
      _message('Online payment is not configured. Choose Cash on Delivery.');
      return;
    }
    final address = AddressStore.selected.value;
    if (address == null) {
      _message('Add a delivery address before paying.');
      return;
    }
    if (_isPlacingOrder) return;

    final cartProvider = context.read<CartProvider>();
    final cart = cartProvider.cart;
    final buyNowItem = widget.buyNow ? CheckoutIntentStore.buyNowItem : null;
    final items = buyNowItem == null ? cart.items : [buyNowItem];
    final subtotal = widget.buyNow ? buyNowItem?.subtotal ?? 0 : cart.subtotal;
    final couponCode = widget.buyNow
        ? cartProvider.checkoutCouponFor(subtotal)?.code
        : cartProvider.appliedCoupon?.code;
    if (items.isEmpty) {
      _message('Your cart is empty.');
      return;
    }

    setState(() => _isPlacingOrder = true);
    try {
      final session = await _stripeRepository.createCheckout(
        items: items.map((item) => item.toJson()).toList(),
        shippingAddress: address.toJson(),
        buyNow: widget.buyNow,
        smsOptIn: _smsUpdatesEnabled,
        couponCode: couponCode,
      );
      final checkoutUri = Uri.tryParse(session.checkoutUrl);
      if (checkoutUri == null ||
          checkoutUri.scheme != 'https' ||
          checkoutUri.host != 'checkout.stripe.com') {
        throw const FormatException('Stripe returned an invalid checkout URL.');
      }
      final launched = await launchUrl(
        checkoutUri,
        mode: kIsWeb
            ? LaunchMode.platformDefault
            : LaunchMode.externalApplication,
        webOnlyWindowName: kIsWeb ? '_self' : null,
      );
      if (!launched) {
        throw StateError('Could not open Stripe checkout in this browser.');
      }
      if (widget.buyNow) cartProvider.removeCheckoutCoupon();
    } on DioException catch (error) {
      if (mounted) _message(_apiErrorMessage(error));
    } on FormatException catch (error) {
      if (mounted) _message(error.message);
    } catch (error) {
      if (mounted) _message('Could not start Stripe checkout: $error');
    } finally {
      if (mounted) setState(() => _isPlacingOrder = false);
    }
  }

  String _apiErrorMessage(DioException error) {
    final response = error.response?.data;
    if (response is Map && response['message'] is String) {
      return response['message'] as String;
    }
    return 'Could not complete the request. Check your connection and try again.';
  }

  String? _retryableOrderId(DioException error) {
    final response = error.response?.data;
    final details = response is Map ? response['errors'] : null;
    final orderId = details is Map ? details['orderId'] : null;
    return orderId is String && orderId.isNotEmpty ? orderId : null;
  }

  void _message(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
}
