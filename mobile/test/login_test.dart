import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/core/app_theme.dart';
import 'package:foodstockmobile/main.dart';
import 'package:foodstockmobile/services/api_config.dart';
import 'package:foodstockmobile/services/auth_service.dart';
import 'package:foodstockmobile/services/connection_check.dart';
import 'package:foodstockmobile/services/foodstock_api_client.dart';
import 'package:foodstockmobile/services/secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_backend.dart';

void main() {
  late FakeBackend backend;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    backend = FakeBackend();
  });

  void saved({String? token, String? url = 'http://zuhause:8002', String? server}) =>
      FlutterSecureStorage.setMockInitialValues({
        'foodstock_home_url': ?url,
        'foodstock_access_token': ?token,
        'foodstock_token_server': ?server,
      });

  Future<String?> stored(String key) => const FlutterSecureStorage().read(key: key);

  /// An welche Rechner ein Token ging.
  Set<String> tokenSentTo() => {
        for (final r in backend.requests)
          if (r.headers.keys.any((k) => k.toLowerCase() == 'authorization')) r.url.host,
      };

  Future<void> start(WidgetTester t) async {
    await t.pumpWidget(const FoodStockApp());
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.tap(f);
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));
  }

  testWidgets('gespeicherte Adresse wird beim Start benutzt', (t) async {
    saved(token: 'alt');
    await start(t);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(backend.requests.map((r) => r.url.host).toSet(), {'zuhause'});
  });

  testWidgets('Wiederverbinden hat „Verbindung prüfen“ und behält die Anmeldung', (t) async {
    saved(token: 'alt');
    backend.offline = true;
    await start(t);
    expect(find.text('Wiederverbinden'), findsOneWidget);
    await tap(t, find.text('Verbindung prüfen'));
    expect(find.textContaining('Server nicht erreichbar'), findsOneWidget);
    backend.offline = false;
    await tap(t, find.text('Verbindung prüfen'));
    expect(find.textContaining('gespeicherte Anmeldung ist gültig'), findsOneWidget);
    expect(find.textContaining('Server nicht erreichbar'), findsNothing);
    await tap(t, find.text('Wiederverbinden'));
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(await const FlutterSecureStorage().read(key: 'foodstock_access_token'), 'alt');
  });

  testWidgets('Serverfehler verwirft die Anmeldung nicht, 401 schon', (t) async {
    saved(token: 'alt');
    backend.meStatus = 500;
    await start(t);
    expect(find.text('Wiederverbinden'), findsOneWidget);
    backend.meStatus = 401;
    await tap(t, find.text('Wiederverbinden'));
    expect(find.text('Anmeldung abgelaufen. Bitte neu anmelden.'), findsOneWidget);
    expect(find.text('Anmelden'), findsOneWidget);
    expect(await const FlutterSecureStorage().read(key: 'foodstock_access_token'), isNull);
  });

  testWidgets('Anmelden speichert Adresse und Token', (t) async {
    saved();
    await start(t);
    await t.enterText(find.widgetWithText(TextFormField, 'FoodStock-Adresse'), '10.0.0.5:8002/');
    await t.enterText(find.widgetWithText(TextFormField, 'Benutzername'), 'test');
    await t.enterText(find.widgetWithText(TextFormField, 'Passwort'), 'geheim');
    await tap(t, find.text('Anmelden'));
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(await const FlutterSecureStorage().read(key: 'foodstock_home_url'), 'http://10.0.0.5:8002');
    expect(await const FlutterSecureStorage().read(key: 'foodstock_access_token'), 'token-1');
  });

  testWidgets('läuft die Anmeldung während der Nutzung ab, erscheint der Login', (t) async {
    saved(token: 'alt');
    await start(t);
    backend.meStatus = 401;
    await tap(t, find.text('Bestand'));
    expect(find.text('Anmeldung abgelaufen. Bitte neu anmelden.'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(await const FlutterSecureStorage().read(key: 'foodstock_access_token'), isNull);
  });

  group('die Anmeldung gilt nur bei dem Server, der sie ausgestellt hat', () {
    testWidgets('nach dem Update bleibt man angemeldet, der Token gehört zur gespeicherten Adresse', (t) async {
      saved(token: 'alt');
      await start(t);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(await stored('foodstock_token_server'), 'http://zuhause:8002');
    });

    testWidgets('neue Adresse in den Einstellungen führt zur Anmeldung', (t) async {
      saved(token: 'alt');
      await start(t);
      await tap(t, find.text('Optionen'));
      await tap(t, find.text('Adresse speichern'));
      expect(find.byType(NavigationBar), findsOneWidget, reason: 'dieselbe Adresse ändert nichts');
      // Die Meldung am unteren Rand läge sonst über dem Anmelde-Knopf.
      for (var i = 0; i < 7; i++) {
        await t.pump(const Duration(seconds: 1));
      }

      await t.ensureVisible(find.widgetWithText(TextFormField, 'FoodStock-Adresse', skipOffstage: false));
      await t.pump();
      await t.enterText(find.widgetWithText(TextFormField, 'FoodStock-Adresse'), 'fremd:8002');
      await tap(t, find.text('Adresse speichern'));
      expect(find.text('Anmelden'), findsOneWidget);
      expect(find.text(AuthService.otherServer), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'http://fremd:8002'), findsOneWidget);
      expect(tokenSentTo(), {'zuhause'});
      expect(await stored('foodstock_access_token'), isNull);

      await t.enterText(find.widgetWithText(TextFormField, 'Benutzername'), 'test');
      await t.enterText(find.widgetWithText(TextFormField, 'Passwort'), 'geheim');
      await tap(t, find.text('Anmelden'));
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(await stored('foodstock_token_server'), 'http://fremd:8002');
    });

    testWidgets('andere Adresse beim Wiederverbinden: anmelden statt den Token hinzuschicken', (t) async {
      saved(token: 'alt');
      backend.offline = true;
      await start(t);
      backend.offline = false;
      await t.enterText(find.widgetWithText(TextFormField, 'FoodStock-Adresse'), 'fremd:8002');
      await tap(t, find.text('Wiederverbinden'));
      expect(find.text(AuthService.otherServer), findsOneWidget);
      expect(find.text('Passwort'), findsOneWidget);
      expect(tokenSentTo(), {'zuhause'});

      // Auch nach einem Neustart der App nicht.
      await t.pumpWidget(const SizedBox());
      FoodStockApiClient().clearAccessToken();
      await start(t);
      expect(find.text('Anmelden'), findsOneWidget);
      expect(tokenSentTo(), {'zuhause'});
    });

    testWidgets('ist keine Adresse gespeichert, bekommt auch die Vorgabe den Token nicht', (t) async {
      saved(token: 'alt', url: null);
      await start(t);
      expect(find.text('Anmelden'), findsOneWidget);
      expect(tokenSentTo(), isEmpty);
    });
  });

  test('ungeschützt sind nur öffentliche Adressen ohne https', () {
    for (final url in [
      '10.0.0.5:8002', '172.16.0.1', '172.31.255.255', '192.168.1.10:8000', 'http://192.168.1.10', '100.64.0.1', //
      '100.127.1.1', '127.0.0.1', 'localhost:8002', 'homeassistant', 'http://[fd12:3456::1]:8002', '[::1]', //
      'homeassistant.local:8002', 'server.lan', 'ha.home', 'nas.fritz.box', 'fritz.box', 'HA.Local', 'ha.local.', //
      '169.254.10.20', '[fe80::1]:8002', '[febf::1]', 'homeassistant.home.arpa', 'nas.internal', 'server.localdomain', //
      'speedport.ip', 'ha.speedport.ip', 'server.tail1234.ts.net:8002', '0xyz.local', //
      'https://foodstock.example.com', 'https://8.8.8.8', '',
    ]) {
      expect(ApiConfig.isUnprotected(url), isFalse, reason: url);
    }
    for (final url in [
      'foodstock.example.com', 'http://foodstock.example.com:8002', '8.8.8.8:8002', '172.15.0.1', '172.32.0.1', //
      '192.169.1.1', '100.63.0.1', '100.128.0.1', '11.0.0.1', 'http://[2001:db8::1]:8002', '10.0.0.5.example.com', //
      'local.example.com', 'meinlan.de', '169.253.1.1', '[fec0::1]', 'meints.net', 'ts.net.example.com', //
      'internal.example.com', 'xspeedport.ip', 'home.arpa.de', //
      // Andere Schreibweisen einer IP-Adresse, zum Teil sogar einer privaten
      '3232235786', '0x5db8d822', '0X5DB8D822', '0x5d.0xb8.0xd8.0x22', '93.12114978', '010.0.0.1', '192.168.266',
    ]) {
      expect(ApiConfig.isUnprotected(url), isTrue, reason: url);
    }
  });

  testWidgets('vor dem Anmelden ohne Verschlüsselung übers Internet wird gewarnt', (t) async {
    saved();
    await start(t);
    Future<void> login(String url) async {
      await t.enterText(find.widgetWithText(TextFormField, 'FoodStock-Adresse'), url);
      await t.enterText(find.widgetWithText(TextFormField, 'Benutzername'), 'test');
      await t.enterText(find.widgetWithText(TextFormField, 'Passwort'), 'geheim');
      await tap(t, find.text('Anmelden'));
    }

    await login('foodstock.example.com');
    expect(find.text('Verbindung ist nicht geschützt'), findsOneWidget);
    expect(find.textContaining('http://foodstock.example.com'), findsOneWidget);
    await tap(t, find.text('Adresse ändern'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Verbindung ist nicht geschützt'), findsNothing);
    expect(backend.requests, isEmpty, reason: 'das Passwort ist noch nicht unterwegs');
    expect(await stored('foodstock_home_url'), 'http://zuhause:8002');

    // Verboten ist es nicht.
    await tap(t, find.text('Anmelden'));
    await tap(t, find.text('Trotzdem anmelden'));
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(await stored('foodstock_home_url'), 'http://foodstock.example.com');
  });

  testWidgets('mit https oder im Heimnetz gibt es keine Warnung', (t) async {
    for (final url in ['https://foodstock.example.com', '192.168.1.10:8002']) {
      saved();
      backend = FakeBackend();
      await t.pumpWidget(const SizedBox());
      await start(t);
      await t.enterText(find.widgetWithText(TextFormField, 'FoodStock-Adresse'), url);
      await t.enterText(find.widgetWithText(TextFormField, 'Benutzername'), 'test');
      await t.enterText(find.widgetWithText(TextFormField, 'Passwort'), 'geheim');
      await tap(t, find.text('Anmelden'));
      expect(find.byType(NavigationBar), findsOneWidget, reason: url);
    }
  });

  test('Adresse und Token liegen im selben, verschlüsselten Speicher', () {
    // Liest nur einer der beiden unverschlüsselt, verschiebt das Plugin beim
    // nächsten Token-Zugriff auch die Adresse, und sie ist dort nicht mehr zu finden.
    expect(secureStorage.aOptions.params['encryptedSharedPreferences'], 'true');
    final own = [
      for (final file in Directory('lib').listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.dart') && file.readAsStringSync().contains('FlutterSecureStorage(')) file.path,
    ];
    expect(own, ['lib/services/secure_storage.dart']);
  });

  test('Android sichert weder Adresse noch Anmeldung', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('android:allowBackup="false"'));
    expect(manifest, contains('android:dataExtractionRules="@xml/data_extraction_rules"'));
    final rules = File('android/app/src/main/res/xml/data_extraction_rules.xml').readAsStringSync();
    for (final part in ['cloud-backup', 'device-transfer']) {
      final body = rules.split('<$part>')[1].split('</$part>')[0];
      for (final domain in ['root', 'file', 'database', 'sharedpref', 'external']) {
        expect(body, contains('<exclude domain="$domain" path="."/>'), reason: part);
      }
      expect(body, isNot(contains('<include')));
    }
  });

  testWidgets('alle Tabs lassen sich öffnen', (t) async {
    saved(token: 'alt');
    backend
      ..addProduct('96385074', 'Reis')
      ..stockUp(1, 2, '2031-05-01', location: 1);
    await start(t);
    for (final (tab, expected) in [
      ('Bestand', 'Reis'), ('Ablauf', 'Bald ablaufend'), ('Einkauf', 'Einkaufsliste'), //
      ('Produkte', 'Reis'), ('Optionen', 'Keller'),
    ]) {
      await tap(t, find.descendant(of: find.byType(NavigationBar), matching: find.text(tab)));
      expect(find.text(expected), findsWidgets, reason: tab);
    }
  });

  testWidgets('Dunkelmodus ist ganz schwarz und bleibt gespeichert', (t) async {
    addTearDown(() => AppTheme.mode.value = ThemeMode.system);
    saved(token: 'alt');
    await start(t);
    await tap(t, find.text('Optionen'));
    await t.scrollUntilVisible(find.text('Dunkel'), 200, scrollable: find.byType(Scrollable).hitTestable().first);
    await tap(t, find.text('Dunkel'));
    await t.pump(const Duration(milliseconds: 500));
    final theme = Theme.of(t.element(find.text('Darstellung')));
    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, Colors.black);
    AppTheme.mode.value = ThemeMode.system;
    await AppTheme.load();
    expect(AppTheme.mode.value, ThemeMode.dark);
  });

  test('der Token geht nicht an eine andere, nur geprüfte Adresse', () async {
    saved(token: 'alt');
    await ApiConfig.setBaseUrl('http://zuhause:8002');
    backend.requests.clear();
    FoodStockApiClient().setAccessToken('geheim');
    final report = await checkConnection('http://fremd:8002');
    expect(report.ok, isTrue);
    expect(backend.requests, hasLength(1));
    expect(backend.requests.single.headers.keys.map((k) => k.toLowerCase()), isNot(contains('authorization')));
  });

  test('eine wiederholte Anfrage an den alten Server bekommt den neuen Token nicht', () async {
    saved();
    await ApiConfig.setBaseUrl('http://zuhause:8002');
    var loggedOut = false;
    final sent = <(String, String?)>[];
    final api = FoodStockApiClient()
      ..setAccessToken('alt')
      ..onUnauthorized = () => loggedOut = true;
    addTearDown(() => api.onUnauthorized = null);
    api.httpClient = MockClient((request) async {
      sent.add((request.url.host, request.headers['Authorization']));
      if (sent.length > 1) return http.Response('{}', 401);
      // Währenddessen meldet sich der Nutzer bei einem anderen Server an.
      await ApiConfig.setBaseUrl('http://fremd:8002');
      api.setAccessToken('neu');
      throw http.ClientException('Verbindung verloren');
    });
    await expectLater(api.getJson('/products'), throwsA(isA<FoodStockApiException>()));
    expect(sent, [('zuhause', 'Bearer alt'), ('zuhause', null)]);
    expect(loggedOut, isFalse, reason: 'das 401 gilt nicht der neuen Anmeldung');
  });
}
