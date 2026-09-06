import 'dart:convert';
import 'foodstock_api_client.dart';

class InventoryService {
  final FoodStockApiClient _client = FoodStockApiClient();

  Future<Map<String, dynamic>?> consume(int productId, int quantity, String reason) async {
    final res = await _client.post('/products/$productId/consume', body: jsonEncode({'quantity': quantity, 'reason': reason}));
    if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    return null;
  }
}
