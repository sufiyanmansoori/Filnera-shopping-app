import '../../../../core/network/api_client.dart';
import '../models/seller_wallet_models.dart';

class WalletRepository {
  WalletRepository({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient();

  final ApiClient _apiClient;

  Future<SellerWalletData> getWalletData() async {
    final response = await _apiClient.get('/sellers/wallet');
    final data = _data(response.data);
    final summary = data['summary'];
    if (summary is! Map) {
      throw const FormatException('The seller wallet summary is invalid.');
    }
    final transactions = data['transactions'];
    if (transactions is! List) {
      throw const FormatException(
        'The seller wallet transactions are invalid.',
      );
    }
    return SellerWalletData(
      summary: SellerWalletSummary.fromJson(Map<String, dynamic>.from(summary)),
      transactions: transactions.map((transaction) {
        if (transaction is! Map) {
          throw const FormatException(
            'The seller wallet transaction is invalid.',
          );
        }
        return SellerWalletTransaction.fromJson(
          Map<String, dynamic>.from(transaction),
        );
      }).toList(),
    );
  }

  Future<List<SellerWalletTransaction>> getTransactions() async =>
      (await getWalletData()).transactions;

  Future<SellerWalletSummary> getBalanceSummary() async =>
      (await getWalletData()).summary;

  Map<String, dynamic> _data(dynamic response) {
    if (response is Map && response['data'] is Map) {
      return Map<String, dynamic>.from(response['data'] as Map);
    }
    throw const FormatException(
      'The server returned an invalid wallet response.',
    );
  }
}
