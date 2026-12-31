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

  Future<StorageLocation> createLocation({required String name, String? description}) async {
    final res = await _client.post('/storage-locations',
        body: jsonEncode({'name': name, if (description != null && description.isNotEmpty) 'description': description}));
    if (res.statusCode == 201) {
      return StorageLocation.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    throw Exception('Fehler beim Erstellen: ${res.statusCode} ${res.body}');
  }

  Future<StorageLocation> updateLocation(int id, {String? name, String? description}) async {
    final res = await _client.put('/storage-locations/$id',
        body: jsonEncode({if (name != null) 'name': name, if (description != null) 'description': description}));
    if (res.statusCode == 200) {
      return StorageLocation.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    throw Exception('Fehler beim Aktualisieren: ${res.statusCode} ${res.body}');
  }

  Future<void> deleteLocation(int id) async {
    final res = await _client.delete('/storage-locations/$id');
    if (res.statusCode != 200 && res.statusCode != 204) {
      throw Exception('Fehler beim Löschen: ${res.statusCode} ${res.body}');
    }
  }
}
