import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/models/pending_booking.dart';
import 'package:foodstockmobile/models/scan_result.dart';
import 'package:foodstockmobile/services/api_config.dart';
import 'package:foodstockmobile/services/auth_service.dart';
import 'package:foodstockmobile/services/foodstock_api_client.dart';
import 'package:foodstockmobile/services/inventory_service.dart';
import 'package:foodstockmobile/services/offline_cache.dart';
import 'package:foodstockmobile/services/outbox.dart';
import 'package:foodstockmobile/services/product_service.dart';
import 'package:foodstockmobile/services/server_version.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:uuid/uuid.dart';

import 'fake_backend.dart';

/// Ein Handy, dessen Speicher voll ist.
class FullStorage extends InMemorySharedPreferencesStore {
  FullStorage() : super.empty();
  @override
  Future<bool> setValue(String valueType, String key, Object value) async => false;
}

void main() {
  const milk = '4006381333931', rice = '96385074', tea = '4002221050136';
  const home = 'http://zuhause:8002';
  late FakeBackend backend;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    await ApiConfig.setBaseUrl(home);
    backend = FakeBackend()
      ..addProduct(milk, 'Milch')
      ..addProduct(rice, 'Reis');
    FoodStockApiClient().onUnauthorized = null;
  });

  String id() => const Uuid().v4();

  PendingBooking add(String barcode,
          {int? product, int quantity = 1, DateTime? until, String name = 'Artikel', String? brand}) =>
      PendingBooking(
          server: ApiConfig.baseUrl, createdAt: DateTime.now(), addId: id(), productId: product, barcode: barcode, //
          name: name, brand: brand, quantity: quantity, expirationDate: until, locationId: 1);

  PendingBooking take(String barcode, {int? product, int quantity = 1, int? package}) => PendingBooking(
      server: ApiConfig.baseUrl, createdAt: DateTime.now(), takeId: id(), productId: product, barcode: barcode, //
      name: 'Artikel', quantity: quantity, inventoryId: package);

  PendingBooking opened(String barcode, {int? product, required DateTime until, int? package}) => PendingBooking(
      server: ApiConfig.baseUrl, createdAt: DateTime.now(), takeId: id(), addId: id(), productId: product, //
      barcode: barcode, name: 'Artikel', quantity: 1, expirationDate: until, locationId: 2, inventoryId: package);

  /// Bucht ohne Verbindung und wartet, bis der erfolglose Versuch vorbei ist.
  Future<void> bookOffline(List<PendingBooking> bookings) async {
    backend.offline = true;
    for (final b in bookings) {
      expect(await Outbox().book(b), BookingResult.queued);
    }
    await Outbox().flush();
    backend
      ..offline = false
      ..requests.clear();
  }

  /// Die App startet neu und liest nur, was wirklich gespeichert ist.
  Future<void> restart() async {
    SharedPreferences.resetStatic();
    Outbox.restart();
    await Outbox().load();
  }

  /// IDs in der Reihenfolge, in der sie beim Server ankamen.
  List<Object?> sentIds() => [
        for (final r in backend.requests)
          if (r.method == 'POST' && r.body.contains('client_operation_id'))
            (jsonDecode(r.body) as Map)['client_operation_id'],
      ];

  int stock(int product) => backend.inventory
      .where((i) => i['product_id'] == product && i['status'] == 'active')
      .fold(0, (sum, i) => sum + (i['quantity'] as int));

  Future<List<dynamic>> stored() async {
    SharedPreferences.resetStatic();
    return jsonDecode((await SharedPreferences.getInstance()).getString('outbox') ?? '[]') as List;
  }

  test('mit Verbindung wird sofort gebucht und nichts bleibt liegen', () async {
    expect(await Outbox().book(add(milk, product: 1, quantity: 2)), BookingResult.sent);
    expect(stock(1), 2);
    expect(Outbox().waiting, isEmpty);
    expect(await stored(), isEmpty);
  });

  group('ohne Verbindung eine Packungsgröße gewählt, und der Server kennt das Produkt schon', () {
    PendingBooking eggs(int quantity, int? size) => PendingBooking(
        server: home, createdAt: DateTime.now(), addId: id(), barcode: tea, name: 'Eier', //
        quantity: quantity, packageSize: size);

    test('dann gilt die vorhandene, auch wenn das Senden zwischendurch abbricht', () async {
      backend.version = '1.0.6';
      await bookOffline([eggs(10, 10), eggs(20, null), eggs(12, 12)]);
      backend
        ..addProduct(tea, 'Eier', packageSize: 6)
        ..failFor = '/inventory';
      await Outbox().flush();
      await restart();
      await Outbox().flush();
      expect([for (final i in backend.inventory) i['quantity']], [10, 20, 12]);
      expect(backend.products.last['package_size'], 6);
    });

    test('steht dort noch keine, gilt die gewählte', () async {
      backend.version = '1.0.6';
      await bookOffline([eggs(10, 10)]);
      backend.addProduct(tea, 'Eier');
      await Outbox().flush();
      expect((stock(3), backend.products.last['package_size']), (10, 10));
    });

    test('war es die eigene Anlage mit verlorener Antwort, gilt auch die spätere Änderung', () async {
      backend.version = '1.0.6';
      await bookOffline([eggs(10, 10), eggs(12, 12)]);
      backend.loseAnswerFor = '/products';
      await Outbox().flush();
      await Outbox().flush();
      expect((stock(3), backend.products.last['package_size']), (22, 12));
    });
  });

  test('schon vor dem Senden liegt die Buchung auf dem Handy', () async {
    backend.hold = Completer();
    final b = add(milk, product: 1);
    final result = Outbox().book(b);
    await pumpEventQueue();
    expect(backend.sent('POST', '/inventory'), hasLength(1));
    expect((await stored()).single, containsPair('add_id', b.addId));
    expect(Outbox().waiting, isEmpty, reason: 'wird nicht als wartend angezeigt, solange die Seite noch wartet');
    backend.hold!.complete();
    expect(await result, BookingResult.sent);
  });

  test('Neustart mit voller Warteschlange: alles genau einmal und in der richtigen Reihenfolge', () async {
    final bookings = [
      add(milk, product: 1, quantity: 3, until: DateTime(2031, 5, 1)),
      add(rice, product: 2),
      take(milk, product: 1, quantity: 2),
      add(milk, product: 1, until: DateTime(2031, 4, 1)),
      take(rice, product: 2),
    ];
    await bookOffline(bookings);
    await restart();
    expect(Outbox().waiting, hasLength(5));
    await Outbox().flush();
    expect(sentIds(), [for (final b in bookings) b.takeId ?? b.addId]);
    expect((stock(1), stock(2)), (2, 0));
    expect(backend.inventory.last, containsPair('expiration_date', '2031-04-01'));
    expect(await stored(), isEmpty);
    await restart();
    await Outbox().flush();
    expect(sentIds(), hasLength(5));
  });

  test('verlorene Antwort: gleiche ID, nur einmal gebucht', () async {
    backend.loseAnswerFor = '/inventory';
    final b = add(milk, product: 1, quantity: 2);
    expect(await Outbox().book(b), BookingResult.queued);
    expect(stock(1), 2);
    await restart();
    await Outbox().flush();
    expect(sentIds(), [b.addId, b.addId]);
    expect(stock(1), 2);
    expect(Outbox().waiting, isEmpty);
  });

  test('App beendet, nachdem der Server gebucht hat: nach dem Neustart nicht doppelt', () async {
    backend.hold = Completer();
    final result = Outbox().book(take(milk, product: 1));
    await pumpEventQueue();
    final before = (await SharedPreferences.getInstance()).getString('outbox')!;
    backend
      ..stockUp(1, 5, null)
      ..hold!.complete()
      ..hold = null;
    await result;
    expect(stock(1), 4);
    await (await SharedPreferences.getInstance()).setString('outbox', before);
    await restart();
    expect(Outbox().waiting, hasLength(1));
    await Outbox().flush();
    expect(stock(1), 4);
    expect(Outbox().waiting, isEmpty);
  });

  test('Ablehnung in der Mitte hält nur denselben Artikel auf', () async {
    final first = add(milk, product: 1), rejected = take(rice, product: 2), after = add(rice, product: 2);
    final last = take(milk, product: 1);
    await bookOffline([first, rejected, after, last]);
    backend.answers['/products/2/consume'] = (422, {'detail': 'Menge ungültig'});
    await Outbox().flush();
    expect(sentIds(), [first.addId, rejected.takeId, last.takeId]);
    await restart();
    final left = Outbox().waiting;
    expect(left.map((b) => (b.rejected, b.error)), [(true, 'Menge ungültig'), (false, null)]);
    expect(Outbox().isBlocked(left[1]), isTrue);

    // Von selbst wird die abgelehnte nicht wieder geschickt.
    backend.requests.clear();
    await Outbox().flush();
    expect(sentIds(), isEmpty);
    // Andere Artikel gehen weiter direkt durch, derselbe reiht sich dahinter ein.
    expect(await Outbox().book(add(milk, product: 1)), BookingResult.sent);
    final third = add(rice, product: 2);
    expect(await Outbox().book(third), BookingResult.queued);

    backend
      ..answers.clear()
      ..requests.clear();
    await Outbox().retry(Outbox().waiting.first);
    expect(sentIds(), [rejected.takeId, after.addId, third.addId]);
    expect(await stored(), isEmpty);
  });

  test('Verwerfen gibt die folgenden Buchungen frei und bleibt nach Neustart verworfen', () async {
    final rejected = add(milk, product: 77), after = add(milk, product: 1);
    await bookOffline([rejected, after]);
    await Outbox().flush();
    expect(Outbox().waiting.first.error, 'Produkt nicht gefunden');
    await Outbox().discard(rejected);
    await restart();
    await Outbox().flush();
    expect(sentIds(), [rejected.addId, after.addId]);
    expect(stock(1), 1);
  });

  test('gleichzeitige Auslöser senden nie doppelt oder nebeneinander', () async {
    final bookings = [add(milk, product: 1), add(rice, product: 2), take(milk, product: 1)];
    await bookOffline(bookings);
    backend.hold = Completer();
    final runs = [Outbox().flush(), Outbox().flush()];
    await pumpEventQueue();
    // Eine erfolgreiche Anfrage löst ebenfalls aus, und währenddessen kommt noch eine Buchung.
    await ProductService().getProducts();
    final late = add(rice, product: 2);
    expect(await Outbox().book(late), BookingResult.queued);
    backend.hold!.complete();
    await Future.wait([...runs, Outbox().flush()]);
    expect(backend.maxWriting, 1);
    expect(sentIds(), [for (final b in [...bookings, late]) b.takeId ?? b.addId]);
    expect(Outbox().waiting, isEmpty);
  });

  test('eine erfolgreiche Anfrage schickt Wartendes von selbst los', () async {
    await bookOffline([add(milk, product: 1)]);
    var reported = 0;
    Outbox().changed.addListener(() => reported++);
    await ProductService().getProducts();
    await pumpEventQueue();
    expect(stock(1), 1);
    expect(reported, 1);
  });

  group('Serveradresse', () {
    test('nach einem Wechsel geht nichts an den anderen Server', () async {
      await bookOffline([add(milk, product: 1), add(tea, name: 'Tee')]);
      await ApiConfig.setBaseUrl('http://woanders:8002');
      await Outbox().flush();
      await ProductService().getProducts();
      await pumpEventQueue();
      expect(backend.requests.map((r) => r.method), ['GET']);
      expect((Outbox().waiting.length, Outbox().elsewhere.length), (0, 2));
      expect(await Outbox().book(add(rice, product: 2)), BookingResult.sent);
      expect(backend.sent('POST', '/inventory').single.url.host, 'woanders');
      await pumpEventQueue(); // Die Einkaufsliste lädt nach dem Buchen nebenher neu.

      backend.requests.clear();
      await ApiConfig.setBaseUrl(home);
      await restart();
      await Outbox().flush();
      expect(backend.requests.map((r) => r.url.host).toSet(), {'zuhause'});
      expect(Outbox().elsewhere, isEmpty);
      expect(await stored(), isEmpty);
    });

    test('Wechsel mitten in „Geöffnet“: der zweite Teil wartet auf den alten Server', () async {
      backend.stockUp(1, 1, '2031-05-01');
      await bookOffline([opened(milk, product: 1, until: DateTime(2031, 1, 1))]);
      backend.hold = Completer();
      final run = Outbox().flush();
      await pumpEventQueue();
      await ApiConfig.setBaseUrl('http://woanders:8002');
      backend.hold!.complete();
      await run;
      expect(backend.requests.map((r) => (r.url.host, r.url.path)), [('zuhause', '/products/1/consume')]);
      await ApiConfig.setBaseUrl(home);
      await Outbox().flush();
      expect(backend.requests.last.url.toString(), '$home/inventory');
      expect(stock(1), 1);
    });

    test('Wechsel während des Sendens: der neue Server erfährt nichts, sein Zwischenspeicher bleibt', () async {
      const other = 'http://woanders:8002';
      final api = FoodStockApiClient();
      await AuthService().login('test', 'geheim');
      final token = 'Bearer ${api.accessToken}';
      await bookOffline([add(milk, product: 1, quantity: 3), add(rice, product: 2)]);
      backend.hold = Completer();
      final run = Outbox().flush();
      await pumpEventQueue();
      await ApiConfig.setBaseUrl(other);
      api.setAccessToken('anmeldung-woanders');
      await OfflineCache.refresh();
      expect(await OfflineCache.readInventory(), isNotNull);
      backend.hold!.complete();
      await run;
      await pumpEventQueue();

      List<(String, String?)> booked() =>
          [for (final r in backend.sent('POST', '/inventory')) (r.url.host, r.headers['Authorization'])];
      expect(booked(), [('zuhause', token)]);
      expect((await OfflineCache.readInventory())!.$1, isEmpty, reason: 'die Milch liegt zu Hause');
      expect((Outbox().waiting.length, Outbox().elsewhere.single.barcode), (0, rice));

      await ApiConfig.setBaseUrl(home);
      await AuthService().login('test', 'geheim');
      await Outbox().flush();
      expect(booked().last, ('zuhause', 'Bearer ${api.accessToken}'));
      expect((stock(1), stock(2)), (3, 1));
      expect(Outbox().elsewhere, isEmpty);
    });

    test('was der alte Server nach dem Wechsel bestätigt, gilt nicht als Bestand des neuen', () async {
      await OfflineCache.refresh();
      await bookOffline([add(milk, product: 1, quantity: 3)]);
      backend.hold = Completer();
      final run = Outbox().flush();
      await pumpEventQueue();
      await ApiConfig.setBaseUrl('http://woanders:8002');
      backend.hold!.complete();
      await run;
      expect(await OfflineCache.readInventory(), isNull);
      await ApiConfig.setBaseUrl(home);
      expect((await OfflineCache.readInventory())!.$1.single.quantity, 3);
    });

    test('eine späte Antwort des alten Servers überschreibt nichts vom neuen', () async {
      const other = 'http://woanders:8002';
      final late = Completer<http.Response>(), real = FoodStockApiClient().httpClient;
      FoodStockApiClient().httpClient = MockClient((_) => late.future);
      final old = OfflineCache.fetch(OfflineCache.locations), version = ServerVersion.refresh();
      await pumpEventQueue();
      FoodStockApiClient().httpClient = real;
      await ApiConfig.setBaseUrl(other);
      backend.version = '1.0.4';
      await OfflineCache.refresh();
      var successes = 0;
      FoodStockApiClient().successes.addListener(() => successes++);
      late.complete(http.Response('[]', 200));
      expect(await old, isEmpty);
      await version;
      expect((await OfflineCache.readLocations())!.$1, hasLength(2));
      expect(ServerVersion.isRecent, isTrue);
      expect(successes, 0, reason: 'über den neuen Server sagt sie nichts');
    });
  });

  group('unbekanntes Produkt', () {
    test('wird beim Senden einmal angelegt, auch für die folgenden Buchungen', () async {
      await bookOffline([
        add(tea, name: 'Cold Tea', brand: 'Meßmer', quantity: 3),
        take(tea),
        add(tea, name: 'Cold Tea', brand: 'Meßmer', until: DateTime(2031)),
      ]);
      await restart();
      // Angelegt, aber die Antwort geht verloren: Beim nächsten Mal gibt es den Barcode schon.
      backend.loseAnswerFor = '/products';
      await Outbox().flush();
      expect(Outbox().waiting, hasLength(3));
      await restart();
      await Outbox().flush();
      expect(backend.products.where((p) => p['barcode'] == tea).single,
          allOf(containsPair('name', 'Cold Tea'), containsPair('manufacturer', 'Meßmer')));
      expect(stock(3), 3);
      expect(Outbox().waiting, isEmpty);
    });

    test('hat es inzwischen jemand angelegt, gilt das vorhandene', () async {
      await bookOffline([add(tea, name: 'Irgendein Tee', quantity: 2)]);
      backend.addProduct(tea, 'Cold Tea', brand: 'Meßmer');
      await Outbox().flush();
      expect(backend.products, hasLength(3));
      expect(stock(3), 2);
    });

    test('ist es entfernt, wird darauf nicht stillschweigend eingelagert', () async {
      final b = add(tea, name: 'Tee', quantity: 2);
      await bookOffline([b, take(tea)]);
      backend.addProduct(tea, 'Cold Tea')['active'] = false;
      await Outbox().flush();
      expect(b.rejected, isTrue);
      expect(b.error, contains('Dieses Produkt wurde entfernt.'));
      expect(stock(3), 0);
      // Zurückgeholt gehen beide Buchungen raus.
      backend.products.last['active'] = true;
      await Outbox().retry(b);
      expect(Outbox().waiting, isEmpty);
      expect(stock(3), 1);
    });

    test('Restbestand eines entfernten Produkts lässt sich auslagern', () async {
      backend
        ..addProduct(tea, 'Cold Tea')['active'] = false
        ..stockUp(3, 2, '2031-05-01');
      await bookOffline([take(tea)]);
      await Outbox().flush();
      expect(Outbox().waiting, isEmpty);
      expect(stock(3), 1);
    });

    test('Auslagern legt nie ein Produkt an', () async {
      final b = take(tea);
      await bookOffline([b]);
      await Outbox().flush();
      expect(backend.products, hasLength(2));
      expect((b.rejected, b.error), (true, 'Das Produkt gibt es auf dem Server nicht.'));
    });
  });

  group('Geöffnet', () {
    final until = DateTime(2031, 1, 1);
    setUp(() => backend.stockUp(1, 2, '2031-05-01', location: 1));

    test('entnimmt zuerst und bucht dann zurück', () async {
      final b = opened(milk, product: 1, until: until);
      await bookOffline([b]);
      await Outbox().flush();
      expect(sentIds(), [b.takeId, b.addId]);
      expect(backend.inventory.map((i) => (i['quantity'], i['expiration_date'])),
          [(1, '2031-05-01'), (1, '2031-01-01')]);
    });

    for (final (name, lose) in [('Abbruch vor', false), ('verlorene Antwort bei', true)]) {
      test('$name der zweiten Hälfte und Neustart', () async {
        lose ? backend.loseAnswerFor = '/inventory' : backend.failFor = '/inventory';
        expect(await Outbox().book(opened(milk, product: 1, until: until)), BookingResult.queued);
        await restart();
        expect(Outbox().waiting.single.taken, isTrue);
        await Outbox().flush();
        expect(backend.sent('POST', '/products/1/consume'), hasLength(1));
        expect(backend.inventory.map((i) => i['quantity']), [1, 1]);
      });
    }

    test('läuft die Anmeldung vor der zweiten Hälfte ab, geht kein Stück verloren', () async {
      backend.answers['/inventory'] = (401, {'detail': 'Ungültiges oder abgelaufenes Token'});
      expect(await Outbox().book(opened(milk, product: 1, until: until)), BookingResult.queued);
      expect(stock(1), 1);
      await restart();
      backend.answers.clear();
      await Outbox().flush();
      expect(stock(1), 2);
    });

    test('wird die zweite Hälfte abgelehnt, bleibt sie mit Grund stehen', () async {
      backend.answers['/inventory'] = (422, {'detail': 'Lagerort fehlt'});
      final b = opened(milk, product: 1, until: until);
      expect(await Outbox().book(b), BookingResult.queued);
      expect((b.taken, b.rejected, b.error), (true, true, 'Lagerort fehlt'));
      expect(Outbox().waiting, [b]);
      backend.answers.clear();
      await Outbox().retry(b);
      expect(stock(1), 2);
    });
  });

  group('Einlagern bei einem Bestand im Minus', () {
    PendingBooking answered(int? already) => PendingBooking(
        server: ApiConfig.baseUrl, createdAt: DateTime.now(), addId: id(), productId: 1, barcode: milk, //
        name: 'Milch', quantity: 6, alreadyTaken: already);
    setUp(() {
      backend
        ..version = '1.0.4'
        ..stockUp(1, 2, null);
      backend.inventory.last['status'] = 'missing';
    });

    for (final (already, total) in [(2, 4), (0, 6), (null, 6)]) {
      test('die Antwort $already übersteht Warten und Neustart, die Vorschau stimmt', () async {
        await OfflineCache.refresh();
        await bookOffline([answered(already)]);
        await restart();
        final (known, _) = (await OfflineCache.readInventory())!;
        expect(stockAfter(known, Outbox().waiting).single.quantity, total);
        await Outbox().flush();
        final sent = jsonDecode(backend.sent('POST', '/inventory').single.body) as Map;
        expect((sent.containsKey('settle_missing'), sent['settle_missing']),
            (already != null, already == null ? null : already > 0));
        expect(stock(1), total);
        expect((await OfflineCache.readInventory())!.$1.single.quantity, total);
        expect((await OfflineCache.find(milk))!.$1.stock, total);
      });
    }

    test('der Bestand nach der Buchung, auch wenn mehr fehlt', () {
      expect([for (final n in [2, 0, null]) answered(n).applyTo(-2)], [4, 6, 4]);
      expect(answered(6).applyTo(-8), -2);
      expect(stockAfterAdding([], answered(6)), isEmpty);
      expect(answered(0).applyTo(3), 9);
    });

    for (final already in [2, 0]) {
      test('ein älterer Server würde $already übersehen, deshalb bucht er nichts', () async {
        await bookOffline([answered(already)]);
        backend.version = '1.0.3';
        await Outbox().flush();
        expect(backend.sent('POST', '/inventory'), isEmpty);
        expect((Outbox().waiting.single.rejected, Outbox().waiting.single.error),
            (true, 'Zum Verrechnen mit schon Entnommenem braucht der Server FoodStock 1.0.4 oder neuer.'));
        backend.version = '1.0.4';
        await Outbox().retry(Outbox().waiting.single);
        expect(stock(1), 6 - already);
      });
    }
  });

  group('gewählte Packung', () {
    const consume = '/products/1/consume';
    List<Object?> quantities() => [for (final i in backend.inventory) if (i['product_id'] == 1) i['quantity']];
    setUp(() => backend
      ..version = '1.0.4'
      ..stockUp(1, 3, '2031-05-01')
      ..stockUp(1, 3, '2031-08-01'));

    test('wird gebucht, ohne Wahl nimmt der Server die zuerst ablaufende', () async {
      expect(await Outbox().book(take(milk, product: 1, quantity: 2, package: 2)), BookingResult.sent);
      expect(quantities(), [3, 1]);
      await pumpEventQueue(); // Die Einkaufsliste lädt nach dem Buchen nebenher neu.
      backend.requests.clear();
      expect(await Outbox().book(take(milk, product: 1)), BookingResult.sent);
      expect(quantities(), [2, 1]);
      expect(backend.requests.map((r) => r.url.path), [consume], reason: 'ohne Wahl ist die Version egal');
      expect(jsonDecode(backend.requests.single.body), isNot(contains('inventory_id')));
    });

    test('übersteht Warten und Neustart und zählt richtig im Bestand', () async {
      await OfflineCache.refresh();
      await bookOffline([take(milk, product: 1, quantity: 2, package: 2), take(milk, product: 1)]);
      await restart();
      final (known, _) = (await OfflineCache.readInventory())!;
      expect(stockAfter(known, Outbox().waiting).map((e) => (e.id, e.quantity)), [(1, 2), (2, 1)]);
      await Outbox().flush();
      expect(quantities(), [2, 1]);
      final (confirmed, _) = (await OfflineCache.readInventory())!;
      expect(confirmed.map((e) => (e.id, e.quantity)), [(1, 2), (2, 1)], reason: 'auch bestätigt richtig gemerkt');
    });

    test('geht nie an einen Server, der sie übersehen würde', () async {
      final chosen = take(milk, product: 1, package: 2);
      await bookOffline([chosen, take(rice, product: 2)]);
      backend.version = '1.0.3';
      await restart();
      await Outbox().flush();
      expect(backend.sent('POST', consume), isEmpty);
      expect(backend.sent('POST', '/products/2/consume'), hasLength(1), reason: 'andere Artikel gehen weiter');
      final left = Outbox().waiting.single;
      expect((left.rejected, left.error),
          (true, 'Für eine bestimmte Packung braucht der Server FoodStock 1.0.4 oder neuer.'));
      expect(quantities(), [3, 3]);

      backend.version = '1.0.4';
      await Outbox().retry(left);
      expect(sentIds().last, chosen.takeId);
      expect(quantities(), [3, 2]);
      expect(Outbox().waiting, isEmpty);
    });

    test('ist die Version nicht zu erfahren, wartet die Buchung', () async {
      backend.answers['/'] = (503, {'detail': 'Startet noch'});
      await bookOffline([take(milk, product: 1, package: 2)]);
      await Outbox().flush();
      expect(backend.sent('POST', consume), isEmpty);
      expect(Outbox().waiting.single.rejected, isFalse);
      backend.answers.clear();
      await Outbox().flush();
      expect(quantities(), [3, 2]);
    });

    for (final (package, reason) in [
      (1, 'Diese Packung ist nicht mehr im Bestand'),
      (9, 'Diese Packung gehört nicht zu diesem Produkt'),
    ]) {
      test('später abgelehnt bleibt die Buchung stehen: $reason', () async {
        await bookOffline([take(milk, product: 1, package: package)]);
        backend.inventory.first['quantity'] = 0;
        await Outbox().flush();
        expect((Outbox().waiting.single.rejected, Outbox().waiting.single.error), (true, reason));
        expect(quantities(), [0, 3], reason: 'keine andere Packung stattdessen');
        await expectLater(Outbox().book(take(milk, product: 1, package: package)), completion(BookingResult.queued),
            reason: 'wartet hinter der abgelehnten');
      });
    }

    test('Geöffnet entnimmt aus ihr', () async {
      final b = opened(milk, product: 1, until: DateTime(2031, 1, 4), package: 2);
      expect(await Outbox().book(b), BookingResult.sent);
      expect(quantities(), [3, 2, 1]);
      expect(backend.inventory.last, containsPair('expiration_date', '2031-01-04'));
    });

    test('Buchungen einer älteren App-Version bleiben lesbar', () async {
      final old = take(milk, product: 1).toJson()
        ..remove('inventory_id')
        ..remove('package_text')
        ..remove('package_size')
        ..remove('public_image')
        ..remove('photo');
      SharedPreferences.setMockInitialValues({'outbox': jsonEncode([old])});
      Outbox.restart();
      await Outbox().flush();
      expect(quantities(), [2, 3]);
    });
  });

  test('401 verwirft nichts, nach der Anmeldung geht es weiter', () async {
    var logins = 0;
    FoodStockApiClient()
      ..setAccessToken('alt')
      ..onUnauthorized = () => logins++;
    await bookOffline([add(milk, product: 1), add(rice, product: 2)]);
    backend.meStatus = 401;
    await Outbox().flush();
    expect(logins, 1);
    expect(backend.requests, hasLength(1), reason: 'nach 401 nicht weiter probieren');
    expect(await Outbox().book(add(milk, product: 1)), BookingResult.queued);
    await restart();
    expect(Outbox().waiting.map((b) => b.rejected), [false, false, false]);
    backend.meStatus = 200;
    await Outbox().flush();
    expect((stock(1), stock(2)), (2, 1));
  });

  test('läuft die Anmeldung beim Buchen ab, wartet die Buchung', () async {
    backend.meStatus = 401;
    expect(await Outbox().book(add(milk, product: 1)), BookingResult.queued);
    expect(await stored(), hasLength(1));
  });

  test('Serverfehler: später erneut, andere Artikel gehen weiter', () async {
    backend.stockUp(1, 1, '2031-05-01');
    final b = take(milk, product: 1);
    await bookOffline([b, add(milk, product: 1, quantity: 2), add(rice, product: 2)]);
    backend.answers['/products/1/consume'] = (500, {'detail': 'Interner Fehler'});
    await Outbox().flush();
    expect((b.rejected, b.error), (false, 'Interner Fehler'));
    expect((Outbox().waiting.length, stock(1), stock(2)), (2, 1, 1));
    backend.answers.clear();
    await Outbox().flush();
    expect(stock(1), 2);
    expect(Outbox().waiting, isEmpty);
  });

  test('fremde Antworten gelten nicht als gebucht', () async {
    await bookOffline([add(milk, product: 1)]);
    for (final page in ['<html>Hotel-WLAN</html>', '', '{}']) {
      FoodStockApiClient().httpClient = _AlwaysAnswers(page);
      await Outbox().flush();
      expect(Outbox().waiting.single.rejected, isFalse, reason: page);
    }
  });

  for (final status in [403, 422]) {
    test('sofort mit $status beantwortet: Fehler an die Seite, nichts in der Warteschlange', () async {
      backend.answers['/inventory'] = (status, {'detail': 'geht nicht'});
      await expectLater(Outbox().book(add(milk, product: 1)),
          throwsA(isA<FoodStockApiException>().having((e) => e.message, 'Grund', 'geht nicht')));
      expect(await stored(), isEmpty);
      expect(Outbox().waiting, isEmpty);
    });
  }

  for (final (path, status) in [('/inventory', 503), ('/products/1/consume', 503), ('/inventory', 500)]) {
    test('$status bei $path: wartet und geht mit derselben Kennung noch einmal', () async {
      backend.stockUp(1, 1, '2031-05-01');
      backend.answers[path] = (status, {'detail': 'Das Produkt wird gerade an anderer Stelle geändert.'});
      final b = path == '/inventory' ? add(milk, product: 1) : take(milk, product: 1);
      expect(await Outbox().book(b), BookingResult.queued);
      expect((b.rejected, b.error), (false, 'Das Produkt wird gerade an anderer Stelle geändert.'));
      expect(await stored(), hasLength(1));
      backend.answers.clear();
      await Outbox().flush();
      expect(Outbox().waiting, isEmpty);
      expect(stock(1), path == '/inventory' ? 2 : 0);
      final ids = [for (final r in backend.sent('POST', path)) (jsonDecode(r.body) as Map)['client_operation_id']];
      expect(ids, [b.addId ?? b.takeId, b.addId ?? b.takeId]);
    });
  }

  test('gebucht und trotzdem mit 500 beantwortet: am Ende steht es einmal da', () async {
    backend.failAfter = '/inventory';
    expect(await Outbox().book(add(milk, product: 1, quantity: 2)), BookingResult.queued);
    await Outbox().flush();
    expect((stock(1), Outbox().waiting.length), (2, 0));
  });

  test('dauerhaft 500: andere Artikel gehen sofort raus, verwerfen geht', () async {
    backend.answers['/products/1/consume'] = (500, {'detail': 'Interner Fehler'});
    final stuck = take(milk, product: 1);
    expect(await Outbox().book(stuck), BookingResult.queued);
    expect(await Outbox().book(add(rice, product: 2)), BookingResult.sent);
    // Derselbe Artikel wartet dahinter, sonst stimmt die Reihenfolge nicht.
    expect(await Outbox().book(add(milk, product: 1)), BookingResult.queued);
    await Outbox().flush();
    expect((stock(1), stock(2)), (0, 1));
    expect((stuck.rejected, stuck.error), (false, 'Interner Fehler'));
    await Outbox().discard(stuck);
    await Outbox().flush();
    expect((stock(1), Outbox().waiting.length), (1, 0));
  });

  test('ohne Produkt und Barcode: verständlich abgelehnt, der Rest geht weiter', () async {
    final broken = PendingBooking(
        server: ApiConfig.baseUrl, createdAt: DateTime.now(), takeId: id(), name: 'Tee', quantity: 1);
    await bookOffline([add(rice, product: 2), broken, add(milk, product: 1)]);
    await Outbox().flush();
    expect((broken.rejected, broken.error),
        (true, 'Zu dieser Buchung fehlt das Produkt. Bitte verwirf sie und buche neu.'));
    expect(stock(1), 1);
    expect(Outbox().waiting, [broken]);
  });

  test('ein Fehler in der App steht nicht im Wortlaut in der Liste', () async {
    final b = take(tea);
    await bookOffline([b]);
    backend.answers['/scan/$tea'] = (200, {'found': true, 'source': 'local', 'product': 'kaputt'});
    await Outbox().flush();
    expect((b.rejected, b.error),
        (false, 'Unerwarteter Fehler in der App. Bleibt das so, verwirf die Buchung und buche neu.'));
  });

  test('meldet auch Ablehnen, Verwerfen und erneutes Senden', () async {
    final b = take(milk, product: 1);
    await bookOffline([b]);
    var reported = 0;
    Outbox().changed.addListener(() => reported++);
    backend.answers['/products/1/consume'] = (422, {'detail': 'geht nicht'});
    await Outbox().flush();
    expect(reported, 1);
    await Outbox().flush();
    expect(reported, 1, reason: 'nichts Neues');
    await Outbox().retry(b);
    expect(reported, 3, reason: 'erst zählt sie wieder mit, dann wieder nicht');
    await Outbox().discard(b);
    expect(reported, 4);
  });

  test('nur was gespeichert ist, gilt als eingereiht', () async {
    SharedPreferencesStorePlatform.instance = FullStorage();
    await restart();
    backend.offline = true;
    final b = add(milk, product: 1);
    for (final reachable in [true, false]) {
      FoodStockApiClient().reachable = reachable;
      await expectLater(
          Outbox().book(b), throwsA(isA<FoodStockApiException>().having((e) => e.isOffline, '0', isTrue)));
      expect(Outbox().waiting, isEmpty);
    }
    // Mit Verbindung stört der volle Speicher nicht.
    backend.offline = false;
    FoodStockApiClient().reachable = true;
    expect(await Outbox().book(b), BookingResult.sent);
    expect(stock(1), 1);
  });

  test('beschädigte Warteschlange wird aufgehoben und blockiert nicht', () async {
    SharedPreferences.setMockInitialValues({'outbox': '[{"kaputt":'});
    await restart();
    expect(await Outbox().book(add(milk, product: 1)), BookingResult.sent);
    expect((await SharedPreferences.getInstance()).getString('outbox_beschaedigt'), '[{"kaputt":');
  });

  group('Zwischenspeicher', () {
    test('kennt Produkte und Bestand ohne Verbindung und rechnet Bestätigtes ein', () async {
      backend
        ..stockUp(1, 2, '2031-05-01')
        ..stockUp(1, 1, null);
      await OfflineCache.refresh();
      expect(await Outbox().book(take(milk, product: 1)), BookingResult.sent);
      expect(await Outbox().book(add(milk, product: 1, until: DateTime(2031, 4, 1))), BookingResult.sent);
      expect(await Outbox().book(add(tea, name: 'Tee', quantity: 4)), BookingResult.sent);
      backend.offline = true;
      final (product, entries, _) = (await OfflineCache.find(milk))!;
      expect(product.name, 'Milch');
      expect(entries.map((e) => (e.quantity, e.expirationDate)),
          [(1, DateTime(2031, 4, 1)), (1, DateTime(2031, 5, 1)), (1, null)]);
      // Genau das steht auch auf dem Server.
      backend.offline = false;
      final (fresh, known) = (await InventoryService().getInventoryForProduct(1), await OfflineCache.find(tea));
      expect(fresh.map((e) => (e.quantity, e.expirationDate)), entries.map((e) => (e.quantity, e.expirationDate)));
      expect((known!.$1.id, known.$2.single.quantity), (3, 4));
      expect(await OfflineCache.find('12345678'), isNull);
    });

    test('kennt auch entfernte Produkte und merkt sich, wenn sie zurück sind', () async {
      backend.products.first['active'] = false;
      expect((await ProductService().getProducts()).map((p) => p.name), ['Reis']);
      final removed = (await OfflineCache.find(milk))!.$1;
      expect(removed.active, isFalse);
      await OfflineCache.remember(ProductSuggestion.fromJson({...removed.toJson(), 'active': true}));
      expect((await OfflineCache.find(milk))!.$1.active, isTrue);
      expect((await OfflineCache.find(rice))!.$1.active, isTrue);
    });

    test('passt er nach dem Buchen nicht zum Server, wird er neu geladen', () async {
      backend.stockUp(1, 3, '2031-05-01');
      await OfflineCache.refresh();
      backend.requests.clear();
      await Outbox().book(take(milk, product: 1));
      expect(backend.sent('GET', '/inventory'), isEmpty, reason: 'stimmt überein');
      Future<List<int>> known() async => [for (final e in (await OfflineCache.readInventory())!.$1) e.quantity];
      expect(await known(), [2]);

      // Inzwischen hat jemand anders etwas entnommen.
      backend.inventory.first['quantity'] = 1;
      await Outbox().book(add(milk, product: 1, quantity: 4));
      expect(backend.sent('GET', '/inventory'), hasLength(1));
      expect(await known(), [1, 4]);
    });

    test('gilt nur für den Server, von dem er stammt', () async {
      await OfflineCache.refresh();
      expect((await OfflineCache.readLocations())!.$1.map((l) => l.name), ['Keller', 'Kühlschrank']);
      await ApiConfig.setBaseUrl('http://woanders:8002');
      expect(await OfflineCache.find(milk), isNull);
      expect(await OfflineCache.readLocations(), isNull);
    });

    test('wartende Buchungen ändern den angezeigten Bestand, abgelehnte nicht', () async {
      backend
        ..stockUp(1, 2, '2031-05-01')
        ..stockUp(2, 5, '2031-06-01');
      final server = await InventoryService().getInventory();
      final rejected = take(rice, product: 2)..rejected = true;
      final shown = stockAfter(server, [
        opened(milk, product: 1, until: DateTime(2031, 1, 1)),
        take(milk, product: 1),
        rejected,
        opened(rice, product: 2, until: DateTime(2031, 5, 30))..taken = true,
      ]);
      expect(shown.map((e) => (e.productId, e.quantity, e.expirationDate)),
          [(1, 1, DateTime(2031, 5, 1)), (2, 1, DateTime(2031, 5, 30)), (2, 5, DateTime(2031, 6, 1))]);
    });
  });
}

class _AlwaysAnswers extends http.BaseClient {
  _AlwaysAnswers(this.body);
  final String body;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async =>
      http.StreamedResponse(Stream.value(utf8.encode(body)), 200);
}
