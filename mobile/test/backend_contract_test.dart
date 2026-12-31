@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/services/api_config.dart';
import 'package:foodstockmobile/services/connection_check.dart';
import 'package:foodstockmobile/services/dashboard_service.dart';
import 'package:foodstockmobile/services/foodstock_api_client.dart';
import 'package:foodstockmobile/services/inventory_service.dart';
import 'package:foodstockmobile/services/product_service.dart';
import 'package:foodstockmobile/services/scan_service.dart';
import 'package:foodstockmobile/services/shopping_service.dart';
import 'package:foodstockmobile/services/storage_location_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// Läuft gegen ein echtes, lokal gestartetes Backend mit leerer Testdatenbank:
/// FOODSTOCK_TEST_URL, FOODSTOCK_TEST_USER und FOODSTOCK_TEST_PASSWORD setzen.
/// Schreibt Testdaten und lehnt deshalb alles außer localhost ab.
void main() {
  final url = Platform.environment['FOODSTOCK_TEST_URL'];

  test('alle Aufrufe der App passen zum echten Backend', () async {
    expect(Uri.parse(url!).host, anyOf('127.0.0.1', 'localhost'));
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    await ApiConfig.setBaseUrl(url);
    final api = FoodStockApiClient();
    expect((await checkConnection(url)).ok, isTrue);

    final login = await api.login(
        Platform.environment['FOODSTOCK_TEST_USER']!, Platform.environment['FOODSTOCK_TEST_PASSWORD']!);
    api.setAccessToken((login as Map)['access_token'] as String);
    expect((await checkConnection(url)).message, contains('gültig'));

    final id = const Uuid().v4;
    final barcode = DateTime.now().millisecondsSinceEpoch.toString().substring(0, 13);
    final locations = StorageLocationService();
    final place = await locations.create('Test $barcode');
    await locations.rename(place.id, 'Keller $barcode');
    expect((await locations.getLocations()).map((l) => l.name), contains('Keller $barcode'));

    final product =
        await ProductService().createProduct(barcode: barcode, name: 'Milch', defaultStorageLocationId: place.id);
    final inventory = InventoryService();
    final soon = DateTime(2031, 5, 1), late = DateTime(2031, 8, 1);
    await inventory.add(productId: product.id, quantity: 2, expirationDate: late, operationId: id());
    final retry = id();
    for (var i = 0; i < 2; i++) {
      await inventory.add(productId: product.id, quantity: 1, expirationDate: soon, operationId: retry);
    }
    var stock = await inventory.getInventoryForProduct(product.id);
    expect(stock.map((e) => (e.quantity, e.expirationDate, e.storageLocationId)),
        [(1, soon, place.id), (2, late, place.id)]);

    final scanned = await ScanService().lookup(barcode);
    expect(scanned.product!.id, product.id);
    expect(scanned.product!.stock, 3);
    expect(scanned.product!.defaultStorageLocationId, place.id);

    final take = id();
    for (var i = 0; i < 2; i++) {
      await inventory.consume(productId: product.id, quantity: 2, operationId: take);
    }
    stock = await inventory.getInventoryForProduct(product.id);
    expect(stock.map((e) => (e.quantity, e.expirationDate)), [(1, late)]);

    expect((await ProductService().getProducts()).firstWhere((p) => p.id == product.id).stock, 1);
    expect((await DashboardService().loadMetrics()).inventoryUnits, greaterThanOrEqualTo(1));

    // Soll- und Idealbestand wirken sofort auf die Einkaufsliste.
    Future<int?> needed() async =>
        (await ShoppingService().getItems()).where((i) => i.productId == product.id).firstOrNull?.quantity;
    Future<void> edit({int minimum = 0, int? ideal}) => ProductService().updateProduct(product.id,
        name: 'Hafermilch', manufacturer: 'Hof', category: '', barcode: barcode, unit: 'Stück',
        defaultStorageLocationId: null, minimumStock: minimum, idealStock: ideal); //
    expect(await needed(), isNull);
    await edit(minimum: 2, ideal: 5);
    final changed = (await ProductService().getProducts()).firstWhere((p) => p.id == product.id);
    expect((changed.name, changed.manufacturer, changed.category, changed.minimumStock, changed.idealStock),
        ('Hafermilch', 'Hof', null, 2, 5));
    expect(changed.defaultStorageLocationId, isNull);
    expect(await needed(), 4);
    expect((await ShoppingService().getItems()).firstWhere((i) => i.productId == product.id).manufacturer, 'Hof');
    expect((await inventory.getInventoryForProduct(product.id)).single.manufacturer, 'Hof');
    await edit();
    expect(await needed(), isNull);
    expect(await ProductService().recipePrompt(), contains('Hafermilch'));
    // Der Barcode ist erfunden. Ohne Internet meldet der Server 502.
    try {
      expect(await ProductService().publicData(product.id), isNull);
    } on FoodStockApiException catch (e) {
      expect(e.statusCode, 502);
    }

    await expectLater(
      ProductService().createProduct(barcode: barcode, name: 'Doppelt'),
      throwsA(isA<FoodStockApiException>().having((e) => e.statusCode, 'Status', 409)),
    );
    await locations.remove(place.id);
    expect((await locations.getLocations()).map((l) => l.id), isNot(contains(place.id)));
  }, skip: url == null ? 'FOODSTOCK_TEST_URL nicht gesetzt' : false);
}
