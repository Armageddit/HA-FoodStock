import '../models/storage_location.dart';
import 'foodstock_api_client.dart';
import 'offline_cache.dart';

/// Lagerorte. Anlegen, Umbenennen und Entfernen verlangt Administratorrechte.
class StorageLocationService {
  final FoodStockApiClient _api = FoodStockApiClient();

  Future<List<StorageLocation>> getLocations() async {
    final list = await OfflineCache.fetch(OfflineCache.locations);
    return list.map((e) => StorageLocation.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<StorageLocation> create(String name) async =>
      StorageLocation.fromJson(await _api.postJson('/storage-locations', {'name': name}) as Map<String, dynamic>);

  Future<void> rename(int id, String name) => _api.patchJson('/storage-locations/$id', {'name': name});

  /// Das Backend löscht nicht, sondern blendet den Lagerort aus.
  Future<void> remove(int id) => _api.patchJson('/storage-locations/$id', {'active': false});
}
