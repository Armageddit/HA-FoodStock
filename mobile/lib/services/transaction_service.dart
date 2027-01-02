import '../core/app_language.dart';
import '../models/transaction.dart';
import 'api_config.dart';
import 'auth_service.dart';
import 'foodstock_api_client.dart';

class TransactionService {
  /// Mehr gibt das Backend nicht auf einmal heraus, und blättern kann es nicht.
  static const limit = 500;

  /// Die letzten Buchungen, neueste zuerst. Nur für Administratoren.
  Future<List<Transaction>> getTransactions() => AuthService().asAdmin(() async {
        final list = await FoodStockApiClient().getJson('/transactions?limit=$limit') as List<dynamic>;
        return list.map((e) => Transaction.fromJson(e as Map<String, dynamic>)).toList()
          // Was in einem Zug gebucht wurde, hat dieselbe Uhrzeit.
          ..sort((a, b) => switch (b.createdAt.compareTo(a.createdAt)) { 0 => b.id.compareTo(a.id), final c => c });
      });

  /// Legt zurück, was [withdrawal] entnommen hat, und gibt den neuen Bestand
  /// zurück. Jede Auslagerung nimmt der Server nur einmal zurück.
  Future<int> undo(Transaction withdrawal) => AuthService().asAdmin(() async {
        final answer = await FoodStockApiClient().postJson('/transactions/${withdrawal.id}/undo', const {});
        if (answer case {'status': 'undone' || 'already_applied', 'stock': final int stock}) return stock;
        throw FoodStockApiException(200, l10n.unexpectedAnswer(app: ApiConfig.productName));
      });
}
