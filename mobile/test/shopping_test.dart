import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/models/pending_booking.dart';
import 'package:foodstockmobile/models/shopping_item.dart';
import 'package:foodstockmobile/services/api_config.dart';
import 'package:foodstockmobile/services/foodstock_api_client.dart';
import 'package:foodstockmobile/services/offline_cache.dart';
import 'package:foodstockmobile/services/outbox.dart';
import 'package:foodstockmobile/services/shopping_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:uuid/uuid.dart';

import 'fake_backend.dart';

/// Ein Handy, dessen Speicher voll ist.
class FullStorage extends InMemorySharedPreferencesStore {
  FullStorage(super.data) : super.withData();
  @override
  Future<bool> setValue(String valueType, String key, Object value) async => false;
}

/// Haken auf der Einkaufsliste in der Warteschlange. Die Seite selbst steht in `away_test.dart`.
void main() {
  const milk = '4006381333931', rice = '96385074';
  const home = 'http://zuhause:8002', elsewhere = 'http://woanders:8002';
  late FakeBackend backend;
  late ShoppingItem milkItem, riceItem;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    await ApiConfig.setBaseUrl(home);
    backend = FakeBackend()..version = '1.0.8';
    backend
      ..addProduct(milk, 'Milch')
      ..addProduct(rice, 'Reis')
      ..needs(1)
      ..needs(2);
    await OfflineCache.refresh();
    [milkItem, riceItem] = (await OfflineCache.readShopping())!.$1;
    backend.requests.clear();
    FoodStockApiClient().onUnauthorized = null;
  });

  PendingBooking store(String barcode, {int? product}) => PendingBooking(
      server: ApiConfig.baseUrl, createdAt: DateTime.now(), addId: const Uuid().v4(), productId: product, //
      barcode: barcode, name: 'Artikel', quantity: 1);

  Future<BookingResult> mark(ShoppingItem item, [String status = 'purchased']) => Outbox().mark(item, status);

  /// Die App startet neu und liest nur, was wirklich gespeichert ist.
  Future<void> restart() async {
    SharedPreferences.resetStatic();
    Outbox.restart();
    await Outbox().load();
  }

  /// Ohne Verbindung tun, was [work] tut. Danach ist der Server wieder da.
  Future<void> away(Future<void> Function() work) async {
    backend.offline = true;
    await work();
    await Outbox().flush();
    backend
      ..offline = false
      ..requests.clear();
  }

  /// Was sich beim Server ändern sollte, in der Reihenfolge der Ankunft.
  List<String> changes() => [
        for (final r in backend.requests)
          if (r.method != 'GET')
            r.method == 'PATCH'
                ? '${r.url.path} ${(jsonDecode(r.body) as Map)['status']}'
                : '${r.url.path} ${(jsonDecode(r.body) as Map)['product_id'] ?? ''}'.trim(),
      ];

  String statusOf(int product) =>
      backend.shopping.firstWhere((i) => i['product_id'] == product)['status'] as String;
  Future<String> remembered(int product) async =>
      (await OfflineCache.readShopping())!.$1.firstWhere((i) => i.productId == product).status;

  /// So, als läge das Abhaken schon [time] zurück.
  Future<void> age(Duration time) async {
    final prefs = await SharedPreferences.getInstance();
    final all = jsonDecode(prefs.getString('outbox')!) as List;
    for (final b in all) {
      b['created_at'] = DateTime.parse(b['created_at'] as String).subtract(time).toIso8601String();
    }
    await prefs.setString('outbox', jsonEncode(all));
    await restart();
  }

  /// UTC ohne Zeitzone, wie der Server antwortet.
  String serverTime(Duration ago) =>
      DateTime.now().toUtc().subtract(ago).toIso8601String().replaceFirst('Z', '');

  test('mit Verbindung geht der Haken sofort raus und steht auch auf dem Handy', () async {
    expect(await mark(milkItem), BookingResult.sent);
    expect(changes(), ['/shopping-list/1 purchased']);
    expect([Outbox().waiting, Outbox().marks], [isEmpty, isEmpty]);
    expect(await remembered(1), 'purchased');
  });

  test('ohne Verbindung wartet er, auch über einen Neustart, und kommt einmal an', () async {
    await away(() async => expect(await mark(milkItem), BookingResult.queued));
    await restart();
    expect(Outbox().marks[1]!.listStatus, 'purchased');
    expect(Outbox().waiting.single.title, 'Milch');
    await Outbox().flush();
    await Outbox().flush();
    expect(changes(), ['/shopping-list/1 purchased']);
    expect([Outbox().waiting, statusOf(1), await remembered(1)], [isEmpty, 'purchased', 'purchased']);
    await restart();
    expect(Outbox().waiting, isEmpty);
  });

  test('je Produkt zählt nur der letzte Stand', () async {
    await away(() async {
      await mark(milkItem);
      await mark(riceItem);
      await mark(milkItem, 'on_list');
      await mark(milkItem);
      await mark(riceItem, 'on_list');
    });
    expect(Outbox().waiting, hasLength(2));
    await restart();
    await Outbox().flush();
    expect(changes(), ['/shopping-list/1 purchased', '/shopping-list/2 on_list']);
  });

  test('wird der vorige gerade gesendet, folgt der neue danach', () async {
    backend.hold = Completer();
    final first = mark(milkItem);
    await pumpEventQueue();
    final second = mark(milkItem, 'on_list');
    await pumpEventQueue();
    backend.hold!.complete();
    await (first, second).wait;
    await Outbox().flush();
    expect(changes(), ['/shopping-list/1 purchased', '/shopping-list/1 on_list']);
    expect([statusOf(1), await remembered(1), Outbox().waiting], ['on_list', 'on_list', isEmpty]);
  });

  group('Ein alter Haken kommt nie nach dem Einlagern desselben Produkts an', () {
    test('beides geht in der richtigen Reihenfolge raus', () async {
      await away(() async {
        await mark(milkItem);
        await Outbox().book(store(milk, product: 1));
      });
      await restart();
      await Outbox().flush();
      expect(changes(), ['/shopping-list/1 purchased', '/inventory 1']);
      await pumpEventQueue();
      expect((await OfflineCache.readShopping())!.$1.map((i) => i.name), ['Reis']);
    });

    for (final known in [true, false]) {
      test('hängt er fest, wartet das Einlagern${known ? '' : ', auch wenn erst der Server den Barcode kennt'}', () async {
        await away(() => mark(milkItem));
        backend.answers['/shopping-list/1'] = (500, {'detail': 'Fehler'});
        await Outbox().flush();
        expect(await Outbox().book(store(milk, product: known ? 1 : null)), BookingResult.queued);
        await Outbox().book(store(rice, product: 2));
        await Outbox().flush();
        expect(backend.inventory.map((i) => i['product_id']), [2], reason: 'anderes geht weiter');
        expect(Outbox().waiting, hasLength(2));
        backend.answers.clear();
        await restart();
        backend.requests.clear();
        await Outbox().flush();
        expect(changes(), ['/shopping-list/1 purchased', '/inventory 1']);
      });
    }

    test('hat ein anderes Handy inzwischen eingelagert, gilt der Haken nicht mehr', () async {
      await away(() async {
        await mark(milkItem);
        await mark(riceItem);
      });
      await age(const Duration(hours: 5));
      // Milch ist wieder da gewesen und schon wieder knapp.
      backend.stockUp(1, 1, null, added: serverTime(const Duration(hours: 2)));
      await Outbox().flush();
      expect(changes(), ['/shopping-list/2 purchased']);
      expect([statusOf(1), Outbox().waiting], ['needed', isEmpty]);
    });

    test('was schon vor dem Abhaken eingelagert war, ändert nichts', () async {
      await away(() => mark(milkItem));
      await age(const Duration(hours: 1));
      backend.stockUp(1, 1, null, added: serverTime(const Duration(hours: 2)));
      await Outbox().flush();
      expect(changes(), ['/shopping-list/1 purchased']);
    });

    for (final interrupted in [false, true]) {
      test('selbst eingelagert und danach abgehakt: der Haken gilt${interrupted ? ', auch nach einer Unterbrechung' : ''}', () async {
        backend.products.first['minimum_stock'] = 5;
        await away(() async {
          await Outbox().book(store(milk, product: 1));
          await mark(milkItem);
        });
        await age(const Duration(hours: 5));
        if (interrupted) {
          backend.answers['/shopping-list/1'] = (500, {'detail': 'Fehler'});
          await Outbox().flush();
          backend.answers.clear();
          await restart();
        }
        await Outbox().flush();
        expect(changes().last, '/shopping-list/1 purchased');
        expect([statusOf(1), Outbox().waiting], ['purchased', isEmpty]);
      });
    }

    test('ein Server vor 1.0.5 nennt das Einlagern nicht, dort gilt der Haken', () async {
      backend.version = '1.0.3';
      await away(() => mark(milkItem));
      await age(const Duration(hours: 5));
      backend.stockUp(1, 1, null);
      await Outbox().flush();
      expect(changes(), ['/shopping-list/1 purchased']);
    });
  });

  group('Der Server nimmt ihn nicht an:', () {
    test('steht es nicht mehr auf der Liste, fällt er still weg', () async {
      await away(() => mark(milkItem));
      backend.shopping.removeWhere((i) => i['product_id'] == 1);
      await Outbox().flush();
      expect([Outbox().waiting, Outbox().stopped], [isEmpty, isNull]);
      expect((await OfflineCache.readShopping())!.$1.map((i) => i.name), ['Reis']);
      expect(await mark(milkItem), BookingResult.sent, reason: 'auch mit Verbindung keine Meldung');
    });

    test('404, obwohl es dort noch steht: abgelehnt, nicht verschwunden', () async {
      await away(() => mark(milkItem));
      backend.answers['/shopping-list/1'] = (404, {'detail': 'Not Found'});
      await Outbox().flush();
      expect([Outbox().waiting.single.rejected, Outbox().marks], [true, isEmpty]);
    });

    test('404 von etwas, das gar nicht FoodStock ist: er wartet', () async {
      await away(() => mark(milkItem));
      backend.answers
        ..['/shopping-list/1'] = (404, {'detail': 'Not Found'})
        ..['/shopping-list'] = (200, {'login': 'bitte'});
      await Outbox().flush();
      expect([Outbox().waiting.single.rejected, Outbox().stopped], [false, isNotNull]);
      backend.answers.clear();
      await Outbox().flush();
      expect([Outbox().waiting, statusOf(1)], [isEmpty, 'purchased']);
    });

    test('abgelehnt bleibt er mit Grund stehen, sofort abgelehnt meldet es die Seite', () async {
      await away(() => mark(milkItem));
      backend.answers['/shopping-list/1'] = (422, {'detail': 'Eingabe ungültig'});
      await Outbox().flush();
      await restart();
      expect((Outbox().waiting.single.rejected, Outbox().waiting.single.error), (true, 'Eingabe ungültig'));
      await expectLater(mark(milkItem), throwsA(isA<FoodStockApiException>()));
      expect(Outbox().waiting, isEmpty, reason: 'der neue ersetzt den alten und kam nicht an');
    });

    test('abgelaufene Anmeldung verwirft nichts', () async {
      await away(() => mark(milkItem));
      backend.meStatus = 401;
      await Outbox().flush();
      expect(Outbox().marks, hasLength(1));
      backend.meStatus = 200;
      await Outbox().flush();
      expect(statusOf(1), 'purchased');
    });

    test('eine fremde Antwort zählt nicht als angekommen', () async {
      backend.answers['/shopping-list/1'] = (200, {'login': 'bitte'});
      expect(await mark(milkItem), BookingResult.queued);
      expect([Outbox().marks, await remembered(1)], [hasLength(1), 'needed']);
    });
  });

  test('verlorene Antwort: noch einmal gesendet, das Ergebnis ist dasselbe', () async {
    backend.loseAnswerFor = '/shopping-list/1';
    expect(await mark(milkItem), BookingResult.queued);
    await restart();
    await Outbox().flush();
    expect(changes(), ['/shopping-list/1 purchased', '/shopping-list/1 purchased']);
    expect([statusOf(1), Outbox().waiting], ['purchased', isEmpty]);
  });

  test('geht nie an einen anderen Server, und dessen Liste zeigt ihn nicht', () async {
    await away(() => mark(milkItem));
    await ApiConfig.setBaseUrl(elsewhere);
    await Outbox().flush();
    expect([changes(), Outbox().marks, Outbox().elsewhere], [isEmpty, isEmpty, hasLength(1)]);
    await mark(milkItem, 'on_list'); // dieselbe Nummer, dort etwas anderes
    await Outbox().flush();
    expect(backend.requests.where((r) => r.method == 'PATCH').single.url.host, 'woanders');
    backend.requests.clear();
    await ApiConfig.setBaseUrl(home);
    await Outbox().flush();
    expect(backend.requests.where((r) => r.method == 'PATCH').single.url.host, 'zuhause');
    expect(changes(), ['/shopping-list/1 purchased']);
  });

  group('wechselt die Adresse mitten im Senden:', () {
    List<String> hosts() => [for (final r in backend.requests) if (r.method == 'PATCH') r.url.host];

    /// Zurück auf dem alten Server kommt der Haken an.
    Future<void> arrivesAtHome() async {
      expect([Outbox().waiting, Outbox().elsewhere.length], [isEmpty, 1], reason: 'er wartet auf seinen Server');
      backend.requests.clear();
      await ApiConfig.setBaseUrl(home);
      await Outbox().flush();
      expect([hosts(), Outbox().waiting], [['zuhause'], isEmpty]);
    }

    test('vor dem Haken geht er nicht an den neuen', () async {
      await away(() => mark(milkItem));
      final slow = backend.slowReads['/inventory'] = Completer();
      final sending = Outbox().flush();
      await pumpEventQueue();
      await ApiConfig.setBaseUrl(elsewhere);
      slow.complete();
      await sending;
      expect(hosts(), isEmpty);
      await arrivesAtHome();
    });

    test('nach einem 404 entscheidet nicht die Liste des neuen', () async {
      await away(() => mark(milkItem));
      backend
        ..hold = Completer()
        ..answers['/shopping-list/1'] = (404, {'detail': 'Not Found'});
      final sending = Outbox().flush(), list = [...backend.shopping];
      await pumpEventQueue();
      await ApiConfig.setBaseUrl(elsewhere);
      backend
        ..shopping.clear()
        ..hold!.complete()
        ..hold = null;
      await sending;
      backend
        ..shopping.addAll(list)
        ..answers.clear();
      await arrivesAtHome();
    });

    test('zwischen zwei Haken zählt für den zweiten der Bestand des neuen', () async {
      await away(() => mark(milkItem));
      await ApiConfig.setBaseUrl(elsewhere);
      await away(() => mark(riceItem));
      await age(const Duration(hours: 5));
      await ApiConfig.setBaseUrl(home);
      backend
        ..stockUp(2, 1, null, added: serverTime(const Duration(hours: 2)))
        ..hold = Completer();
      final sending = Outbox().flush();
      await pumpEventQueue();
      await ApiConfig.setBaseUrl(elsewhere);
      backend
        ..inventory.clear()
        ..hold!.complete()
        ..hold = null;
      await sending;
      expect([for (final r in backend.requests) if (r.method == 'PATCH') '${r.url.host}${r.url.path}'],
          ['zuhause/shopping-list/1', 'woanders/shopping-list/2']);
    });
  });

  test('ändert weder den Bestand noch hält er Änderungen am Produkt auf', () async {
    backend.stockUp(1, 3, null);
    await OfflineCache.refresh();
    await away(() => mark(milkItem));
    expect(Outbox().about(1, [milk]), isEmpty);
    final stock = (await OfflineCache.readInventory())!.$1;
    expect(stockAfter(stock, Outbox().waiting).single.quantity, 3);
  });

  test('ist kein Platz auf dem Handy, bleibt der vorige Haken', () async {
    await away(() => mark(milkItem));
    backend.offline = true;
    final data = {for (final k in (await SharedPreferences.getInstance()).getKeys()) 'flutter.$k': (await SharedPreferences.getInstance()).get(k)!};
    SharedPreferencesStorePlatform.instance = FullStorage(data);
    SharedPreferences.resetStatic();
    await expectLater(mark(milkItem, 'on_list'), throwsA(isA<FoodStockApiException>()));
    expect(Outbox().marks[1]!.listStatus, 'purchased');
  });

  group('gemerkte Liste', () {
    test('ein Abruf, der vor dem Haken begann, überschreibt ihn nicht', () async {
      final slow = backend.slowReads['/shopping-list'] = Completer();
      final old = ShoppingService().getItems();
      await pumpEventQueue();
      await mark(milkItem);
      backend.shopping.first['status'] = 'needed'; // So war es, als die Anfrage ankam.
      slow.complete();
      await old;
      expect(await remembered(1), 'purchased');
    });

    test('ein Abruf, der vor dem Einlagern begann, bringt das Produkt nicht zurück', () async {
      backend.products.first['minimum_stock'] = 1;
      final slow = backend.slowReads['/shopping-list'] = Completer(), before = [...backend.shopping];
      final old = ShoppingService().getItems();
      await pumpEventQueue();
      backend.slowReads.clear();
      expect(await Outbox().book(store(milk, product: 1)), BookingResult.sent);
      await pumpEventQueue();
      backend.shopping.insert(0, before.first); // So war es, als die Anfrage ankam.
      slow.complete();
      expect(await old, hasLength(2));
      expect((await OfflineCache.readShopping())!.$1.map((i) => i.name), ['Reis']);
    });

    test('ist nach jeder Buchung frisch', () async {
      backend.products.first['minimum_stock'] = 1;
      expect(await Outbox().book(store(milk, product: 1)), BookingResult.sent);
      await pumpEventQueue();
      expect((await OfflineCache.readShopping())!.$1.map((i) => i.name), ['Reis']);
    });

    test('gilt nur für den Server, von dem sie ist', () async {
      await ApiConfig.setBaseUrl(elsewhere);
      expect(await OfflineCache.readShopping(), isNull);
    });
  });

  test('Daten aus 0.4.0 bis 0.6.0: Buchungen bleiben, die Liste fehlt nur, Uhrzeiten stimmen', () async {
    SharedPreferences.setMockInitialValues({
      'foodstock_home_url': home,
      'outbox': jsonEncode([
        {'server': home, 'created_at': '2026-12-31T14:05:00.000', 'take_id': null, 'add_id': 'alt', 'product_id': 1, //
          'barcode': milk, 'name': 'Milch', 'brand': null, 'category': null, 'quantity': 2, 'taken': false, 'rejected': false},
      ]),
    });
    await restart();
    final old = Outbox().waiting.single;
    expect((old.isMark, old.createdAt), (false, DateTime(2026, 12, 31, 14, 5)));
    expect(await OfflineCache.readShopping(), isNull);
    await away(() => mark(milkItem));
    await restart();
    expect(Outbox().waiting.first.createdAt, DateTime(2026, 12, 31, 14, 5), reason: 'auch neu gespeichert');
    await Outbox().flush();
    expect(changes(), ['/inventory 1', '/shopping-list/1 purchased']);
    expect(Outbox().waiting, isEmpty, reason: 'mit dem Einlagern ist der Einkauf von der Liste');
  });
}
