import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/models/pending_booking.dart';
import 'package:foodstockmobile/models/product.dart';
import 'package:foodstockmobile/models/scan_result.dart';
import 'package:foodstockmobile/services/api_config.dart';
import 'package:foodstockmobile/services/foodstock_api_client.dart';
import 'package:foodstockmobile/services/new_product_images.dart';
import 'package:foodstockmobile/services/offline_cache.dart';
import 'package:foodstockmobile/services/outbox.dart';
import 'package:foodstockmobile/services/product_images.dart';
import 'package:foodstockmobile/services/product_merge.dart';
import 'package:foodstockmobile/services/product_service.dart';
import 'package:foodstockmobile/services/scan_service.dart';
import 'package:foodstockmobile/services/server_version.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'fake_backend.dart';

/// Mehrere Barcodes pro Produkt, ohne Oberfläche.
void main() {
  const bottle = '4006381333931', six = '4006381333948', crate = '4006381333955', rice = '96385074';
  const home = 'http://zuhause:8002';
  late FakeBackend backend;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    await ApiConfig.setBaseUrl(home);
    backend = FakeBackend()
      ..version = '1.0.7'
      ..addProduct(bottle, 'Cola')
      ..addProduct(rice, 'Reis')
      ..addBarcode(1, six, 6);
  });

  PendingBooking add(String barcode, {int? product, int quantity = 1, int? size}) => PendingBooking(
      server: ApiConfig.baseUrl, createdAt: DateTime.now(), addId: const Uuid().v4(), productId: product, //
      barcode: barcode, name: 'Cola', quantity: quantity, packageSize: size);
  PendingBooking take(String barcode, {int? product, int? package}) => PendingBooking(
      server: ApiConfig.baseUrl, createdAt: DateTime.now(), takeId: const Uuid().v4(), productId: product, //
      barcode: barcode, name: 'Cola', quantity: 1, inventoryId: package);

  Future<void> restart() async {
    SharedPreferences.resetStatic();
    Outbox.restart();
    ServerVersion.restart();
    await Outbox().load();
  }

  int size(String barcode) => [
        for (final p in backend.products)
          for (final e in [p, ...p['extra_barcodes'] as List]) if (e['barcode'] == barcode) e['package_size'] as int,
      ].single;
  Future<int?> known(String barcode) async => (await OfflineCache.find(barcode))?.$1.sizeOf(barcode);
  Map<String, dynamic> lastBody(String path) =>
      jsonDecode(backend.sent('POST', path).last.body) as Map<String, dynamic>;

  test('beim Kürzen bleibt kein halbes Emoji übrig, das lehnt der Server ab', () async {
    for (final (i, (name, sent)) in [('${'a' * 254}\u{1F36F}', 'a' * 254), ('${'a' * 253}\u{1F36F}b', '${'a' * 253}\u{1F36F}')].indexed) {
      await ProductService().createProduct(barcode: '1234567$i', name: name);
      expect(lastBody('/products')['name'], sent);
    }
  });

  test('die Modelle behalten alle Barcodes, ein älterer Server nennt keine', () async {
    final product = await ProductService().getProduct(1);
    for (final HasSizes p in [
      (product.barcodes, product.sizeOf),
      (Product.fromJson(product.toJson()).barcodes, product.sizeOf),
      (ProductSuggestion.fromJson(product.toJson()).barcodes, ProductSuggestion.fromJson(product.toJson()).sizeOf),
    ]) {
      expect(p.$1, [bottle, six]);
      expect([p.$2(bottle), p.$2(six)], [1, 6]);
    }
    final scanned = await ScanService().lookup(six);
    expect((scanned.product!.id, scanned.packageSize, scanned.product!.packageSize), (1, 6, 1));
    final old = Product.fromJson({...product.toJson()}..remove('extra_barcodes'));
    expect((old.extraBarcodes, old.barcodes.single, old.sizeOf(bottle)), (null, bottle, 1));
  });

  test('ohne Verbindung ist das Produkt über jeden seiner Barcodes bekannt', () async {
    await OfflineCache.refresh();
    backend.offline = true;
    expect((await OfflineCache.find(six))!.$1.id, 1);
    expect([await known(bottle), await known(six), await known(crate)], [1, 6, null]);
  });

  test('ein neuer Barcode und eine neue Größe sind danach auch ohne Verbindung bekannt', () async {
    await OfflineCache.refresh();
    final products = ProductService();
    await products.addBarcode(1, crate, 24);
    expect(await known(crate), 24);
    await products.setBarcodeSize(1, crate, 20);
    expect(await known(crate), 20);
    await products.removeBarcode(1, crate);
    expect(await known(crate), isNull);
    expect(await known(six), 6);
  });

  test('ein Server ohne mehrere Barcodes bekommt keine', () async {
    backend.version = '1.0.6';
    await expectLater(
        ProductService().addBarcode(1, crate, 24),
        throwsA(isA<FoodStockApiException>()
            .having((e) => e.message, 'Meldung', 'Dafür braucht der Server FoodStock 1.0.7 oder neuer.')));
    expect(backend.sent('POST', '/products/1/barcodes'), isEmpty);
  });

  group('die Packungsgröße gehört zum gescannten Barcode', () {
    for (final (code, other) in [(six, bottle), (bottle, six)]) {
      test('$code, sofort und nach einem Neustart', () async {
        await OfflineCache.refresh();
        final before = size(other);
        expect(await Outbox().book(add(code, product: 1, quantity: 8, size: 8)), BookingResult.sent);
        expect([size(code), await known(code)], [8, 8]);

        backend.offline = true;
        expect(await Outbox().book(add(code, product: 1, quantity: 9, size: 9)), BookingResult.queued);
        await Outbox().flush();
        await restart();
        backend.offline = false;
        await ServerVersion.refresh();
        await Outbox().flush();
        expect(Outbox().waiting, isEmpty);
        expect(lastBody('/inventory'), allOf(containsPair('barcode', code), containsPair('package_size', 9)));
        expect([size(code), await known(code)], [9, 9]);
        expect([size(other), await known(other)], [before, before]);
      });
    }

    test('Buchungen der Version 0.4.0 gehen an den Barcode, mit dem gebucht wurde', () async {
      SharedPreferences.setMockInitialValues({
        'flutter.outbox': jsonEncode([
          {
            'server': home, 'created_at': '2026-12-30T10:00:00.000', 'take_id': null, 'add_id': 'alt-1', //
            'product_id': 1, 'barcode': bottle, 'name': 'Cola', 'brand': null, 'category': null, 'quantity': 4,
            'package_size': 4, 'inventory_id': null, 'package_text': null, 'expiration_date': null,
            'already_taken': null, 'location_id': 1, 'location_name': 'Keller', 'public_image': false,
            'photo': null, 'user': 'test', 'taken': false, 'rejected': false, 'error': null,
          },
        ]),
      });
      await restart();
      await Outbox().flush();
      expect(Outbox().waiting, isEmpty);
      expect([size(bottle), size(six)], [4, 6]);
      expect(backend.inventory.single['quantity'], 4);
    });

    test('wurde es für neu gehalten, gilt die Größe, die der Server zu diesem Barcode hat', () async {
      backend.offline = true;
      await Outbox().book(add(six, quantity: 4, size: 4));
      await Outbox().flush();
      backend.offline = false;
      await Outbox().flush();
      expect(Outbox().waiting, isEmpty);
      expect(backend.products, hasLength(2), reason: 'nicht noch einmal angelegt');
      expect(backend.inventory.single, allOf(containsPair('product_id', 1), containsPair('quantity', 4)));
      expect([size(bottle), size(six)], [1, 6]);
    });
  });

  test('was über einen anderen Barcode gebucht ist, zählt zum Produkt', () async {
    backend.offline = true;
    await Outbox().book(add(six)); // noch ohne Produktnummer
    await Outbox().book(add(bottle, product: 1));
    await Outbox().book(add(rice, product: 2));
    await Outbox().flush();
    expect(Outbox().about(1, [bottle, six]), hasLength(2));
    expect(Outbox().about(2, [rice]), hasLength(1));
  });

  group('ein gemerktes Produkt mit einem Barcode, der jetzt zu einem anderen gehört', () {
    setUp(() async {
      backend
        ..addProduct(crate, 'Cola Kasten', packageSize: 24)
        ..stockUp(3, 24, '2031-08-01');
      await OfflineCache.refresh();
    });
    Future<void> scan(String code) async {
      await OfflineCache.remember((await ScanService().lookup(code)).product!);
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    test('ist auf einem anderen Handy aufgegangen: gescannt wird das gebliebene gemerkt, mit allen Packungen', () async {
      backend.merge(1, 3);
      await scan(crate);
      backend.offline = true;
      final (product, entries, _) = (await OfflineCache.find(crate))!;
      expect((product.id, product.sizeOf(crate), product.stock), (1, 24, 24));
      expect([for (final e in entries) (e.quantity, e.productName)], [(24, 'Cola')]);
    });

    test('reißt danach die Verbindung ab, findet der Barcode trotzdem schon das gebliebene', () async {
      backend
        ..merge(1, 3)
        ..answers['/products'] = (503, {'detail': 'gleich'});
      await scan(crate);
      expect((await OfflineCache.find(crate))!.$1.id, 1);
    });

    test('gibt es das andere noch, bleibt es mit seinen übrigen Barcodes bekannt', () async {
      backend
        ..addBarcode(3, '4006381333962', 12)
        ..products[2]['barcode'] = null
        ..addBarcode(1, crate, 24);
      await scan(crate);
      backend.offline = true;
      expect((await OfflineCache.find(crate))!.$1.id, 1);
      expect((await OfflineCache.find('4006381333962'))!.$1.id, 3);
    });

    test('sonst wird nichts nachgeladen', () async {
      final before = backend.sent('GET', '/products').length;
      await scan(crate);
      backend.products[2]['package_size'] = 12;
      await scan(crate);
      expect(backend.sent('GET', '/products'), hasLength(before));
      expect(await known(crate), 12);
    });
  });

  group('Zusammenführen', () {
    setUp(() async {
      backend
        ..addProduct(crate, 'Cola Kasten', packageSize: 24)
        ..stockUp(1, 2, '2031-05-01')
        ..stockUp(3, 24, '2031-08-01');
      await OfflineCache.refresh();
    });
    Future<Product> merge() async {
      final products = ProductService();
      return mergeProducts(await products.getProduct(1), await products.getProduct(3));
    }

    Future<void> expectMerged() async {
      expect(backend.products.map((p) => p['id']), [1, 2]);
      backend.offline = true;
      final (product, entries, _) = (await OfflineCache.find(crate))!;
      expect((product.id, product.stock, product.sizeOf(crate)), (1, 26, 24));
      expect([for (final e in entries) (e.quantity, e.productName)], [(2, 'Cola'), (24, 'Cola')]);
      expect((await OfflineCache.readInventory())!.$1.where((e) => e.productId == 3), isEmpty);
    }

    test('danach kennt das Handy auch ohne Verbindung nur noch das gebliebene', () async {
      final merged = await merge();
      expect((merged.id, merged.stock), (1, 26));
      expect(merged.barcodes, [bottle, six, crate]);
      await expectMerged();
    });

    test('geht die Antwort verloren, ist es trotzdem erledigt', () async {
      backend.loseAnswerFor = '/products/1/merge';
      expect((await merge()).stock, 26);
      await expectMerged();
    });

    test('kam der Auftrag nicht an, ist nichts erledigt, und der zweite Versuch gelingt', () async {
      backend.failFor = '/products/1/merge';
      await expectLater(merge(), throwsA(isA<FoodStockApiException>().having((e) => e.isOffline, 'offline', isTrue)));
      expect(backend.products, hasLength(3));
      await merge();
      await expectMerged();
    });

    /// Zwischen Nachsehen und Bestätigen führt es jemand anders mit [into] zusammen.
    Future<void> expectUnproven(int into, String message) async {
      final products = ProductService();
      final target = await products.getProduct(1), source = await products.getProduct(3);
      backend.merge(into, 3);
      await expectLater(mergeProducts(target, source),
          throwsA(isA<FoodStockApiException>().having((e) => e.message, 'message', message)));
    }

    test('ist es woanders aufgegangen, gilt das nicht als erledigt', () async {
      await expectUnproven(2, '„Cola Kasten“ gibt es nicht mehr. In „Cola“ ist es nicht aufgegangen.');
      expect((await OfflineCache.readInventory())!.$1.where((e) => e.productId == 1).single.quantity, 2);
    });

    for (final into in [1, 2]) {
      test('ohne Barcode lässt sich nicht feststellen, wo es aufgegangen ist: in $into', () async {
        backend.products[2]['barcode'] = null;
        await expectUnproven(
            into,
            '„Cola Kasten“ gibt es nicht mehr. Ob es in „Cola“ aufgegangen ist, lässt sich nicht feststellen. '
            'Dort sind jetzt ${into == 1 ? 26 : 2} Stück im Bestand.');
      });
    }

    test('das Bild geht mit, die Datei des verschwundenen ist weg', () async {
      final root = ProductImages.root = Directory.systemTemp.createTempSync('bilder');
      addTearDown(() => root.deleteSync(recursive: true));
      final image = Uint8List.fromList([0xFF, 0xD8, 0xFF, 1]);
      backend.setImage(3, image);
      final version = (await ProductService().getProduct(3)).imageVersion!;
      expect((await ProductImages.load(home, 3, version)).$1, image);
      final merged = await merge();
      expect((await ProductImages.load(home, 1, merged.imageVersion!)).$1, image);
      await expectLater(ProductImages.load(home, 3, version), throwsA(isA<FoodStockApiException>()));
    });

    test('ein Bild, das noch nicht beim Server ist, gehört danach zum gebliebenen', () async {
      final jobs = ImageQueue();
      await jobs.add(ImageJob(id: 'bild', server: home, productId: 3, title: 'Cola Kasten'));
      await jobs.flush();
      expect(jobs.failed.single.error, 'Open Food Facts hat kein Bild zu diesem Produkt');
      backend.publicImages[bottle] = Uint8List(4);
      await merge();
      await jobs.flush();
      expect([...jobs.waiting, ...jobs.failed], isEmpty);
      expect(backend.images.keys, [1]);
    });
  });

  group('das gebuchte Produkt ist inzwischen in einem anderen aufgegangen', () {
    setUp(() async {
      backend
        ..addProduct(crate, 'Cola Kasten', packageSize: 24)
        ..stockUp(3, 24, '2031-08-01');
      await OfflineCache.refresh();
      backend.offline = true;
    });
    Future<void> mergedElsewhere() async {
      await Outbox().flush();
      backend
        ..offline = false
        ..merge(1, 3);
    }

    test('Einlagern und Auslagern finden es über den Barcode, die Reihenfolge bleibt', () async {
      await Outbox().book(add(crate, product: 3, quantity: 48));
      await Outbox().book(take(crate, product: 3, package: 1));
      await mergedElsewhere();
      await Outbox().flush();
      expect(Outbox().waiting, isEmpty);
      expect([for (final i in backend.inventory) (i['product_id'], i['quantity'])], [(1, 23), (1, 48)]);
      expect((await OfflineCache.find(crate))!.$1.id, 1);
    });

    test('Buchungen aus einer älteren App ohne Barcode ziehen alle mit um', () async {
      for (final take in ['eins', 'zwei']) {
        await Outbox().book(PendingBooking(
            server: home, createdAt: DateTime.now(), takeId: take, productId: 3, name: 'Cola Kasten', quantity: 1));
      }
      await mergedElsewhere();
      await Outbox().flush();
      expect(Outbox().waiting, isEmpty);
      expect(backend.inventory.single['quantity'], 22);
    });

    for (final first in [false, true]) {
      test('ein wartendes Bild geht mit${first ? ', auch wenn es schon abgelehnt war' : ''}', () async {
        backend.publicImages[bottle] = Uint8List(4);
        final images = ImageQueue();
        await images.add(ImageJob(id: 'bild', server: home, productId: 3, title: 'Cola Kasten'));
        await images.flush();
        await Outbox().book(add(crate, product: 3, quantity: 24));
        await mergedElsewhere();
        if (first) {
          backend.answers['/inventory'] = (503, {'detail': 'gleich'});
          await images.flush();
          expect(images.failed.single.error, 'Produkt nicht gefunden');
          backend.answers.clear();
        }
        await Outbox().flush();
        await images.flush();
        expect([...images.waiting, ...images.failed], isEmpty);
        expect(backend.images.keys, [1]);
      });
    }

    for (final (what, booking, left) in [
      ('Einlagern wird abgelehnt', () => add(crate, product: 3, quantity: 24), 24),
      ('Auslagern geht noch', () => take(crate, product: 3), 23),
    ]) {
      test('ist das andere inzwischen entfernt: $what', () async {
        await Outbox().book(booking());
        await mergedElsewhere();
        backend.products[0]['active'] = false;
        await Outbox().flush();
        expect(Outbox().waiting.firstOrNull?.error, left == 23 ? isNull : startsWith('Dieses Produkt wurde entfernt.'));
        expect([for (final i in backend.inventory) (i['product_id'], i['quantity'])], [(1, left)]);
      });
    }

    test('scheitert die Suche danach, wartet die Buchung', () async {
      await Outbox().book(add(crate, product: 3, quantity: 24));
      await mergedElsewhere();
      backend.answers['/scan/$crate'] = (503, {'detail': 'gerade beschäftigt'});
      await Outbox().flush();
      expect(Outbox().waiting.single.rejected, isFalse);
      backend.answers.clear();
      await Outbox().flush();
      expect(Outbox().waiting, isEmpty);
    });

    for (final (known, left) in [(true, null), (false, 'Produkt nicht gefunden')]) {
      test('unter „Bestand“ gebucht steht der Barcode nur beim Produkt: ${known ? 'gemerkt' : 'unbekannt'}', () async {
        if (!known) SharedPreferences.setMockInitialValues({});
        await Outbox().book(PendingBooking(
            server: home, createdAt: DateTime.now(), takeId: 'ohne', productId: 3, name: 'Cola Kasten', quantity: 1));
        await mergedElsewhere();
        await Outbox().flush();
        expect(Outbox().waiting.firstOrNull?.error, left);
        expect(backend.inventory.single['quantity'], known ? 23 : 24);
      });
    }

    test('gibt es beide noch, wird nichts umgebucht', () async {
      await Outbox().book(take(crate, product: 3, package: 99));
      await Outbox().flush();
      backend.offline = false;
      backend.products[2]['barcode'] = null;
      backend.addBarcode(1, crate, 24);
      await Outbox().flush();
      final left = Outbox().waiting.single;
      expect((left.productId, left.error), (3, 'Diese Packung gehört nicht zu diesem Produkt'));
    });
  });
}

typedef HasSizes = (List<String>, int? Function(String));
