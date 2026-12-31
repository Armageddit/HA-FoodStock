import '../models/product.dart';
import 'foodstock_api_client.dart';

class ProductService {
  final FoodStockApiClient _api = FoodStockApiClient();

  Future<List<Product>> getProducts() async {
    final list = await _api.getJson('/products') as List<dynamic>;
    return list.map((e) => Product.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Product> createProduct({
    required String barcode,
    required String name,
    String? manufacturer,
    String? category,
    int? defaultStorageLocationId,
  }) async {
    final data = await _api.postJson('/products', {
      'barcode': barcode,
      'name': _limit(name, 255),
      'manufacturer': _limit(manufacturer, 255),
      // Open Food Facts liefert lange Kategorielisten, das Backend erlaubt 120 Zeichen.
      'category': _limit(category?.split(',').first, 120),
      'default_storage_location_id': defaultStorageLocationId,
    });
    return Product.fromJson(data as Map<String, dynamic>);
  }

  static String? _limit(String? value, int max) {
    final text = value?.trim();
    if (text == null || text.isEmpty) return null;
    return text.length <= max ? text : text.substring(0, max);
  }
}
