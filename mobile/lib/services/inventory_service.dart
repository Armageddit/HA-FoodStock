import '../core/app_language.dart';
import '../models/inventory_entry.dart';
import 'api_config.dart';
import 'foodstock_api_client.dart';
import 'offline_cache.dart';
import 'server_version.dart';

/// Bestandsbuchungen. Jede Buchung trägt eine `client_operation_id`: Wird
/// dieselbe ID nach einem Verbindungsabbruch erneut geschickt, bucht das
/// Backend nicht doppelt. Zurück kommt der Bestand des Produkts nach der
/// Buchung, oder null, wenn der Server ihn nicht nennt.
class InventoryService {
  final FoodStockApiClient _api = FoodStockApiClient();

  /// Alle aktiven Bestände, frühestes MHD zuerst.
  Future<List<InventoryEntry>> getInventory() async {
    final list = await OfflineCache.fetch(OfflineCache.inventory);
    return list.map((e) => InventoryEntry.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Das Backend kann nicht nach Produkt filtern, deshalb geschieht das hier.
  Future<List<InventoryEntry>> getInventoryForProduct(int productId) async =>
      (await getInventory()).where((e) => e.productId == productId).toList();

  /// [settleMissing] sagt, ob ein Minus im Bestand aus dieser Packung stammt.
  /// Dann vorher [ServerVersion.require] fragen, ein älterer Server übersieht es.
  /// [packageSize] merkt er sich ab 1.0.6 beim Produkt, ab 1.0.7 bei [barcode].
  /// [quantity] bleibt in Stück.
  Future<int?> add({
    required int productId,
    required int quantity,
    required String operationId,
    DateTime? expirationDate,
    int? storageLocationId,
    bool? settleMissing,
    String? barcode,
    int? packageSize,
  }) async {
    return _confirm(await _api.postJson('/inventory', {
      'product_id': productId,
      'quantity': quantity,
      'expiration_date': expirationDate == null ? null : isoDate(expirationDate),
      'storage_location_id': storageLocationId,
      'settle_missing': ?settleMissing,
      'barcode': ?barcode,
      'package_size': ?packageSize,
      'client_operation_id': operationId,
    }));
  }

  /// Entnimmt Bestand, ohne [inventoryId] das früheste MHD zuerst (FEFO).
  ///
  /// Vorher [ServerVersion.require] fragen, wenn eine Packung gewählt ist: Ein
  /// älterer Server übersieht sie und entnimmt trotzdem.
  Future<int?> consume({
    required int productId,
    required int quantity,
    required String operationId,
    int? inventoryId,
    String reason = 'verbraucht',
  }) async {
    return _confirm(await _api.postJson('/products/$productId/consume', {
      'quantity': quantity,
      'inventory_id': ?inventoryId,
      'reason': reason,
      'client_operation_id': operationId,
    }));
  }

  /// Gebucht ist erst, was FoodStock bestätigt. Ein fremdes WLAN kann auf jede
  /// Anfrage mit einer eigenen Seite antworten.
  static int? _confirm(dynamic answer) {
    if (answer is! Map || answer['status'] is! String) {
      throw FoodStockApiException(200, l10n.unexpectedAnswer(app: ApiConfig.productName));
    }
    return answer['stock'] as int?;
  }
}

String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
