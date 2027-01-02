import '../core/app_language.dart';
import '../models/shopping_item.dart';
import 'api_config.dart';
import 'foodstock_api_client.dart';
import 'offline_cache.dart';

/// Einkaufsliste. Abgehakt wird über `Outbox.mark`, damit es auch ohne Verbindung geht.
class ShoppingService {
  final FoodStockApiClient _api = FoodStockApiClient();

  Future<List<ShoppingItem>> getItems() async {
    final list = await OfflineCache.fetch(OfflineCache.shopping);
    return [for (final e in list) ShoppingItem.fromJson(e as Map<String, dynamic>)];
  }

  Future<void> setStatus(int productId, String status) async {
    final answer = await _api.patchJson('/shopping-list/$productId', {'status': status});
    // Ein fremdes WLAN kann auf jede Anfrage mit etwas Eigenem antworten.
    if (answer is! Map || answer['status'] != status) {
      throw FoodStockApiException(200, l10n.unexpectedAnswer(app: ApiConfig.productName));
    }
  }
}
