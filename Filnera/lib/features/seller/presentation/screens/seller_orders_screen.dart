import 'package:material_ui/material_ui.dart';

import '../../data/models/seller_models.dart';
import '../../data/seller_repository.dart';

class SellerOrdersScreen extends StatefulWidget {
  const SellerOrdersScreen({super.key});

  @override
  State<SellerOrdersScreen> createState() => _SellerOrdersScreenState();
}

class _SellerOrdersScreenState extends State<SellerOrdersScreen> {
  final _repository = SellerRepository();
  List<SellerOrder> _orders = const [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      _orders = await _repository.getOrders();
    } catch (error) {
      _error = 'Unable to load incoming orders: $error';
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Incoming orders'),
      actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
    ),
    body: _isLoading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(_error!, textAlign: TextAlign.center),
                ),
                FilledButton(onPressed: _load, child: const Text('Retry')),
              ],
            ),
          )
        : _orders.isEmpty
        ? const Center(
            child: Text('Orders with your products will appear here.'),
          )
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _orders.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) => _orderCard(_orders[index]),
            ),
          ),
  );

  Widget _orderCard(SellerOrder order) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  order.orderNumber,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              Chip(label: Text(order.status.replaceAll('_', ' '))),
            ],
          ),
          Text(
            order.createdAt?.toLocal().toString().split('.').first ??
                'Order date unavailable',
          ),
          if (order.estimatedDelivery != null)
            Text(
              'Estimated delivery: '
              '${order.estimatedDelivery!.toLocal().toString().split('.').first}',
            ),
          if (order.trackingCode.isNotEmpty)
            Text('Tracking ID: ${order.trackingCode}'),
          const Divider(height: 22),
          for (final item in order.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                '${item.name} × ${item.quantity}  •  ₹${(item.unitPrice * item.quantity).toStringAsFixed(2)}',
              ),
            ),
          Text(
            'Customer: ${order.buyerName}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (order.deliveryAddress.isNotEmpty)
            Text('Deliver to: ${order.deliveryAddress}'),
          const SizedBox(height: 8),
          Text(
            'Your items: ₹${order.total.toStringAsFixed(2)}',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          const Text(
            'Order status is managed by Filnera support at this time.',
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
        ],
      ),
    ),
  );
}
