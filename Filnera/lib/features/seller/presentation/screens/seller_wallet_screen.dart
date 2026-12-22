import 'package:material_ui/material_ui.dart';

import '../../data/models/seller_wallet_models.dart';
import '../../data/repositories/wallet_repository.dart';

class SellerWalletScreen extends StatefulWidget {
  const SellerWalletScreen({super.key});

  @override
  State<SellerWalletScreen> createState() => _SellerWalletScreenState();
}

class _SellerWalletScreenState extends State<SellerWalletScreen> {
  final _repository = WalletRepository();
  SellerWalletData? _wallet;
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
      _wallet = await _repository.getWalletData();
    } catch (error) {
      _error = 'Unable to load seller wallet: $error';
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showWithdrawalNotice() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Withdrawals are not enabled'),
      content: const Text(
        'This demo does not submit a withdrawal request or move money. '
        'Secure payout processing is not configured for this seller account.',
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Understood'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Seller wallet'),
      actions: [
        IconButton(
          onPressed: _isLoading ? null : _load,
          tooltip: 'Refresh wallet',
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: _isLoading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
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
        : _buildWallet(_wallet!),
  );

  Widget _buildWallet(SellerWalletData wallet) => RefreshIndicator(
    onRefresh: _load,
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _summaryCard(wallet.summary),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _showWithdrawalNotice,
          icon: const Icon(Icons.lock_outline),
          label: const Text('Request withdrawal (demo only)'),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 8, bottom: 20),
          child: Text(
            'Balances are ledger information only and cannot currently be withdrawn. '
            'Pending clearance is based on pending credit entries.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
        ),
        const Text(
          'Transaction history',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        if (wallet.transactions.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'No wallet transactions yet. Earnings will appear after the '
                'backend records verified seller ledger entries.',
                textAlign: TextAlign.center,
              ),
            ),
          )
        else
          for (final transaction in wallet.transactions)
            _transactionTile(transaction),
      ],
    ),
  );

  Widget _summaryCard(SellerWalletSummary summary) => Card(
    color: Theme.of(context).colorScheme.primaryContainer,
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Available balance',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _money(summary.availableBalance),
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _summaryValue('Total earnings', summary.totalEarnings),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _summaryValue(
                  'Pending clearance',
                  summary.pendingClearance,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _summaryValue(String label, double value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(fontSize: 12)),
      const SizedBox(height: 3),
      Text(_money(value), style: const TextStyle(fontWeight: FontWeight.w700)),
    ],
  );

  Widget _transactionTile(SellerWalletTransaction transaction) {
    final isCredit = transaction.type == 'credit';
    final color = isCredit ? Colors.green.shade700 : Colors.red.shade700;
    final sign = isCredit ? '+' : '-';
    final title = transaction.description.isNotEmpty
        ? transaction.description
        : switch (transaction.type) {
            'credit' => 'Seller earnings',
            'withdrawal' => 'Withdrawal',
            _ => 'Account debit',
          };
    final date = transaction.createdAt?.toLocal();

    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.1),
          child: Icon(
            isCredit ? Icons.arrow_downward : Icons.arrow_upward,
            color: color,
          ),
        ),
        title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${transaction.status} • '
          '${date == null ? 'Date unavailable' : date.toString().split('.').first}',
        ),
        trailing: Text(
          '$sign${_money(transaction.amount)}',
          style: TextStyle(color: color, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }

  String _money(double amount) => '₹${amount.toStringAsFixed(2)}';
}
