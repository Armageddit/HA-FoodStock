import '../models/inventory_entry.dart';
import 'foodstock_api_client.dart';

/// Bestandsbuchungen. Jede Buchung trägt eine `client_operation_id`: Wird
/// dieselbe ID nach einem Verbindungsabbruch erneut geschickt, bucht das
/// Backend nicht doppelt.
class InventoryService {
  final FoodStockApiClient _api = FoodStockApiClient();

  /// Alle aktiven Bestände, frühestes MHD zuerst.
  Future<List<InventoryEntry>> getInventory() async {
    final list = await _api.getJson('/inventory') as List<dynamic>;
    return list.map((e) => InventoryEntry.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Das Backend kann nicht nach Produkt filtern, deshalb geschieht das hier.
  Future<List<InventoryEntry>> getInventoryForProduct(int productId) async =>
      (await getInventory()).where((e) => e.productId == productId).toList();

  Future<void> add({
    required int productId,
    required int quantity,
    required String operationId,
    DateTime? expirationDate,
    int? storageLocationId,
  }) async {
    await _api.postJson('/inventory', {
      'product_id': productId,
      'quantity': quantity,
      'expiration_date': expirationDate == null ? null : isoDate(expirationDate),
      'storage_location_id': storageLocationId,
      'client_operation_id': operationId,
    });
  }

  /// Entnimmt Bestand. Das Backend nimmt immer das früheste MHD zuerst (FEFO).
  Future<void> consume({
    required int productId,
    required int quantity,
    required String operationId,
    String reason = 'verbraucht',
  }) async {
    await _api.postJson('/products/$productId/consume', {
      'quantity': quantity,
      'reason': reason,
      'client_operation_id': operationId,
    });
  }
}

String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
