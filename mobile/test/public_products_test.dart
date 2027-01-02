import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

// ignore: depend_on_referenced_packages
import 'package:fake_async/fake_async.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/core/app_language.dart';
import 'package:foodstockmobile/core/app_version.dart';
import 'package:foodstockmobile/services/api_config.dart';
import 'package:foodstockmobile/services/foodstock_api_client.dart';
import 'package:foodstockmobile/services/public_products.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_backend.dart';

/// Schickt alles an einen Anschluss auf diesem Rechner, über eine echte Verbindung.
class _ToPort extends http.BaseClient {
  _ToPort(this.port);
  final int port;
  final _inner = IOClient(HttpClient());
  @override
  Future<http.StreamedResponse> send(http.BaseRequest r) => _inner.send(
      http.Request(r.method, r.url.replace(scheme: 'http', host: '127.0.0.1', port: port))..headers.addAll(r.headers));
}

/// Die App fragt Open Food Facts selbst. In Tests antwortet immer eine Attrappe.
void main() {
  const tea = '4002221050136';
  late FakeBackend backend;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    await ApiConfig.setBaseUrl('http://zuhause:8002');
    backend = FakeBackend()
      ..offline = true
      ..internet = true;
  });

  test('übernimmt Name, Marke, Kategorie, Packungsgröße und Bildadresse', () async {
    backend.world[tea] = {
      'product_name': '  Ostfriesen\n Tee ', 'brands': 'Nordwind,Teehaus', 'categories': 'Getränke,Tees', //
      'quantity': '6 x 20 Stück', 'image_url': 'https://images.openfoodfacts.org/images/products/1.jpg',
    };
    final found = (await PublicProducts.find(tea))!;
    expect((found.id, found.barcode, found.name, found.manufacturer, found.category, found.packageSize),
        (null, tea, 'Ostfriesen Tee', 'Nordwind,Teehaus', 'Getränke,Tees', 120));
    expect(found.remoteImageUrl, 'https://images.openfoodfacts.org/images/products/1.jpg');
  });

  test('die Anfrage enthält nur den Barcode, dazu Name und Version der App', () async {
    FoodStockApiClient().setAccessToken('geheim');
    AppLanguage.current.value = const Locale('ko');
    addTearDown(() => AppLanguage.current.value = const Locale('de'));
    await PublicProducts.find(tea);
    final r = backend.requests.single;
    expect((r.method, r.url.scheme, r.url.host, r.url.path), ('GET', 'https', 'world.openfoodfacts.org', '/api/v2/product/$tea.json'));
    expect(r.url.queryParameters, {'fields': 'product_name,brands,categories,image_url,quantity'});
    expect(r.headers, {'User-Agent': 'FoodStock/${appVersion.split('+').first}', 'Accept-Encoding': 'identity'});
    expect((r.body, r.followRedirects), ('', false));
  });

  test('so kommt die Anfrage auch an: nichts Gepacktes, keine weiteren Angaben', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0), headers = <String, List<String>>{};
    addTearDown(() => server.close(force: true));
    server.listen((r) {
      r.headers.forEach((name, values) => headers[name] = values);
      r.response
        ..write(jsonEncode({'status': 1, 'product': {'product_name': 'Tee'}}))
        ..close();
    });
    FoodStockApiClient()
      ..httpClient = _ToPort(server.port)
      ..setAccessToken('geheim');
    expect((await PublicProducts.find(tea))!.name, 'Tee');
    headers.removeWhere((name, _) => name == 'host' || name == 'content-length');
    expect(headers, {
      'user-agent': ['FoodStock/${appVersion.split('+').first}'],
      'accept-encoding': ['identity'],
    });
  });

  test('zu lange und kaputte Texte werden gekürzt und gesäubert', () async {
    const image = 'https://images.openfoodfacts.org/images/products/';
    backend.world[tea] = {
      'product_name': 'Gr\u0000ün \u0007 ${'Tee ' * 20000}', 'brands': '${'N' * 254}\u{1F36F}', //
      'categories': ', ' * 500, 'image_url': '$image${'1' * 4000}.jpg', 'quantity': '12 Stück',
    };
    final found = (await PublicProducts.find(tea))!;
    expect(found.name, allOf(startsWith('Gr ün Tee Tee'), hasLength(lessThanOrEqualTo(255))));
    expect((found.manufacturer, found.packageSize), ('N' * 254, 12));
    expect(found.remoteImageUrl, hasLength(2000));
  });

  test('kennt es den Barcode nicht, ist das keine fehlende Verbindung', () async {
    expect(await PublicProducts.find(tea), isNull);
    expect(await PublicProducts.find(tea), isNull);
    expect(backend.askedWorld, hasLength(1), reason: 'die letzte Antwort gilt weiter');
    backend.world['96385074'] = {'product_name': ' ', 'brands': null};
    expect(await PublicProducts.find('96385074'), isNull, reason: 'ein Eintrag ohne Namen hilft nicht');
  });

  test('fragt nur nach gültigen Barcodes', () async {
    for (final code in ['4002221050137', '12345', 'abcdefgh', '40022210501 6', '../../login', '', '123456789012345']) {
      await expectLater(PublicProducts.find(code), throwsFormatException, reason: code);
    }
    expect(backend.requests, isEmpty);
    for (final code in ['96385074', '036000291452', tea, '10012345678902']) {
      expect(PublicProducts.isBarcode(code), isTrue, reason: code);
    }
  });

  group('zählt als keine Antwort:', () {
    final odd = {
      'die Anmeldeseite eines fremden WLANs': http.Response('<html>Willkommen im Hotel</html>', 200),
      'dieselbe als JSON': http.Response('{"login": "bitte"}', 200),
      'eine Liste': http.Response('[1]', 200),
      'eine Weiterleitung': http.Response('', 302, headers: {'location': 'https://hotel.example/login'}),
      'eine Weiterleitung auf denselben Rechner': http.Response('', 301, headers: {'location': '/api/v2/product/1.json'}),
      'ein Fehler dort': http.Response('{"status": 1, "product": {"product_name": "x"}}', 503),
      'zu viele Anfragen': http.Response('', 429),
      'eine zu große Antwort': http.Response('{"status": 1, "product": {"product_name": "${'x' * PublicProducts.maxBytes}"}}', 200),
      'ein fremdes 404': http.Response('Not Found', 404),
    };
    for (final MapEntry(key: name, value: answer) in odd.entries) {
      test(name, () async {
        backend.worldAnswer = answer;
        await expectLater(PublicProducts.find(tea), throwsA(anything));
        expect(backend.requests, hasLength(1), reason: 'der Weiterleitung folgt die App nicht');
        // Der nächste Versuch fragt neu.
        backend
          ..worldAnswer = null
          ..world[tea] = {'product_name': 'Tee'};
        expect((await PublicProducts.find(tea))!.name, 'Tee');
      });
    }

    test('keine Verbindung', () async {
      backend.internet = false;
      await expectLater(PublicProducts.find(tea), throwsA(isA<http.ClientException>()));
    });
  });

  test('nimmt nur Texte und nur Bilder von Open Food Facts', () async {
    backend.world[tea] = {
      'product_name': 'Tee', 'brands': ['a'], 'categories': 7, 'quantity': {'x': 1}, //
      'image_url': 'https://images.openfoodfacts.org.evil.example/1.jpg',
    };
    final found = (await PublicProducts.find(tea))!;
    expect((found.manufacturer, found.category, found.packageSize, found.remoteImageUrl), (null, null, null, null));
  });

  for (final slow in ['gar nicht', 'tröpfelnd']) {
    test('antwortet es $slow, ist nach dem Zeitlimit Schluss', () {
      Object? error;
      fakeAsync((async) {
        FoodStockApiClient().httpClient = MockClient.streaming((_, _) async {
          if (slow == 'gar nicht') await Completer<void>().future;
          return http.StreamedResponse(Stream.periodic(const Duration(seconds: 1), (_) => utf8.encode(' ')), 200);
        });
        PublicProducts.find(tea).then<void>((_) {}, onError: (Object e) => error = e);
        async.elapse(PublicProducts.timeout - const Duration(seconds: 2));
        expect(error, isNull);
        async.elapse(const Duration(seconds: 3));
      });
      expect(error, isA<TimeoutException>());
    });
  }
}
