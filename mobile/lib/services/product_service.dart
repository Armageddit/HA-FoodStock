import '../models/product.dart';
import 'foodstock_api_client.dart';
import 'dart:convert';

class ProductService {
  final FoodStockApiClient _client = FoodStockApiClient();

  Future<List<Product>> getProducts() async {
    final res = await _client.get('/products');
    if (res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((e) => Product.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }
}
