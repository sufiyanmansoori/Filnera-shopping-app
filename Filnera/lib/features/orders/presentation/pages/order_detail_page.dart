import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/models/order_model.dart';
import '../../data/repositories/order_api_repository.dart';

class OrderDetailPage extends StatefulWidget {
  const OrderDetailPage({
    super.key,
    required this.orderId,
    this.initialOrder,
    this.justPlaced = false,
  });

  final String orderId;
  final OrderModel? initialOrder;
  final bool justPlaced;

  @override
  State<OrderDetailPage> createState() => _OrderDetailPageState();
}

class _OrderDetailPageState extends State<OrderDetailPage> {
  final _repository = OrderApiRepository();
  OrderModel? _order;
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _order = widget.initialOrder;
    _loadOrder();
  }

  Future<void> _loadOrder() async {
    setState(() {
      _isLoading = _order == null;
      _error = null;
    });
    try {
      final order = await _repository.fetchOrder(widget.orderId);
      if (mounted) setState(() => _order = order);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    final isAdmin =
        context.watch<AuthProvider>().currentUser?.roles.contains('admin') ??
        false;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Order details'),
        actions: [
          IconButton(
            tooltip: 'Refresh order',
            onPressed: _loadOrder,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _isLoading && order == null
          ? const Center(child: CircularProgressIndicator())
          : order == null
          ? _loadError(context)
          : _orderContent(context, order, isAdmin: isAdmin),
    );
  }

  Widget _loadError(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 52, color: Colors.redAccent),
          const SizedBox(height: 12),
          Text(_error ?? 'Order details could not be loaded.'),
          const SizedBox(height: 14),
          FilledButton(onPressed: _loadOrder, child: const Text('Try again')),
        ],
      ),
    ),
  );

  Widget _orderContent(
    BuildContext context,
    OrderModel order, {
    required bool isAdmin,
  }) {
    final displayNumber = order.orderNumber.isEmpty
        ? order.id
        : order.orderNumber;
    return RefreshIndicator(
      onRefresh: _loadOrder,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: order.status == 'cancelled'
                ? Colors.red.shade50
                : const Color(0xFFEAF7EF),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Icon(
                    order.status == 'cancelled'
                        ? Icons.cancel_outlined
                        : Icons.check_circle,
                    color: order.status == 'cancelled'
                        ? Colors.red
                        : Colors.green,
                    size: 36,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.justPlaced
                              ? 'Order placed successfully'
                              : _statusTitle(order.status),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text('Order $displayNumber'),
                        Text('Status: ${_statusTitle(order.status)}'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.local_shipping_outlined),
              title: Text(
                order.status == 'delivered'
                    ? 'Delivered'
                    : 'Expected by ${_formatDate(context, order.estimatedDelivery)}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text('Tracking ID: ${order.trackingCode}'),
            ),
          ),
          const SizedBox(height: 12),
          _sectionCard(
            title: 'Order progress',
            child: order.statusHistory.isEmpty
                ? Text('Current status: ${_statusTitle(order.status)}')
                : Column(
                    children: order.statusHistory
                        .map((event) => _statusEvent(context, event))
                        .toList(),
                  ),
          ),
          const SizedBox(height: 12),
          _sectionCard(
            title: 'Items',
            child: Column(
              children: [
                for (final item in order.items)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundImage: item.imageUrl.isEmpty
                          ? null
                          : NetworkImage(item.imageUrl),
                      child: item.imageUrl.isEmpty
                          ? const Icon(Icons.shopping_bag_outlined)
                          : null,
                    ),
                    title: Text(item.productName),
                    subtitle: Text('Qty ${item.quantity} • ${item.variant}'),
                    trailing: Text(
                      '₹${item.subtotal.toStringAsFixed(0)}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                const Divider(),
                _priceRow('Total', order.total, bold: true),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Payment: ${_paymentMethodLabel(order.paymentMethod)}'
                    ' • ${_paymentStatusLabel(order.paymentStatus, order.paymentMethod)}',
                  ),
                ),
              ],
            ),
          ),
          if (order.paymentMethod == 'stripe' &&
              order.paymentStatus != 'paid' &&
              order.status == 'pending_payment') ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => context.go(
                Uri(
                  path: '/payment-result',
                  queryParameters: {'cancelled': 'true', 'order_id': order.id},
                ).toString(),
              ),
              icon: const Icon(Icons.lock_outline),
              label: const Text('Continue payment'),
            ),
          ],
          const SizedBox(height: 12),
          _sectionCard(
            title: 'Delivery address',
            child: Text(
              order.shippingAddress.isEmpty
                  ? 'Address unavailable'
                  : order.shippingAddress,
            ),
          ),
          const SizedBox(height: 12),
          _notificationsCard(order),
          if (_hasRetryableNotification(order)) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _isLoading ? null : _retryNotifications,
              icon: const Icon(Icons.refresh),
              label: Text(
                _isLoading
                    ? 'Retrying notifications...'
                    : 'Retry failed notifications',
              ),
            ),
          ],
          if (isAdmin) ...[
            const SizedBox(height: 12),
            _adminStatusControls(context, order),
          ],
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () => context.go('/orders'),
            icon: const Icon(Icons.receipt_long_outlined),
            label: const Text('View all orders'),
          ),
        ],
      ),
    );
  }

  Widget _notificationsCard(OrderModel order) {
    final events = order.latestCustomerNotifications;
    return _sectionCard(
      title: 'Order notifications',
      child: events.isEmpty
          ? const Text('Order updates will appear here.')
          : Column(
              children: events.map((event) {
                final channel = event['channel'] == 'email' ? 'Email' : 'SMS';
                final status = event['status']?.toString() ?? 'pending';
                final destination = event['destination']?.toString() ?? '';
                final message = event['message']?.toString() ?? '';
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    event['channel'] == 'email'
                        ? Icons.email_outlined
                        : Icons.sms_outlined,
                  ),
                  title: Text('$channel: ${_notificationLabel(status)}'),
                  subtitle: Text(
                    [
                      if (destination.isNotEmpty) destination,
                      if (message.isNotEmpty) message,
                    ].join('\n'),
                  ),
                  isThreeLine: message.isNotEmpty,
                );
              }).toList(),
            ),
    );
  }

  bool _hasRetryableNotification(OrderModel order) {
    for (final notification in order.latestCustomerNotifications) {
      if (notification['status'] == 'sent') continue;
      final message = notification['message']?.toString().toLowerCase() ?? '';
      if (message.contains('did not opt in') ||
          message.contains('no destination')) {
        continue;
      }
      return true;
    }
    return false;
  }

  Future<void> _retryNotifications() async {
    setState(() => _isLoading = true);
    try {
      final order = await _repository.retryNotifications(widget.orderId);
      if (!mounted) return;
      setState(() => _order = order);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _hasRetryableNotification(order)
                ? 'A provider still could not deliver the notification. Check the updated details.'
                : 'Notifications sent successfully.',
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not retry notifications: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _adminStatusControls(BuildContext context, OrderModel order) {
    final nextStatus = switch (order.status) {
      'confirmed' => 'processing',
      'processing' => 'packed',
      'packed' => 'shipped',
      'shipped' => 'out_for_delivery',
      'out_for_delivery' => 'delivered',
      _ => null,
    };
    if (nextStatus == null) return const SizedBox.shrink();
    return _sectionCard(
      title: 'Order management',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            onPressed: _isLoading ? null : () => _advanceOrder(nextStatus),
            icon: const Icon(Icons.local_shipping_outlined),
            label: Text('Update to ${_statusTitle(nextStatus)}'),
          ),
          if (order.status != 'out_for_delivery')
            TextButton(
              onPressed: _isLoading ? null : () => _advanceOrder('cancelled'),
              child: const Text('Cancel order'),
            ),
        ],
      ),
    );
  }

  Future<void> _advanceOrder(String status) async {
    setState(() => _isLoading = true);
    try {
      final updated = await _repository.updateOrderStatus(
        widget.orderId,
        status,
      );
      if (mounted) {
        setState(() => _order = updated);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Order status updated to ${_statusTitle(status)}.'),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update order status: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _statusEvent(BuildContext context, Map<String, dynamic> event) {
    final at = DateTime.tryParse(event['at']?.toString() ?? '');
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.check_circle, color: Colors.green),
      title: Text(_statusTitle(event['status']?.toString() ?? 'processing')),
      subtitle: Text(
        [
          event['message']?.toString() ?? '',
          if (at != null) MaterialLocalizations.of(context).formatFullDate(at),
        ].where((part) => part.isNotEmpty).join('\n'),
      ),
      isThreeLine: at != null,
    );
  }

  Widget _sectionCard({required String title, required Widget child}) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          child,
        ],
      ),
    ),
  );

  Widget _priceRow(String label, double price, {bool bold = false}) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(label, style: TextStyle(fontWeight: bold ? FontWeight.w800 : null)),
      Text(
        '₹${price.toStringAsFixed(0)}',
        style: TextStyle(fontWeight: bold ? FontWeight.w800 : null),
      ),
    ],
  );

  String _formatDate(BuildContext context, DateTime? date) {
    if (date == null) return 'Delivery date pending';
    return MaterialLocalizations.of(context).formatMediumDate(date);
  }

  String _notificationLabel(String status) => switch (status) {
    'sent' => 'sent',
    'skipped' => 'not configured',
    'failed' => 'delivery failed',
    _ => status,
  };

  String _statusTitle(String status) => switch (status) {
    'pending_payment' => 'Awaiting payment',
    'confirmed' => 'Order confirmed',
    'processing' => 'Processing',
    'packed' => 'Packed',
    'shipped' => 'Shipped',
    'out_for_delivery' => 'Out for delivery',
    'delivered' => 'Delivered',
    'cancelled' => 'Cancelled',
    _ => status,
  };

  String _paymentMethodLabel(String method) => switch (method) {
    'stripe' => 'Online payment',
    'cod' => 'Cash on Delivery',
    _ => method,
  };

  String _paymentStatusLabel(String status, String method) {
    if (method == 'cod' && status == 'pending') return 'Due on delivery';
    return switch (status) {
      'paid' => 'Paid',
      'failed' => 'Payment failed',
      _ => 'Payment pending',
    };
  }
}
