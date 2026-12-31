@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/models/pending_booking.dart';
import 'package:foodstockmobile/services/api_config.dart';
import 'package:foodstockmobile/services/foodstock_api_client.dart';
import 'package:foodstockmobile/services/inventory_service.dart';
import 'package:foodstockmobile/services/outbox.dart';
import 'package:foodstockmobile/services/product_service.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// Die Warteschlange gegen ein echtes, lokales Backend. Gleiche Variablen und
/// Regeln wie in `backend_contract_test.dart`.
void main() {
  final url = Platform.environment['FOODSTOCK_TEST_URL'];

  test('Warteschlange bucht beim echten Backend genau einmal', () async {
    expect(Uri.parse(url!).host, anyOf('127.0.0.1', 'localhost'));
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    await ApiConfig.setBaseUrl(url);
    final api = FoodStockApiClient(), wire = _BadWire();
    api.httpClient = wire;
    final login = await api.login(
        Platform.environment['FOODSTOCK_TEST_USER']!, Platform.environment['FOODSTOCK_TEST_PASSWORD']!);
    api.setAccessToken((login as Map)['access_token'] as String);

    final id = const Uuid().v4;
    final barcode = DateTime.now().millisecondsSinceEpoch.toString().substring(0, 13);
    final late = DateTime(2031, 8, 1), soon = DateTime(2031, 1, 1);
    PendingBooking booking({String? take, String? add, int quantity = 1, DateTime? until}) => PendingBooking(
        server: ApiConfig.baseUrl, createdAt: DateTime.now(), takeId: take, addId: add, barcode: barcode, //
        name: 'Wartetee', brand: 'Hof', quantity: quantity, expirationDate: until);

    // Jede Antwort geht einmal verloren, und jedes Mal startet die App neu.
    wire.offline = true;
    for (final b in [
      booking(add: id(), quantity: 3, until: late),
      booking(take: id()),
      booking(take: id(), add: id(), until: soon), // geöffnet
    ]) {
      expect(await Outbox().book(b), BookingResult.queued);
    }
    await Outbox().flush();
    wire
      ..offline = false
      ..loseFirst = true;
    var starts = 0;
    do {
      SharedPreferences.resetStatic();
      Outbox.restart();
      await Outbox().flush();
    } while (Outbox().waiting.isNotEmpty && ++starts < 20);
    wire.loseFirst = false;
    expect(Outbox().waiting, isEmpty);
    expect(starts, 5, reason: 'Produkt, Einlagern, Auslagern, Entnahme und Rückbuchung gingen je einmal verloren');

    final product = (await ProductService().getProducts()).singleWhere((p) => p.barcode == barcode);
    expect((product.name, product.manufacturer, product.stock), ('Wartetee', 'Hof', 2));
    final stock = await InventoryService().getInventoryForProduct(product.id);
    expect(stock.map((e) => (e.quantity, e.expirationDate)), [(1, soon), (1, late)]);

    // Auf ein entferntes Produkt wird erst nach dem Zurückholen eingelagert, auslagern geht immer.
    await ProductService().remove(product.id);
    await expectLater(Outbox().book(booking(add: id())),
        throwsA(isA<FoodStockApiException>().having((e) => e.message, 'Meldung', contains('wurde entfernt'))));
    expect(await Outbox().book(booking(take: id())), BookingResult.sent);
    await ProductService().restore(product.id, product.name);
    expect(await Outbox().book(booking(add: id())), BookingResult.sent);
    expect((await ProductService().getProduct(product.id)).stock, 2);

    // Ablehnung durch das echte Backend: Produktnummer gibt es nicht.
    wire.offline = true;
    final wrong = PendingBooking(
        server: ApiConfig.baseUrl, createdAt: DateTime.now(), addId: id(), productId: 999999, name: 'Weg', quantity: 1);
    await Outbox().book(wrong);
    await Outbox().flush();
    wire.offline = false;
    await Outbox().flush();
    expect((wrong.rejected, wrong.error), (true, 'Produkt nicht gefunden'));
  }, skip: url == null ? 'FOODSTOCK_TEST_URL nicht gesetzt' : false);
}

/// Echte Verbindung, die wegbleiben oder zu jeder Buchung die erste Antwort
/// verschlucken kann.
class _BadWire extends http.BaseClient {
  final _inner = http.Client();
  final _lost = <String>{};
  bool offline = false, loseFirst = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (offline) throw http.ClientException('offline');
    final response = await _inner.send(request);
    if (loseFirst &&
        request is http.Request &&
        request.method == 'POST' &&
        _lost.add(request.url.path + request.body)) {
      await response.stream.drain<void>();
      throw http.ClientException('Antwort verloren');
    }
    return response;
  }
}
