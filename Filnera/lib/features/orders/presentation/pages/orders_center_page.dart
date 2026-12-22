import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../data/models/order_model.dart';
import '../../data/repositories/order_api_repository.dart';

class OrdersCenterPage extends StatefulWidget {
  const OrdersCenterPage({super.key});

  @override
  State<OrdersCenterPage> createState() => _OrdersCenterPageState();
}

class _OrdersCenterPageState extends State<OrdersCenterPage> {
  final _repository = OrderApiRepository();
  late Future<List<OrderModel>> _orders;

  @override
  void initState() {
    super.initState();
    _orders = _repository.fetchOrders();
  }

  void _reload() {
    setState(() => _orders = _repository.fetchOrders());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('My orders'),
      actions: [
        IconButton(
          tooltip: 'Refresh orders',
          onPressed: _reload,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: FutureBuilder<List<OrderModel>>(
      future: _orders,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _MessageState(
            icon: Icons.cloud_off_outlined,
            message: 'We could not load your orders.',
            actionLabel: 'Try again',
            onAction: _reload,
          );
        }
        final orders = snapshot.data ?? const <OrderModel>[];
        if (orders.isEmpty) {
          return _MessageState(
            icon: Icons.receipt_long_outlined,
            message: 'Your orders will appear here after checkout.',
            actionLabel: 'Start shopping',
            onAction: () => context.go('/'),
          );
        }
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: orders.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final order = orders[index];
              final firstItem = order.items.isEmpty
                  ? 'Order items'
                  : order.items.first.productName;
              return Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  contentPadding: const EdgeInsets.all(14),
                  leading: CircleAvatar(
                    child: order.items.isEmpty
                        ? const Icon(Icons.shopping_bag_outlined)
                        : Text('${order.items.length}'),
                  ),
                  title: Text(
                    order.orderNumber.isEmpty
                        ? 'Order ${order.id}'
                        : order.orderNumber,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(
                      '$firstItem\n${_statusLabel(order.status)} • '
                      '${_deliveryText(context, order.estimatedDelivery)}',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  isThreeLine: true,
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/order/${order.id}', extra: order),
                ),
              );
            },
          ),
        );
      },
    ),
  );
}

String _statusLabel(String status) => switch (status) {
  'pending_payment' => 'Awaiting payment',
  'confirmed' => 'Order confirmed',
  'processing' => 'Being prepared',
  'packed' => 'Packed',
  'shipped' => 'Shipped',
  'out_for_delivery' => 'Out for delivery',
  'delivered' => 'Delivered',
  'cancelled' => 'Cancelled',
  _ => status,
};

String _deliveryText(BuildContext context, DateTime? date) {
  if (date == null) return 'Delivery date pending';
  return 'Arriving ${MaterialLocalizations.of(context).formatMediumDate(date)}';
}

class _MessageState extends StatelessWidget {
  const _MessageState({
    required this.icon,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: Colors.grey),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 18),
            FilledButton(onPressed: onAction, child: Text(actionLabel)),
          ],
        ),
      ),
    );
  }
}
