import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../data/models/seller_models.dart';
import '../../data/seller_repository.dart';

class SellerDashboardScreen extends StatefulWidget {
  const SellerDashboardScreen({super.key});

  @override
  State<SellerDashboardScreen> createState() => _SellerDashboardScreenState();
}

class _SellerDashboardScreenState extends State<SellerDashboardScreen> {
  final _repository = SellerRepository();
  final _displayName = TextEditingController();
  final _shopName = TextEditingController();
  final _phone = TextEditingController();
  final _description = TextEditingController();
  SellerProfile? _profile;
  SellerDashboardStats? _stats;
  List<SellerOrder> _orders = const [];
  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _displayName.dispose();
    _shopName.dispose();
    _phone.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final profile = await _repository.getProfile();
      _profile = profile;
      if (profile != null) {
        _stats = await _repository.getDashboard();
        _orders = await _repository.getOrders();
      }
    } catch (error) {
      _error = 'Unable to load seller information: $error';
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _register() async {
    if (_displayName.text.trim().isEmpty ||
        _shopName.text.trim().isEmpty ||
        _phone.text.trim().length < 7) {
      setState(() => _error = 'Enter your name, shop name, and valid phone.');
      return;
    }
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      await _repository.register(
        displayName: _displayName.text.trim(),
        shopName: _shopName.text.trim(),
        phone: _phone.text.trim(),
        description: _description.text.trim(),
      );
      await _load();
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Seller account could not be created: $error');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Seller Center')),
    body: _isLoading
        ? const Center(child: CircularProgressIndicator())
        : _error != null && _profile == null
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _load, child: const Text('Retry')),
                ],
              ),
            ),
          )
        : _profile == null
        ? _buildRegistration()
        : _buildDashboard(),
  );

  Widget _buildRegistration() => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      const Icon(Icons.storefront_outlined, size: 56),
      const SizedBox(height: 12),
      const Text(
        'Start selling on Filnera',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 8),
      const Text(
        'Create your seller profile to list products and manage incoming orders.',
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 22),
      _field(_displayName, 'Contact name'),
      _field(_shopName, 'Shop name'),
      _field(_phone, 'Contact phone', keyboardType: TextInputType.phone),
      _field(_description, 'Shop description', maxLines: 3),
      if (_error != null) _errorBanner(_error!),
      FilledButton(
        onPressed: _isSaving ? null : _register,
        child: Text(
          _isSaving ? 'Creating seller account...' : 'Become a seller',
        ),
      ),
    ],
  );

  Widget _buildDashboard() {
    final stats = _stats;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.storefront)),
              title: Text(_profile!.shopName),
              subtitle: Text('Seller rating unavailable • ${_profile!.email}'),
              trailing: IconButton(
                tooltip: 'Edit shop profile',
                onPressed: () => context.push('/seller/profile'),
                icon: const Icon(Icons.edit_outlined),
              ),
            ),
          ),
          if (_error != null) _errorBanner(_error!),
          if (stats != null) ...[
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth > 680 ? 4 : 2;
                final cards = [
                  _StatCard(
                    title: 'Products',
                    value: '${stats.totalProducts}',
                    icon: Icons.inventory_2_outlined,
                  ),
                  _StatCard(
                    title: 'Gross order value',
                    value: _money(stats.grossOrderValue),
                    icon: Icons.currency_rupee,
                  ),
                  _StatCard(
                    title: 'Total orders',
                    value: '${stats.totalOrders}',
                    icon: Icons.receipt_long_outlined,
                  ),
                  _StatCard(
                    title: 'Pending orders',
                    value: '${stats.pendingOrders}',
                    icon: Icons.local_shipping_outlined,
                  ),
                ];
                return GridView.count(
                  crossAxisCount: columns,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  childAspectRatio: columns == 2 ? 1.65 : 1.45,
                  children: cards,
                );
              },
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Recent orders',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
              TextButton(
                onPressed: () => context.push('/seller/orders'),
                child: const Text('View all'),
              ),
            ],
          ),
          if (_orders.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('No orders with your products yet.'),
            )
          else
            for (final order in _orders.take(5))
              Card(
                child: ListTile(
                  leading: const Icon(Icons.receipt_long_outlined),
                  title: Text(order.orderNumber),
                  subtitle: Text(
                    '${order.status.replaceAll('_', ' ')} • '
                    '${order.createdAt?.toLocal().toString().split('.').first ?? 'Date unavailable'}',
                  ),
                  trailing: Text(_money(order.total)),
                ),
              ),
          const SizedBox(height: 12),
          const Text(
            'Manage your shop',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth > 680 ? 4 : 2;
              return GridView.count(
                crossAxisCount: columns,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: columns == 2 ? 1.45 : 1.35,
                children: [
                  _SellerActionCard(
                    icon: Icons.add_box_outlined,
                    title: 'Add product',
                    subtitle: 'Create a listing',
                    onTap: () => context.push('/seller/add-product'),
                  ),
                  _SellerActionCard(
                    icon: Icons.inventory_2_outlined,
                    title: 'My products',
                    subtitle: '${stats?.totalProducts ?? 0} listings',
                    onTap: () => context.push('/seller/products'),
                  ),
                  _SellerActionCard(
                    icon: Icons.receipt_long_outlined,
                    title: 'Orders',
                    subtitle: '${stats?.pendingOrders ?? 0} to process',
                    onTap: () => context.push('/seller/orders'),
                  ),
                  _SellerActionCard(
                    icon: Icons.store_mall_directory_outlined,
                    title: 'Shop profile',
                    subtitle: 'Contact and shop details',
                    onTap: () => context.push('/seller/profile'),
                  ),
                  _SellerActionCard(
                    icon: Icons.account_balance_wallet_outlined,
                    title: 'Wallet & payments',
                    subtitle: 'Earnings and transaction history',
                    onTap: () => context.push('/seller/wallet'),
                  ),
                ],
              );
            },
          ),
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text(
              'Payouts and bank verification are not enabled in this seller setup.',
              style: TextStyle(color: Colors.grey),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType? keyboardType,
    int maxLines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    ),
  );

  Widget _errorBanner(String message) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(message, style: const TextStyle(color: Colors.red)),
  );

  String _money(double value) => '₹${value.toStringAsFixed(2)}';
}

class _SellerActionCard extends StatelessWidget {
  const _SellerActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.orange.shade800),
            const SizedBox(height: 10),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 3),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      ),
    ),
  );
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
  });

  final String title;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 28),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(title, textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}
