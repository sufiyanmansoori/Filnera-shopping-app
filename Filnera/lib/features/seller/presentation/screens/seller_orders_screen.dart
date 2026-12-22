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
  final Set<String> _updatingOrderIds = {};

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
        : DefaultTabController(
            length: 5,
            child: Column(
              children: [
                const TabBar(
                  isScrollable: true,
                  tabs: [
                    Tab(text: 'New'),
                    Tab(text: 'Packed'),
                    Tab(text: 'Shipped'),
                    Tab(text: 'Delivered'),
                    Tab(text: 'Cancelled'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: List.generate(5, (tabIndex) {
                      final orders = _ordersForTab(tabIndex);
                      if (orders.isEmpty) {
                        return RefreshIndicator(
                          onRefresh: _load,
                          child: ListView(
                            children: const [
                              SizedBox(height: 140),
                              Center(
                                child: Text('No orders in this category.'),
                              ),
                            ],
                          ),
                        );
                      }
                      return RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: orders.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) =>
                              _orderCard(orders[index]),
                        ),
                      );
                    }),
                  ),
                ),
              ],
            ),
          ),
  );

  List<SellerOrder> _ordersForTab(int index) {
    final statuses = switch (index) {
      0 => const {'confirmed', 'processing'},
      1 => const {'packed'},
      2 => const {'shipped', 'out_for_delivery'},
      3 => const {'delivered'},
      _ => const {'cancelled'},
    };
    return _orders.where((order) => statuses.contains(order.status)).toList();
  }

  Future<void> _changeStatus(
    SellerOrder order, {
    required String status,
    String trackingCode = '',
  }) async {
    setState(() => _updatingOrderIds.add(order.id));
    try {
      await _repository.updateOrderStatus(
        order.id,
        status: status,
        trackingCode: trackingCode,
      );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Order marked ${status.replaceAll('_', ' ')}.'),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Order could not be updated: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _updatingOrderIds.remove(order.id));
    }
  }

  Future<void> _shipOrder(SellerOrder order) async {
    final controller = TextEditingController();
    final trackingCode = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Carrier tracking ID'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 80,
          decoration: const InputDecoration(
            labelText: 'Tracking ID',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isNotEmpty) Navigator.pop(context, value);
            },
            child: const Text('Ship order'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (trackingCode != null && trackingCode.isNotEmpty) {
      await _changeStatus(order, status: 'shipped', trackingCode: trackingCode);
    }
  }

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
            'Customer: ${_maskedName(order.buyerName)}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (order.deliveryAddress.isNotEmpty)
            Text('Deliver to: ${order.deliveryAddress}'),
          const SizedBox(height: 8),
          Text(
            'Your items: ₹${order.total.toStringAsFixed(2)}',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          if (order.statusHistory.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                order.statusHistory.last['message']?.toString() ?? '',
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ),
          if (order.status == 'confirmed' || order.status == 'processing')
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: _updatingOrderIds.contains(order.id)
                    ? null
                    : () => _changeStatus(order, status: 'packed'),
                child: Text(
                  _updatingOrderIds.contains(order.id)
                      ? 'Updating...'
                      : 'Pack order',
                ),
              ),
            )
          else if (order.status == 'packed')
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: _updatingOrderIds.contains(order.id)
                    ? null
                    : () => _shipOrder(order),
                child: Text(
                  _updatingOrderIds.contains(order.id)
                      ? 'Updating...'
                      : 'Ship order',
                ),
              ),
            ),
        ],
      ),
    ),
  );

  String _maskedName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed == 'Customer') return 'Customer';
    return '${trimmed.substring(0, 1)}***';
  }
}
