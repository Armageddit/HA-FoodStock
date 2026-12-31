import '../models/storage_location.dart';
import 'foodstock_api_client.dart';
import 'dart:convert';

class StorageLocationService {
  final FoodStockApiClient _client;
  StorageLocationService() : _client = FoodStockApiClient();

  Future<List<StorageLocation>> getLocations() async {
    final res = await _client.get('/storage-locations');
    if (res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((e) => StorageLocation.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }
}
