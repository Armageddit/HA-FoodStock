@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/core/app_language.dart';
import 'package:foodstockmobile/models/inventory_entry.dart';
import 'package:foodstockmobile/models/maintenance_task.dart';
import 'package:foodstockmobile/models/pending_booking.dart';
import 'package:foodstockmobile/models/product.dart';
import 'package:foodstockmobile/services/api_config.dart';
import 'package:foodstockmobile/services/auth_service.dart';
import 'package:foodstockmobile/services/connection_check.dart';
import 'package:foodstockmobile/services/dashboard_service.dart';
import 'package:foodstockmobile/services/foodstock_api_client.dart';
import 'package:foodstockmobile/services/inventory_service.dart';
import 'package:foodstockmobile/services/maintenance_service.dart';
import 'package:foodstockmobile/services/new_product_images.dart';
import 'package:foodstockmobile/services/offline_cache.dart';
import 'package:foodstockmobile/services/outbox.dart';
import 'package:foodstockmobile/services/product_images.dart';
import 'package:foodstockmobile/services/product_merge.dart';
import 'package:foodstockmobile/services/product_service.dart';
import 'package:foodstockmobile/services/scan_service.dart';
import 'package:foodstockmobile/services/server_version.dart';
import 'package:foodstockmobile/services/shopping_service.dart';
import 'package:foodstockmobile/services/storage_location_service.dart';
import 'package:foodstockmobile/services/transaction_service.dart';
import 'package:foodstockmobile/services/user_service.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// Läuft gegen ein echtes, lokal gestartetes Backend mit leerer Testdatenbank:
/// FOODSTOCK_TEST_URL, FOODSTOCK_TEST_USER und FOODSTOCK_TEST_PASSWORD setzen.
/// Schreibt Testdaten und lehnt deshalb alles außer localhost ab.
void main() {
  final url = Platform.environment['FOODSTOCK_TEST_URL'];
  final skip = url == null ? 'FOODSTOCK_TEST_URL nicht gesetzt' : false;
  final user = Platform.environment['FOODSTOCK_TEST_USER'], password = Platform.environment['FOODSTOCK_TEST_PASSWORD'];
  final id = const Uuid().v4;

  setUp(() async {
    if (url == null) return;
    expect(Uri.parse(url).host, anyOf('127.0.0.1', 'localhost'));
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    FoodStockApiClient().clearAccessToken();
    await ApiConfig.setBaseUrl(url);
  });

  Matcher failsWith(int status, String message) => throwsA(isA<FoodStockApiException>()
      .having((e) => e.statusCode, 'Status', status)
      .having((e) => e.message, 'Meldung', contains(message)));

  test('alle Aufrufe der App passen zum echten Backend', () async {
    final api = FoodStockApiClient();
    expect((await checkConnection(url!)).ok, isTrue);

    final login = await api.login(user!, password!);
    api.setAccessToken((login as Map)['access_token'] as String);
    expect((await checkConnection(url)).message, contains('gültig'));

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
  }, skip: skip);

  test('Packungswahl und Bilder ab 1.0.4, davor ein Hinweis', () async {
    final products = ProductService(), inventory = InventoryService();
    await AuthService().login(user!, password!);
    final barcode = (DateTime.now().millisecondsSinceEpoch + 2).toString().substring(0, 13);
    final product = await products.createProduct(barcode: barcode, name: 'Käse $barcode');
    final soon = DateTime(2031, 5, 1), late = DateTime(2031, 8, 1);
    for (final date in [soon, late]) {
      await inventory.add(productId: product.id, quantity: 3, expirationDate: date, operationId: id());
    }
    Future<List<(DateTime?, int)>> packages() async =>
        [for (final e in await inventory.getInventoryForProduct(product.id)) (e.expirationDate, e.quantity)];
    final chosen = (await inventory.getInventoryForProduct(product.id)).last;
    PendingBooking take({int quantity = 1, int? package}) => PendingBooking(
        server: ApiConfig.baseUrl, createdAt: DateTime.now(), takeId: id(), productId: product.id, barcode: barcode, //
        name: 'Käse', quantity: quantity, inventoryId: package ?? chosen.id);
    final photo = img.encodeJpg(img.Image(width: 60, height: 40));
    final other = img.encodeJpg(img.Image(width: 50, height: 50));

    await ServerVersion.refresh();
    if (!ServerVersion.isRecent) {
      final tooOld = failsWith(409, 'braucht der Server FoodStock 1.0.4 oder neuer.');
      await expectLater(Outbox().book(take()), tooOld);
      expect(await packages(), [(soon, 3), (late, 3)], reason: 'keine andere Packung stattdessen');
      await expectLater(products.uploadImage(product.id, photo), tooOld);
      await expectLater(products.fetchImage(product.id), tooOld);
      await expectLater(products.removeImage(product.id), tooOld);
      expect((await products.getProduct(product.id)).imageVersion, isNull);
      await expectLater(ProductImages.load(url!, product.id, 'a'), throwsA(isA<FoodStockApiException>()));
      return;
    }

    // Genau die gewählte Packung, bei Ablehnung gar keine.
    final booking = take(quantity: 2);
    expect(await Outbox().book(booking), BookingResult.sent);
    expect(await packages(), [(soon, 3), (late, 1)]);
    await inventory.consume(
        productId: product.id, quantity: 2, operationId: booking.takeId!, inventoryId: chosen.id); // already_applied
    await expectLater(Outbox().book(take(quantity: 2)), failsWith(409, 'In dieser Packung ist nicht genug'));
    await expectLater(Outbox().book(take(package: 999999)), failsWith(404, 'gehört nicht zu diesem Produkt'));
    expect(await packages(), [(soon, 3), (late, 1)]);
    expect(await Outbox().book(take()), BookingResult.sent);
    await expectLater(Outbox().book(take()), failsWith(409, 'nicht mehr im Bestand'));
    expect(await packages(), [(soon, 3)]);

    // Bild hochladen, laden, erneut prüfen, ersetzen, löschen.
    final folder = Directory.systemTemp.createTempSync('foodstock-test');
    addTearDown(() => folder.deleteSync(recursive: true));
    ProductImages.root = folder;
    final first = await products.uploadImage(product.id, photo);
    expect((await ScanService().lookup(barcode)).product!.imageVersion, first.imageVersion);
    expect((await OfflineCache.readImageVersions())[product.id], isNull);
    await products.getAllProducts();
    expect((await OfflineCache.readImageVersions())[product.id], first.imageVersion);
    expect((await ProductImages.load(url!, product.id, first.imageVersion!)).$1, photo);
    final (same, etag) = await FoodStockApiClient().getFile('/products/${product.id}/image');
    expect(same, photo);
    expect((await FoodStockApiClient().getFile('/products/${product.id}/image', etag: etag)).$1, isNull, reason: '304');
    await Future<void>.delayed(const Duration(milliseconds: 1100)); // SQLite zählt nur ganze Sekunden.
    final second = await products.uploadImage(product.id, other);
    expect(second.imageVersion, isNot(first.imageVersion));
    expect((await ProductImages.load(url, product.id, second.imageVersion!)).$1, other);
    // Der Barcode ist erfunden. Ohne Internet meldet der Server 502.
    await expectLater(products.fetchImage(product.id),
        throwsA(isA<FoodStockApiException>().having((e) => e.statusCode, 'Status', anyOf(404, 502))));
    expect((await products.getProduct(product.id)).imageVersion, second.imageVersion, reason: 'bleibt dabei erhalten');
    expect((await products.removeImage(product.id)).imageVersion, isNull);
    await expectLater(ProductImages.load(url, product.id, 'weg'), throwsA(isA<FoodStockApiException>()));
  }, skip: skip);

  test('ab 1.0.4 nennt eine Korrektur nach unten die Packungen', () async {
    final products = ProductService(), inventory = InventoryService();
    await AuthService().login(user!, password!);
    await ServerVersion.refresh();
    if (!ServerVersion.isRecent) return;
    final barcode = (DateTime.now().millisecondsSinceEpoch + 3).toString().substring(0, 13);
    final product = await products.createProduct(barcode: barcode, name: 'Quark $barcode');
    for (final month in [5, 8]) {
      await inventory.add(productId: product.id, quantity: 3, expirationDate: DateTime(2031, month), operationId: id());
    }
    final [soon, late] = await inventory.getInventoryForProduct(product.id);
    Future<int> correct(int delta, List<(InventoryEntry, int)> packages) =>
        products.correctStock(product.id, delta: delta, reason: 'Nachgezählt', operationId: id(), packages: packages);
    Future<List<int>> quantities() async =>
        [for (final e in await inventory.getInventoryForProduct(product.id)) e.quantity];

    await expectLater(correct(-2, []), failsWith(422, 'welche Packungen'));
    await expectLater(correct(-2, [(late, 1)]), failsWith(422, 'es müssen 2 Stück sein'));
    await expectLater(correct(-4, [(late, 4)]), failsWith(409, 'nicht genug'));
    await expectLater(correct(0, []), failsWith(422, 'darf nicht 0 sein'));
    expect(await quantities(), [3, 3], reason: 'bei Ablehnung wird nichts gebucht');
    expect((await products.getProduct(product.id)).surplus, 0);
    expect(await correct(-2, [(soon, 1), (late, 1)]), 4);
    expect(await quantities(), [2, 2]);
    expect(await correct(-4, [(soon, 2), (late, 2)]), 0);
    expect(await quantities(), isEmpty);
    final dates = {
      for (final t in await TransactionService().getTransactions())
        if (t.productId == product.id && t.quantityDelta < 0) t.expirationDate,
    };
    expect(dates, {DateTime(2031, 5), DateTime(2031, 8)}, reason: 'der Verlauf nennt das MHD');
  }, skip: skip);

  test('ein Minus im Bestand gehört zum Eingelagerten oder nicht', () async {
    final products = ProductService(), inventory = InventoryService();
    await AuthService().login(user!, password!);
    final api = jsonEncode(await FoodStockApiClient().getJson('/openapi.json'));
    if (!api.contains('settle_missing')) return markTestSkipped('Das Backend kennt settle_missing noch nicht.');
    for (final (i, (missing, settle, left, stock)) in [
      (2, true, [4], 4), (8, true, <int>[], -2), (2, false, [6], 6), (8, false, [6], 6), (0, true, [6], 6), //
    ].indexed) {
      final barcode = (DateTime.now().millisecondsSinceEpoch + 10 + i).toString().substring(0, 13);
      final product = await products.createProduct(barcode: barcode, name: 'Joghurt $barcode');
      if (missing > 0) await inventory.consume(productId: product.id, quantity: missing, operationId: id());
      expect((await ScanService().lookup(barcode)).product!.stock, -missing);
      final booking = PendingBooking(
          server: ApiConfig.baseUrl, createdAt: DateTime.now(), addId: id(), productId: product.id, barcode: barcode, //
          name: 'Joghurt', quantity: 6, alreadyTaken: settle ? min(missing, 6) : 0);
      expect(await Outbox().book(booking), BookingResult.sent);
      expect([for (final e in await inventory.getInventoryForProduct(product.id)) e.quantity], left);
      expect((await products.getProduct(product.id)).stock, stock);
      expect(booking.applyTo(-missing), stock, reason: 'die Vorschau rechnet genauso');
    }
  }, skip: skip);

  test('ab 1.0.5 lässt sich eine Auslagerung zurücknehmen', () async {
    final products = ProductService(), inventory = InventoryService(), history = TransactionService();
    await AuthService().login(user!, password!);
    final barcode = (DateTime.now().millisecondsSinceEpoch + 2).toString().substring(0, 13);
    final product = await products.createProduct(barcode: barcode, name: 'Zurück $barcode');
    for (final day in [1, 2]) {
      await inventory.add(
          productId: product.id, quantity: 2, expirationDate: DateTime(2031, 5, day), operationId: id());
    }
    Future<List<(DateTime?, int)>> packages() async =>
        [for (final e in await inventory.getInventoryForProduct(product.id)) (e.expirationDate, e.quantity)];
    final before = await packages();
    final added = (await inventory.getInventoryForProduct(product.id)).map((e) => e.added?.difference(DateTime.now()).inMinutes);
    expect(await inventory.consume(productId: product.id, quantity: 3, operationId: id()), 1);

    final taken = (await history.getTransactions()).where((t) => t.productId == product.id && t.event == 'consumed');
    expect(taken, hasLength(2));
    expect(taken.first.sameBooking(taken.last), isTrue);
    if (taken.first.undone == null) return; // Ein älterer Server kennt das nicht, dann fehlt der Knopf.
    expect(added, [0, 0], reason: 'Zeitpunkt des Einlagerns in Ortszeit');
    for (var i = 0; i < 2; i++) {
      expect(await history.undo(taken.first), 4);
    }
    expect(await packages(), before);
    expect((await history.getTransactions()).where((t) => t.productId == product.id).map((t) => t.undone),
        [null, null, true, true, null, null]);
  }, skip: skip);

  test('ab 1.0.5 merkt sich ein Produkt die Stück pro Packung', () async {
    final products = ProductService();
    await AuthService().login(user!, password!);
    final barcode = (DateTime.now().millisecondsSinceEpoch + 3).toString().substring(0, 13);
    final product = await products.createProduct(barcode: barcode, name: 'Eier $barcode', packageSize: 10);
    if (product.packageSize == null) return; // Ein älterer Server überliest die Angabe, dann fehlt das Feld.
    expect(product.packageSize, 10);
    expect((await ScanService().lookup(barcode)).product?.packageSize, 10);
    Future<Product> save(int? size) => products.updateProduct(product.id,
        name: product.name, manufacturer: '', category: '', barcode: barcode, unit: product.unit,
        defaultStorageLocationId: null, minimumStock: 0, idealStock: null, packageSize: size);
    expect((await save(6)).packageSize, 6);
    expect((await save(null)).packageSize, 6);
    await expectLater(save(0), failsWith(422, 'Stück pro Packung muss mindestens 1 sein'));
  }, skip: skip);

  test('ab 1.0.4 bekommt ein neues Produkt beim Einlagern gleich sein Foto', () async {
    await AuthService().login(user!, password!);
    await ServerVersion.refresh();
    if (!ServerVersion.isRecent) return markTestSkipped('braucht FoodStock 1.0.4');
    final folder = ImageQueue.folder = Directory.systemTemp.createTempSync('foodstock-fotos');
    addTearDown(() {
      ImageQueue.folder = null;
      folder.deleteSync(recursive: true);
    });
    final barcode = (DateTime.now().millisecondsSinceEpoch + 7).toString().substring(0, 13);
    PendingBooking add(int color) => PendingBooking(
        server: url!, createdAt: DateTime.now(), addId: id(), barcode: barcode, name: 'Foto $barcode', quantity: 1, //
        photoBytes: img.encodeJpg(img.fill(img.Image(width: 60, height: 40), color: img.ColorRgb8(color, 0, 0))));
    final products = ProductService();

    Future<String?> imageAfter(PendingBooking b) async {
      expect(await Outbox().book(b), BookingResult.sent);
      await ImageQueue().flush();
      expect([...ImageQueue().waiting, ...ImageQueue().failed], isEmpty);
      expect(folder.listSync(), isEmpty);
      return (await products.getProduct(b.productId!)).imageVersion;
    }

    final first = add(200), version = await imageAfter(first);
    expect(version, isNotNull);
    // Ein zweites Handy hielt das Produkt noch für neu: Das Bild bleibt, eingelagert wird trotzdem.
    final second = add(20);
    expect(await imageAfter(second), version);
    expect(second.productId, first.productId);
    expect((await products.getProduct(first.productId!)).stock, 2);
  }, skip: skip);

  test('ab 1.0.6 kommt die Packungsgröße mit dem Einlagern zum Produkt', () async {
    await AuthService().login(user!, password!);
    await ServerVersion.refresh();
    if (!ServerVersion.canChangePackageSize) return markTestSkipped('braucht FoodStock 1.0.6');
    final products = ProductService(), barcode = (DateTime.now().millisecondsSinceEpoch + 6).toString().substring(0, 13);
    final product = await products.createProduct(barcode: barcode, name: 'Eier 10 Stück');
    expect((await ScanService().lookup(barcode)).packageSizeHint, 10, reason: 'steht im Namen');
    await products.getProducts(); // merkt sich die App
    PendingBooking add(String addId, int quantity, int? size) => PendingBooking(
        server: url!, createdAt: DateTime.now(), addId: addId, productId: product.id, barcode: barcode, //
        name: product.name, quantity: quantity, packageSize: size);

    final first = id();
    expect(await Outbox().book(add(first, 20, 10)), BookingResult.sent);
    expect((await OfflineCache.find(barcode))!.$1.packageSize, 10);
    final known = await ScanService().lookup(barcode);
    expect((known.product!.stock, known.product!.packageSize, known.packageSizeHint), (20, 10, null));
    expect([for (final e in await InventoryService().getInventoryForProduct(product.id)) e.quantity], [20]);

    // Ohne Angabe bleibt sie, und eine wiederholte Buchung ändert nichts.
    expect(await Outbox().book(add(id(), 3, null)), BookingResult.sent);
    expect(await Outbox().book(add(first, 20, 12)), BookingResult.sent);
    final after = await products.getProduct(product.id);
    expect((after.stock, after.packageSize), (23, 10));
    for (final (wrong, message) in [(0, 'muss mindestens 1 sein'), (1001, 'darf höchstens 1000 sein')]) {
      await expectLater(Outbox().book(add(id(), 1, wrong)), failsWith(422, 'Stück pro Packung $message'));
    }
  }, skip: skip);

  test('ab 1.0.7 hat ein Produkt mehrere Barcodes, jeder mit eigener Packungsgröße', () async {
    final auth = AuthService(), products = ProductService(), scan = ScanService();
    await auth.login(user!, password!);
    await ServerVersion.refresh();
    final run = '97${DateTime.now().millisecondsSinceEpoch}', bottle = '${run}1', six = '${run}2', crate = '${run}3';
    final product = await products.createProduct(barcode: bottle, name: 'Cola $run 4 Stück');
    if (!ServerVersion.hasSeveralBarcodes) {
      expect(product.extraBarcodes, isNull);
      await expectLater(products.addBarcode(product.id, six, 6), failsWith(409, 'FoodStock 1.0.7 oder neuer'));
      return markTestSkipped('braucht FoodStock 1.0.7');
    }
    final other = await products.createProduct(barcode: '${run}4', name: 'Reis $run');
    List<(String, int)> extra(Product p) => [for (final e in p.extraBarcodes!) (e.barcode, e.packageSize)];
    expect(extra(product), isEmpty);

    // Zweimal dasselbe trägt ihn einmal ein und lässt die Größe stehen.
    expect(extra(await products.addBarcode(product.id, six, 6)), [(six, 6)]);
    expect(extra(await products.addBarcode(product.id, six, 9)), [(six, 6)]);
    expect(extra(await products.addBarcode(product.id, crate, 24)), [(six, 6), (crate, 24)]);
    expect(extra(await products.addBarcode(product.id, bottle, 9)), hasLength(2), reason: 'der Hauptbarcode');
    await expectLater(products.addBarcode(other.id, six, 6),
        failsWith(409, 'Der Barcode gehört schon zu „Cola $run 4 Stück“'));
    await expectLater(products.createProduct(barcode: six, name: 'Doppelt'), failsWith(409, ''));

    // Jeder findet das Produkt und nennt seine eigene Größe, auch ohne Verbindung.
    await products.getProducts();
    for (final (code, size, hint) in [(bottle, 1, 4), (six, 6, null), (crate, 24, null)]) {
      final found = await scan.lookup(code), known = (await OfflineCache.find(code))!.$1;
      expect((found.product!.id, found.packageSize, found.packageSizeHint), (product.id, size, hint));
      expect((found.product!.sizeOf(code), found.product!.packageSize), (size, 1));
      expect((known.id, known.sizeOf(code)), (product.id, size));
    }

    // Die Größe aus der Buchung landet beim gescannten Barcode, sonst nirgends.
    PendingBooking add(String code, int size) => PendingBooking(
        server: url!, createdAt: DateTime.now(), addId: id(), productId: product.id, barcode: code, //
        name: product.name, quantity: size, packageSize: size);
    Future<List<int?>> sizes() async {
      final now = await products.getProduct(product.id);
      return [for (final code in [bottle, six, crate]) now.sizeOf(code)];
    }

    expect(await Outbox().book(add(six, 8)), BookingResult.sent);
    expect(await sizes(), [1, 8, 24]);
    expect(await Outbox().book(add(bottle, 2)), BookingResult.sent);
    expect(await sizes(), [2, 8, 24]);
    expect(await Outbox().book(add('${run}4', 5)), BookingResult.sent, reason: 'gehört einem anderen Produkt');
    expect(await sizes(), [2, 8, 24]);
    expect((await products.getProduct(other.id)).packageSize, 1);
    expect((await products.getProduct(product.id)).stock, 15);

    // Auf einem zweiten Handy war der Sechserpack noch unbekannt.
    final unknown = PendingBooking(
        server: url!, createdAt: DateTime.now(), addId: id(), barcode: six, name: 'Neu', quantity: 3, packageSize: 3);
    expect(await Outbox().book(unknown), BookingResult.sent);
    expect(unknown.productId, product.id);
    expect(await sizes(), [2, 8, 24]);

    expect(extra(await products.setBarcodeSize(product.id, crate, 20)), [(six, 8), (crate, 20)]);
    await expectLater(products.setBarcodeSize(product.id, crate, 0), failsWith(422, ''));
    await expectLater(products.setBarcodeSize(product.id, bottle, 3), failsWith(404, ''));
    expect(extra(await products.removeBarcode(product.id, crate)), [(six, 8)]);
    await expectLater(products.removeBarcode(product.id, crate), failsWith(404, ''));

    // Hinzufügen dürfen alle, ändern, entfernen und zusammenführen nur Administratoren.
    final name = 'barcode-$run', secret = id();
    await UserService().create(username: name, password: secret, admin: false);
    await auth.login(name, secret);
    expect(extra(await products.addBarcode(product.id, crate, 24)), [(six, 8), (crate, 24)]);
    for (final attempt in <Future<void> Function()>[
      () => products.setBarcodeSize(product.id, crate, 12),
      () => products.removeBarcode(product.id, crate),
      () => mergeProducts(product, other),
    ]) {
      await expectLater(attempt(), failsWith(403, 'Das dürfen nur Administratoren.'));
    }
  }, skip: skip);

  test('ab 1.0.7 lassen sich zwei Produkte zusammenführen', () async {
    final products = ProductService(), inventory = InventoryService();
    await AuthService().login(user!, password!);
    await ServerVersion.refresh();
    if (!ServerVersion.hasSeveralBarcodes) return markTestSkipped('braucht FoodStock 1.0.7');
    final run = '98${DateTime.now().millisecondsSinceEpoch}', bottle = '${run}1', six = '${run}2', crate = '${run}3';
    final target = await products.createProduct(barcode: bottle, name: 'Cola $run', manufacturer: 'Hof');
    final source = await products.createProduct(barcode: six, name: 'Sechserpack $run', packageSize: 6);
    await products.addBarcode(source.id, crate, 24);
    final soon = DateTime(2031, 5, 1), late = DateTime(2031, 8, 1);
    await inventory.add(productId: target.id, quantity: 3, expirationDate: late, operationId: id());
    await inventory.add(productId: source.id, quantity: 6, expirationDate: soon, operationId: id());
    await products.uploadImage(source.id, img.encodeJpg(img.Image(width: 60, height: 40)));
    await products.getProducts(); // merkt sich die App
    final folder = Directory.systemTemp.createTempSync('foodstock-test');
    addTearDown(() => folder.deleteSync(recursive: true));
    ProductImages.root = folder;

    // Auf einem anderen Handy warten noch Buchungen für das Produkt, das gleich verschwindet.
    final [package] = await inventory.getInventoryForProduct(source.id);
    PendingBooking booking({String? addId, String? takeId, int quantity = 1}) => PendingBooking(
        server: url!, createdAt: DateTime.now(), addId: addId, takeId: takeId, productId: source.id, barcode: six, //
        name: source.name, quantity: quantity, expirationDate: addId == null ? null : soon,
        inventoryId: takeId == null ? null : package.id);
    final sentBefore = booking(addId: id(), quantity: 6);
    expect(await Outbox().book(sentBefore), BookingResult.sent);

    await expectLater(mergeProducts(target, target), failsWith(422, ''));
    final removed = await products.createProduct(barcode: '${run}4', name: 'Entfernt $run');
    await products.remove(removed.id);
    await expectLater(mergeProducts(removed, source), failsWith(409, 'wurde entfernt'));
    final merged = await mergeProducts(target, await products.getProduct(source.id));
    expect((merged.id, merged.name, merged.manufacturer, merged.packageSize, merged.stock),
        (target.id, 'Cola $run', 'Hof', 1, 15));
    expect({for (final code in merged.barcodes) code: merged.sizeOf(code)}, {bottle: 1, six: 6, crate: 24});
    expect(merged.imageVersion, isNotNull, reason: 'das Bild geht mit');
    expect((await ProductImages.load(url!, merged.id, merged.imageVersion!)).$1, isNotEmpty);
    expect((await OfflineCache.find(six))!.$1.id, target.id);
    await expectLater(products.getProduct(source.id), failsWith(404, ''));
    expect((await products.setBarcodeSize(target.id, six, 8)).sizeOf(six), 8, reason: 'in der Rückfrage genannt');
    expect([for (final e in await inventory.getInventoryForProduct(target.id)) (e.quantity, e.expirationDate)],
        [(6, soon), (6, soon), (3, late)]);

    // Ein zweiter Versuch, etwa nach einer verlorenen Antwort, gilt als erledigt.
    expect((await mergeProducts(target, source)).stock, 15);

    // Die wartenden Buchungen finden über den Barcode hin, doppelt zählt nichts.
    expect(await Outbox().book(booking(addId: sentBefore.addId, quantity: 6)), BookingResult.sent);
    expect((await products.getProduct(target.id)).stock, 15);
    final take = booking(takeId: id(), quantity: 2), add = booking(addId: id(), quantity: 6);
    expect(await Outbox().book(take), BookingResult.sent);
    expect(await Outbox().book(add), BookingResult.sent);
    expect((take.productId, add.productId), (target.id, target.id));
    expect((await products.getProduct(target.id)).stock, 19);

    final history = (await TransactionService().getTransactions()).where((t) => t.productId == target.id).toList();
    final line = history.singleWhere((t) => t.event == 'merged');
    expect((line.quantityDelta, line.reason, line.undone), (0, 'Zusammengeführt mit „Sechserpack $run“', null));
    expect(history.map((t) => t.productName).toSet(), {'Cola $run'});
    expect(history.where((t) => t.event == 'added').map((t) => t.quantityDelta).toList()..sort(), [3, 6, 6, 6]);

    // Ohne Barcode gibt es später keinen Beleg mehr, dass es wirklich hier angekommen ist.
    final plain = await products.createProduct(barcode: '', name: 'Ohne Barcode $run');
    expect((await mergeProducts(target, plain)).stock, 19);
    await expectLater(mergeProducts(target, plain), failsWith(404, 'lässt sich nicht feststellen'));
  }, skip: skip);

  // Läuft auch gegen FoodStock 1.0.2: --plain-name Verwaltung
  test('Verwaltung passt zum echten Backend', () async {
    final auth = AuthService(), products = ProductService(), inventory = InventoryService(), users = UserService();
    await auth.login(user!, password!);
    expect(AuthService.isAdmin, isTrue);
    final me = AuthService.user.value!;
    final barcode = (DateTime.now().millisecondsSinceEpoch + 1).toString().substring(0, 13);

    // Korrigieren: jede Kennung wirkt einmal. Verringern geht erst ab 1.0.4, dann werden auch die Packungen weniger.
    final product = await products.createProduct(barcode: barcode, name: 'Butter $barcode', manufacturer: 'Hof');
    await inventory.add(productId: product.id, quantity: 5, expirationDate: DateTime(2031, 5, 1), operationId: id());
    final operation = id();
    await ServerVersion.refresh();
    if (!ServerVersion.isRecent) {
      await expectLater(products.correctStock(product.id, delta: -2, reason: 'Schimmel', operationId: operation),
          failsWith(409, 'Zum Verringern braucht der Server FoodStock 1.0.4 oder neuer.'));
      await FoodStockApiClient().postJson('/products/${product.id}/correct',
          {'quantity_delta': -2, 'reason': 'Schimmel', 'client_operation_id': operation});
    }
    for (var i = 0; ServerVersion.isRecent && i < 2; i++) {
      expect(await products.correctStock(product.id, delta: -2, reason: 'Schimmel', operationId: operation), 3);
    }
    expect((await products.getProduct(product.id)).stock, 3);
    expect((await inventory.getInventoryForProduct(product.id)).single.quantity, ServerVersion.isRecent ? 3 : 5);
    expect(await products.correctStock(product.id, delta: 1, reason: 'Nachgezählt', operationId: id()), 4);

    // Verlauf: verschachtelte Zeilen, neueste zuerst, Zeiten in Ortszeit.
    final history = (await TransactionService().getTransactions()).where((t) => t.productId == product.id).toList();
    expect(history.map((t) => (t.event, t.quantityDelta, t.reason)), [
      ('corrected', 1, 'Nachgezählt'), ('corrected', -2, 'Schimmel'), ('added', 5, 'eingelagert'), //
    ]);
    expect((history.first.username, history.first.productName), (user, 'Butter $barcode'));
    expect(history.first.createdAt.difference(DateTime.now()).inMinutes.abs(), lessThan(2));

    // Entfernen blendet nur aus, Zurückholen lässt alle Angaben unverändert.
    Future<(bool, bool)> listed() async => (
          (await products.getProducts()).any((p) => p.id == product.id),
          (await products.getAllProducts()).any((p) => p.id == product.id),
        );
    await products.remove(product.id);
    expect(await listed(), (false, true));
    expect((await products.getProduct(product.id)).active, isFalse);
    await products.restore(product.id, product.name);
    final restored = await products.getProduct(product.id);
    expect((restored.active, restored.manufacturer, restored.barcode, restored.stock), (true, 'Hof', barcode, 4));

    // Benutzer
    final name = 'kind-$barcode', first = id(), second = id();
    await users.create(username: name, password: first, admin: false);
    await expectLater(users.create(username: name, password: first, admin: false), failsWith(409, 'existiert bereits'));
    await expectLater(users.create(username: 'x$name', password: 'zu kurz', admin: false),
        failsWith(422, ServerVersion.isRecent ? 'Passwort' : 'password'));
    final child = (await users.getUsers()).firstWhere((u) => u.username == name);
    expect((child.role, child.active), ('user', true));
    await expectLater(users.setActive(me.id, false), failsWith(422, 'eigene Benutzer'));
    await users.setPassword(child.id, second);
    await users.setAdmin(child.id, true);
    expect((await users.getUsers()).firstWhere((u) => u.id == child.id).role, 'admin');
    await users.setAdmin(child.id, false);

    // Ohne Adminrechte lehnt der Server alles ab, auch wenn die App es versucht.
    await expectLater(auth.login(name, first), failsWith(401, 'ungültig'));
    await auth.login(name, second);
    expect(AuthService.isAdmin, isFalse);
    for (final attempt in <Future<void> Function()>[
      users.getUsers,
      TransactionService().getTransactions,
      () => products.remove(product.id),
      () => products.restore(product.id, product.name),
      () => products.correctStock(product.id, delta: 1, reason: 'Versuch', operationId: id()),
      () => users.setAdmin(child.id, true),
    ]) {
      await expectLater(attempt(), failsWith(403, 'Das dürfen nur Administratoren.'));
    }

    // Eine Sperre wirkt sofort, auch auf die laufende Anmeldung.
    final childToken = FoodStockApiClient().accessToken!;
    await auth.login(user, password);
    await users.setActive(child.id, false);
    FoodStockApiClient().setAccessToken(childToken);
    await expectLater(auth.loadUser(), failsWith(401, 'nicht aktiv'));
    await auth.login(user, password);
    await users.setActive(child.id, true);
    await users.setAdmin(child.id, true);
    await auth.login(name, second);
    expect(AuthService.user.value!.username, name);

    // Das eigene neue Passwort beendet ab 1.0.4 auch die laufende Anmeldung.
    final third = id();
    await users.setPassword(child.id, third);
    if (!ServerVersion.isRecent) return;
    await expectLater(auth.loadUser(), failsWith(401, 'Das Passwort wurde geändert'));
    await auth.login(name, third);
    for (var i = 0; i < 5; i++) {
      await expectLater(auth.login('niemand-$barcode', 'falsch'), failsWith(401, 'ungültig'));
    }
    await expectLater(auth.login('niemand-$barcode', 'falsch'), failsWith(429, 'Sekunden noch einmal versuchen'));
  }, skip: skip);

  test('Wartungsaufgaben passen zum echten Backend', () async {
    final auth = AuthService(), service = MaintenanceService(), users = UserService();
    await auth.login(user!, password!);
    await ServerVersion.refresh();
    final before = await DashboardService().loadMetrics();
    if (!ServerVersion.hasMaintenance) {
      expect(before.maintenance, isNull);
      return markTestSkipped('braucht Backend 1.0.6');
    }
    final now = DateTime.now(), run = '${now.millisecondsSinceEpoch}';
    DateTime day(int days) => DateTime(now.year, now.month, now.day + days);
    Future<MaintenanceTask?> find(int id) async => (await service.getTasks()).where((t) => t.id == id).firstOrNull;
    (MaintenanceInterval?, DateTime?, DateTime?, String?) facts(MaintenanceTask t) =>
        (t.interval, t.dueDate, t.lastDoneOn, t.lastDoneBy);

    const fourWeeks = MaintenanceInterval(4, IntervalUnit.week);
    final filter =
        await service.create(name: 'Filter $run', note: 'Keller', interval: fourWeeks, dueDate: day(-3));
    final once = await service.create(name: 'Löscher $run', dueDate: day(7));
    final melder = await service.create(name: 'Melder $run', interval: fourWeeks, dueDate: day(8));
    expect((filter.name, filter.note), ('Filter $run', 'Keller'));
    expect(facts(filter), (fourWeeks, day(-3), null, null));
    expect(facts(once), (null, day(7), null, null));
    final ids = [for (final t in await service.getTasks()) t.id];
    expect(ids.indexOf(filter.id) < ids.indexOf(once.id) && ids.indexOf(once.id) < ids.indexOf(melder.id), isTrue);
    final counted = (await DashboardService().loadMetrics()).maintenance!;
    expect((counted.due - before.maintenance!.due, counted.soon - before.maintenance!.soon), (1, 1));

    // Die App schlägt im Formular denselben Termin vor, den der Server ausrechnet.
    for (final (unit, count) in [(IntervalUnit.day, 30), (IntervalUnit.month, 1), (IntervalUnit.year, 1)]) {
      final interval = MaintenanceInterval(count, unit);
      for (final on in [DateTime(2024, 1, 31), DateTime(2024, 2, 29), DateTime(2026, 12, 31)]) {
        final task = await service.create(name: '${unit.name} $on $run', interval: interval, dueDate: day(0));
        expect((await service.complete(task, day: on)).task.dueDate, interval.after(on), reason: '$on, ${interval.text}');
        await service.remove(task.id);
      }
    }

    // Erledigen, auch für einen früheren Tag, und die Ablehnungen dazu.
    final early = await service.complete(filter, day: day(-2));
    expect(facts(early.task), (fourWeeks, day(26), day(-2), user));
    await expectLater(service.complete(early.task, day: day(-2)), failsWith(409, ''));
    await expectLater(service.complete(early.task, day: day(1)), failsWith(422, ''));
    final today = await service.complete(early.task);
    expect(facts(today.task), (fourWeeks, day(28), day(0), user));
    final finished = await service.complete(once);
    expect(facts(finished.task), (null, null, day(0), user));
    await expectLater(service.complete(finished.task), failsWith(409, ''));
    expect((await service.getTasks()).last.dueDate, isNull, reason: 'ohne Termin am Ende');

    // Zurück geht nur der letzte Eintrag, und der zweite Versuch ändert nichts.
    await expectLater(service.undo(filter.id, early.entryId), failsWith(409, ''));
    for (var i = 0; i < 2; i++) {
      expect(facts((await service.undo(filter.id, today.entryId)).task), facts(early.task));
    }
    final history = await service.getHistory(filter.id);
    expect([for (final e in history) (e.id, e.doneOn, e.username, e.undone, e.canUndo)], [
      (today.entryId, day(0), user, true, false),
      (early.entryId, day(-2), user, false, true),
    ]);
    expect(DateTime.now().difference(history.first.recordedAt).inMinutes.abs(), lessThan(5));

    // Dieselbe Vorgangsnummer zählt einmal. Die App schickt sie nach einer verlorenen Antwort wieder.
    final operation = id();
    final answers = [
      for (var i = 0; i < 2; i++)
        await FoodStockApiClient().postJson('/maintenance/${filter.id}/done', {'client_operation_id': operation}) as Map,
    ];
    expect([for (final a in answers) a['status']], ['done', 'already_applied']);
    expect(answers.last['completion_id'], answers.first['completion_id']);

    // Ändern, entfernen, zurückholen.
    final edited = await service.update((await find(filter.id))!, name: 'Filter neu $run', dueDate: day(40));
    expect((edited.name, edited.note), ('Filter neu $run', null));
    expect(facts(edited), (null, day(40), day(0), user));
    await service.remove(filter.id);
    expect(await find(filter.id), isNull);
    await expectLater(service.complete(edited), failsWith(404, ''));
    await service.restore(filter.id);
    expect(facts((await find(filter.id))!), facts(edited));

    // Ohne Adminrechte: erledigen und Eigenes zurücknehmen, sonst nichts.
    final name = 'wartung-$run', secret = id();
    await users.create(username: name, password: secret, admin: false);
    final others = await service.complete(melder, day: day(-1));
    await auth.login(name, secret);
    for (final attempt in <Future<void> Function()>[
      () => service.create(name: 'Versuch', dueDate: day(1)),
      () => service.update(edited, name: 'Versuch', dueDate: day(40)),
      () => service.remove(filter.id),
      () => service.restore(filter.id),
    ]) {
      await expectLater(attempt(), failsWith(403, 'Das dürfen nur Administratoren.'));
    }
    await expectLater(service.undo(melder.id, others.entryId), failsWith(403, ''));
    expect((await service.getHistory(melder.id)).single.canUndo, isFalse);
    final mine = await service.complete((await find(melder.id))!);
    expect(mine.task.lastDoneBy, name);
    expect((await service.getHistory(melder.id)).first.canUndo, isTrue);
    await service.undo(melder.id, mine.entryId);
    expect((await service.getHistory(melder.id)).map((e) => e.canUndo), [false, false], reason: 'der davor ist fremd');
  }, skip: skip);

  test('ab 1.0.8 antwortet der Server in der Sprache der App', () async {
    addTearDown(() => AppLanguage.save('de'));
    await AuthService().login(user!, password!);
    final answers = <String, (String, String?)>{};
    for (final language in AppLanguage.all) {
      await AppLanguage.save(language.languageCode);
      try {
        await FoodStockApiClient().getJson('/products/999999');
        fail('Das Produkt dürfte es nicht geben');
      } on FoodStockApiException catch (e) {
        expect(e.statusCode, 404);
        answers[language.languageCode] = (e.message, e.code);
      }
    }
    if (answers['de']!.$2 == null) {
      expect(answers.values.toSet(), {('Produkt nicht gefunden', null)});
      return markTestSkipped('braucht FoodStock 1.0.8');
    }
    expect(answers.values.map((a) => a.$2).toSet(), {'product_not_found'});
    expect(answers.values.map((a) => a.$1).toSet(), hasLength(AppLanguage.all.length));
    expect(answers['de']!.$1, 'Produkt nicht gefunden');
    expect(answers['en']!.$1, 'Product not found');
    expect(answers['fr']!.$1, 'Produit introuvable');
  }, skip: skip);
}
