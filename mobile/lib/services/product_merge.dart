import '../core/app_language.dart';
import '../models/product.dart';
import '../models/scan_result.dart';
import 'api_config.dart';
import 'auth_service.dart';
import 'foodstock_api_client.dart';
import 'new_product_images.dart';
import 'offline_cache.dart';
import 'product_images.dart';
import 'product_service.dart';
import 'server_version.dart';

/// Nur für Administratoren. [source] geht mit Bestand, Verlauf und Barcodes in
/// [target] auf und ist danach weg. Zurück kommt [target], wie es jetzt ist.
///
/// Vorher muss alles gesendet sein, was für [source] wartet.
Future<Product> mergeProducts(Product target, Product source) async {
  final server = ApiConfig.baseUrl, api = FoodStockApiClient();
  await ServerVersion.require(l10n.forThis, ServerVersion.severalBarcodes);
  Product? merged;
  try {
    final data = await AuthService()
        .asAdmin(() => api.postJson('/products/${target.id}/merge', {'source_id': source.id}));
    merged = Product.fromJson(data as Map<String, dynamic>);
  } on FoodStockApiException catch (e) {
    final unclear = e.isOffline || e.statusCode == 404 || e.statusCode >= 500;
    merged = unclear ? await _alreadyMerged(target, source) : null;
    if (merged == null) rethrow;
  }
  await OfflineCache.merge(source.id, ProductSuggestion.fromJson(merged.toJson()), server);
  await ProductImages.forget(server, source.id);
  await ImageQueue().moveTo(target.id, gone: source.id);
  return merged;
}

/// Ob es schon geschehen ist. Die Antwort kann verloren gehen, und ein zweiter
/// Versuch fände [source] dann nicht mehr. Beleg sind seine Barcodes: Jemand anders
/// kann es inzwischen auch mit einem dritten Produkt zusammengeführt haben.
Future<Product?> _alreadyMerged(Product target, Product source) async {
  final products = ProductService();
  try {
    await products.getProduct(source.id);
    return null;
  } on FoodStockApiException catch (e) {
    if (e.statusCode != 404) return null;
  }
  final Product now;
  try {
    now = await products.getProduct(target.id);
  } on FoodStockApiException catch (_) {
    return null;
  }
  final codes = source.barcodes;
  if (codes.isNotEmpty && codes.every(now.barcodes.contains)) return now;
  throw FoodStockApiException(
      404,
      codes.isEmpty
          ? l10n.mergeUnclear(source: source.name, target: now.name, amount: amountText(now.stock, now.unit))
          : l10n.mergeFailed(source: source.name, target: now.name));
}
