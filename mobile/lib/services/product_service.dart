import '../models/ai_prompt.dart';
import '../models/brand.dart';
import '../models/consume_result.dart';
import '../models/product.dart';
import '../models/scan_result.dart';
import 'auth_service.dart';
import 'foodstock_api_client.dart';
import 'offline_cache.dart';

/// Angaben aus Open Food Facts, passend gekürzt. Fehlendes ist null.
typedef PublicProductData = ({String? name, String? manufacturer, String? category});

class ProductService {
  final FoodStockApiClient _api = FoodStockApiClient();

  Future<List<Product>> getProducts() async {
    final list = await OfflineCache.fetch(OfflineCache.products);
    return list.map((e) => Product.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Auch entfernte Produkte, erkennbar an [Product.active].
  Future<List<Product>> getAllProducts() async {
    final list = await _api.getJson('/products?include_inactive=true') as List<dynamic>;
    return list.map((e) => Product.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Product> getProduct(int id) async =>
      Product.fromJson(await _api.getJson('/products/$id') as Map<String, dynamic>);

  /// Nur für Administratoren. Das Backend löscht nicht, sondern blendet das
  /// Produkt aus. Eingelagertes und der Verlauf bleiben erhalten.
  Future<void> remove(int id) => AuthService().asAdmin(() => _api.deleteJson('/products/$id'));

  /// Nur für Administratoren. Den Namen verlangt das Backend bei jeder Änderung.
  Future<void> restore(Product p) =>
      AuthService().asAdmin(() => _api.patchJson('/products/${p.id}', {'name': p.name, 'active': true}));

  /// Nur für Administratoren. Ändert den Bestand um [delta] und gibt den neuen
  /// Bestand zurück. Mit derselben [operationId] bucht das Backend nur einmal.
  Future<int> correctStock(int id, {required int delta, required String reason, required String operationId}) async {
    final data = await AuthService().asAdmin(() => _api.postJson('/products/$id/correct', {
          'quantity_delta': delta,
          'reason': reason,
          'client_operation_id': operationId,
        }));
    return CorrectResult.fromJson(data as Map<String, dynamic>).stock;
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
      'category': _firstCategory(category),
      'default_storage_location_id': defaultStorageLocationId,
    });
    return Product.fromJson(data as Map<String, dynamic>);
  }

  /// Nur für Administratoren. Leere Texte löschen die Angabe.
  Future<Product> updateProduct(
    int id, {
    required String name,
    required String manufacturer,
    required String category,
    required String barcode,
    required String unit,
    required int? defaultStorageLocationId,
    required int minimumStock,
    required int? idealStock,
  }) async {
    final data = await _api.patchJson('/products/$id', {
      'name': _limit(name, 255),
      'manufacturer': _limit(manufacturer, 255),
      'category': _limit(category, 120),
      'barcode': _limit(barcode, 32),
      'unit': unit,
      'default_storage_location_id': defaultStorageLocationId,
      'minimum_stock': minimumStock,
      'ideal_stock': idealStock,
    });
    return Product.fromJson(data as Map<String, dynamic>);
  }

  /// Schlägt ein bekanntes Produkt bei Open Food Facts nach, ohne es zu ändern.
  /// null, wenn der Barcode dort unbekannt ist.
  Future<PublicProductData?> publicData(int id) async {
    final dynamic data;
    try {
      data = await _api.getJson('/products/$id/external');
    } on FoodStockApiException catch (e) {
      // So antwortet ein Server, der die Adresse noch nicht kennt.
      if (e.statusCode == 404 && e.message == 'Not Found') {
        throw const FoodStockApiException(404, 'Dafür braucht der Server FoodStock 1.0.3 oder neuer.');
      }
      rethrow;
    }
    final found = ScanResult.fromJson(data as Map<String, dynamic>).suggestion;
    if (found == null) return null;
    return (
      name: _limit(found.name, 255),
      manufacturer: _limit(firstEntry(found.manufacturer), 255),
      category: _firstCategory(found.category),
    );
  }

  /// Text mit dem aktuellen Vorrat, zum Einfügen in eine KI.
  Future<String> recipePrompt() async =>
      AiPrompt.fromJson(await _api.getJson('/ai/prompt') as Map<String, dynamic>).prompt;

  /// Open Food Facts liefert lange Kategorielisten, das Backend erlaubt 120 Zeichen.
  static String? _firstCategory(String? list) => _limit(firstEntry(list), 120);

  static String? _limit(String? value, int max) {
    final text = value?.trim();
    if (text == null || text.isEmpty) return null;
    return text.length <= max ? text : text.substring(0, max);
  }
}
