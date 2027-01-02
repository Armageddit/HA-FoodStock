import 'dart:typed_data';

import '../core/app_language.dart';
import '../models/ai_prompt.dart';
import '../models/brand.dart';
import '../models/consume_result.dart';
import '../models/inventory_entry.dart';
import '../models/product.dart';
import '../models/scan_result.dart';
import 'api_config.dart';
import 'auth_service.dart';
import 'foodstock_api_client.dart';
import 'offline_cache.dart';
import 'product_images.dart';
import 'server_version.dart';

/// Angaben aus Open Food Facts, passend gekürzt. Fehlendes ist null.
typedef PublicProductData = ({String? name, String? manufacturer, String? category, int? packageSize, String? imageUrl});

class ProductService {
  static const maxImageBytes = 10 * 1024 * 1024;

  final FoodStockApiClient _api = FoodStockApiClient();

  Future<List<Product>> getProducts() async => (await getAllProducts()).where((p) => p.active).toList();

  /// Auch entfernte Produkte, erkennbar an [Product.active].
  Future<List<Product>> getAllProducts() async {
    final list = await OfflineCache.fetch(OfflineCache.products);
    return list.map((e) => Product.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Product> getProduct(int id) async =>
      Product.fromJson(await _api.getJson('/products/$id') as Map<String, dynamic>);

  /// Nur für Administratoren. Das Backend löscht nicht, sondern blendet das
  /// Produkt aus. Eingelagertes und der Verlauf bleiben erhalten.
  Future<void> remove(int id) => AuthService().asAdmin(() => _api.deleteJson('/products/$id'));

  /// Nur für Administratoren. Den Namen verlangt das Backend bei jeder Änderung.
  Future<void> restore(int id, String name) =>
      AuthService().asAdmin(() => _api.patchJson('/products/$id', {'name': name, 'active': true}));

  /// Nur für Administratoren. Ändert den Bestand um [delta] und gibt den neuen
  /// Bestand zurück. Stehen danach zu viele Packungen in der Liste, sagt
  /// [packages], wie viel in welcher fehlt. Dann darf [delta] auch 0 sein.
  /// Mit derselben [operationId] bucht das Backend nur einmal.
  Future<int> correctStock(int id,
      {required int delta,
      required String reason,
      required String operationId,
      List<(InventoryEntry, int)> packages = const []}) async {
    // Ein älterer Server übersieht die Packungen und trägt gar keine aus.
    if (delta < 0 || packages.isNotEmpty) await ServerVersion.require(l10n.forReducing);
    final data = await AuthService().asAdmin(() => _api.postJson('/products/$id/correct', {
          'quantity_delta': delta,
          'reason': reason,
          'client_operation_id': operationId,
          if (packages.isNotEmpty)
            'packages': [for (final (e, quantity) in packages) {'inventory_id': e.id, 'quantity': quantity}],
        }));
    return CorrectResult.fromJson(data as Map<String, dynamic>).stock;
  }

  Future<Product> createProduct({
    required String barcode,
    required String name,
    String? manufacturer,
    String? category,
    int? defaultStorageLocationId,
    int? packageSize,
  }) async {
    final data = await _api.postJson('/products', {
      'barcode': barcode,
      'name': _limit(name, 255),
      'manufacturer': _limit(manufacturer, 255),
      'category': _firstCategory(category),
      'default_storage_location_id': defaultStorageLocationId,
      'package_size': ?packageSize,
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
    int? packageSize,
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
      'package_size': ?packageSize,
    });
    return Product.fromJson(data as Map<String, dynamic>);
  }

  /// Ein weiterer Barcode für dasselbe Produkt, zum Beispiel der vom Sechserpack.
  /// Hat es ihn schon, bleibt dessen Packungsgröße. 409, wenn er zu einem anderen gehört.
  Future<Product> addBarcode(int id, String barcode, int packageSize) => _changeBarcodes(
      () => _api.postJson('/products/$id/barcodes', {'barcode': barcode, 'package_size': packageSize}));

  /// Nur für Administratoren. Gilt für weitere Barcodes, nicht für den Hauptbarcode.
  Future<Product> setBarcodeSize(int id, String barcode, int packageSize) => _changeBarcodes(() =>
      AuthService().asAdmin(() => _api.patchJson(_barcodePath(id, barcode), {'package_size': packageSize})));

  /// Nur für Administratoren. Der Hauptbarcode lässt sich so nicht entfernen.
  Future<Product> removeBarcode(int id, String barcode) =>
      _changeBarcodes(() => AuthService().asAdmin(() => _api.deleteJson(_barcodePath(id, barcode))));

  static String _barcodePath(int id, String barcode) => '/products/$id/barcodes/${Uri.encodeComponent(barcode)}';

  Future<Product> _changeBarcodes(Future<dynamic> Function() request) async {
    final server = ApiConfig.baseUrl;
    await ServerVersion.require(l10n.forThis, ServerVersion.severalBarcodes);
    final product = Product.fromJson(await request() as Map<String, dynamic>);
    await OfflineCache.remember(ProductSuggestion.fromJson(product.toJson()), server: server);
    return product;
  }

  /// Schlägt ein bekanntes Produkt bei Open Food Facts nach, ohne es zu ändern.
  /// null, wenn der Barcode dort unbekannt ist.
  Future<PublicProductData?> publicData(int id) async {
    final dynamic data;
    try {
      data = await _api.getJson('/products/$id/external');
    } on FoodStockApiException catch (e) {
      // So antwortet ein Server, der die Adresse noch nicht kennt.
      if (e.statusCode == 404 && (e.code == 'unknown_address' || e.code == null && e.message == 'Not Found')) {
        throw FoodStockApiException(404, ServerVersion.tooOld(l10n.forThis, '1.0.3'));
      }
      rethrow;
    }
    final found = ScanResult.fromJson(data as Map<String, dynamic>).suggestion;
    if (found == null) return null;
    return (
      name: _limit(found.name, 255),
      manufacturer: _limit(firstEntry(found.manufacturer), 255),
      category: _firstCategory(found.category),
      packageSize: found.packageSize,
      imageUrl: found.remoteImageUrl,
    );
  }

  /// Nur für Administratoren. Der Server sucht das Bild bei Open Food Facts, das
  /// dauert bis zu 20 Sekunden.
  Future<Product> fetchImage(int id) => _changeImage(
      id, () => _api.postJson('/products/$id/image/external', const {}, timeout: ProductImages.timeout));

  /// Nur für Administratoren. Ersetzt ein vorhandenes Bild.
  Future<Product> uploadImage(int id, Uint8List bytes) async {
    final type = imageType(bytes);
    if (type == null) throw FoodStockApiException(415, l10n.imageTypeNotAllowed(app: ApiConfig.productName));
    if (bytes.length > maxImageBytes) throw FoodStockApiException(413, l10n.photoTooLarge);
    return _changeImage(
        id, () => _api.postFile('/products/$id/image', bytes, type, timeout: ProductImages.timeout));
  }

  /// Nur für Administratoren.
  Future<Product> removeImage(int id) => _changeImage(id, () => _api.deleteJson('/products/$id/image'));

  Future<Product> _changeImage(int id, Future<dynamic> Function() request) async {
    final server = ApiConfig.baseUrl;
    // Fotos nimmt schon ein älterer Server an, zeigt sie aber nicht wieder her.
    await ServerVersion.require();
    final data = await AuthService().asAdmin(request);
    await ProductImages.forget(server, id);
    return Product.fromJson(data as Map<String, dynamic>);
  }

  /// Text mit dem aktuellen Vorrat, zum Einfügen in eine KI.
  Future<String> recipePrompt() async =>
      AiPrompt.fromJson(await _api.getJson('/ai/prompt') as Map<String, dynamic>).prompt;

  /// Open Food Facts liefert lange Kategorielisten, das Backend erlaubt 120 Zeichen.
  static String? _firstCategory(String? list) => _limit(firstEntry(list), 120);

  static String? _limit(String? value, int max) {
    final text = value?.trim();
    if (text == null || text.isEmpty) return null;
    if (text.length <= max) return text;
    // Ein Emoji zählt doppelt. Ein halbes am Ende lehnt das Backend ab.
    return text.substring(0, max).replaceFirst(RegExp(r'\p{Cs}$', unicode: true), '').trim();
  }
}
