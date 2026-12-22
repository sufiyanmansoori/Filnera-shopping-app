class SellerWalletSummary {
  const SellerWalletSummary({
    required this.totalEarnings,
    required this.availableBalance,
    required this.pendingClearance,
  });

  final double totalEarnings;
  final double availableBalance;
  final double pendingClearance;

  factory SellerWalletSummary.fromJson(
    Map<String, dynamic> json,
  ) => SellerWalletSummary(
    totalEarnings: _amount(json['totalEarnings'], 'total earnings'),
    availableBalance: _amount(json['availableBalance'], 'available balance'),
    pendingClearance: _amount(json['pendingClearance'], 'pending clearance'),
  );
}

class SellerWalletTransaction {
  const SellerWalletTransaction({
    required this.id,
    required this.amount,
    required this.type,
    required this.status,
    required this.description,
    required this.createdAt,
  });

  final String id;
  final double amount;
  final String type;
  final String status;
  final String description;
  final DateTime? createdAt;

  factory SellerWalletTransaction.fromJson(Map<String, dynamic> json) {
    final type = json['type']?.toString() ?? '';
    final status = json['status']?.toString() ?? '';
    if (!const {'credit', 'debit', 'withdrawal'}.contains(type) ||
        !const {'pending', 'cleared', 'failed', 'reversed'}.contains(status)) {
      throw const FormatException('The seller wallet transaction is invalid.');
    }

    return SellerWalletTransaction(
      id: json['id']?.toString() ?? '',
      amount: _amount(json['amount'], 'transaction amount'),
      type: type,
      status: status,
      description: json['description']?.toString() ?? '',
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
    );
  }
}

class SellerWalletData {
  const SellerWalletData({required this.summary, required this.transactions});

  final SellerWalletSummary summary;
  final List<SellerWalletTransaction> transactions;
}

double _amount(dynamic value, String field) {
  final amount = value is num ? value.toDouble() : double.tryParse('$value');
  if (amount == null || !amount.isFinite) {
    throw FormatException('The seller wallet $field is invalid.');
  }
  return amount;
}
