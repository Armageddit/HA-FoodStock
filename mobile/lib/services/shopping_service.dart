import '../models/shopping_item.dart';
import 'foodstock_api_client.dart';

class ShoppingService {
  final FoodStockApiClient _api = FoodStockApiClient();

  Future<List<ShoppingItem>> getItems() async {
    final list = await _api.getJson('/shopping-list') as List<dynamic>;
    return list.map((e) => ShoppingItem.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> setStatus(int productId, String status) =>
      _api.patchJson('/shopping-list/$productId', {'status': status});
}
