import 'package:filnera/features/seller/data/models/seller_wallet_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses wallet balances and transaction types from API JSON', () {
    final summary = SellerWalletSummary.fromJson({
      'totalEarnings': '1250.50',
      'availableBalance': 900,
      'pendingClearance': '350',
    });
    final transaction = SellerWalletTransaction.fromJson({
      'id': 'txn-1',
      'amount': '350.00',
      'type': 'credit',
      'status': 'pending',
      'description': 'Order FLN-100',
      'createdAt': '2026-12-22T10:00:00.000Z',
    });

    expect(summary.totalEarnings, 1250.5);
    expect(summary.availableBalance, 900);
    expect(summary.pendingClearance, 350);
    expect(transaction.type, 'credit');
    expect(transaction.status, 'pending');
    expect(transaction.amount, 350);
    expect(transaction.createdAt, DateTime.parse('2026-12-22T10:00:00.000Z'));
  });

  test('rejects unknown wallet transaction types', () {
    expect(
      () => SellerWalletTransaction.fromJson({
        'id': 'txn-2',
        'amount': 10,
        'type': 'transfer',
        'status': 'cleared',
      }),
      throwsFormatException,
    );
  });
}
