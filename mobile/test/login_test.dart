import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/core/app_theme.dart';
import 'package:foodstockmobile/main.dart';
import 'package:foodstockmobile/models/pending_booking.dart';
import 'package:foodstockmobile/services/api_config.dart';
import 'package:foodstockmobile/services/auth_service.dart';
import 'package:foodstockmobile/services/connection_check.dart';
import 'package:foodstockmobile/services/foodstock_api_client.dart';
import 'package:foodstockmobile/services/outbox.dart';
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
    AuthService.user.value = null;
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

  const toBackground = [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused];
  const toForeground = [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed];
  Future<void> lifecycle(WidgetTester t, List<AppLifecycleState> states) async {
    states.forEach(t.binding.handleAppLifecycleStateChanged);
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));
  }

  /// Bucht ein Stück Reis und lässt den Sendeversuch zu Ende laufen.
  Future<void> bookRice(String id) async {
    await Outbox().book(PendingBooking(
        server: ApiConfig.baseUrl, createdAt: DateTime.now(), addId: id, productId: 1, barcode: '96385074', //
        name: 'Reis', quantity: 1));
    await Outbox().flush();
  }

  Future<void> logIn(WidgetTester t, String name) async {
    await t.enterText(find.widgetWithText(TextFormField, 'Benutzername'), name);
    await t.enterText(find.widgetWithText(TextFormField, 'Passwort'), 'geheim');
    await tap(t, find.text('Anmelden'));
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
      expect(find.text('Adresse speichern'), findsNothing, reason: 'eingeklappt');
      await tap(t, find.text('Server'));
      await t.pump(const Duration(milliseconds: 300));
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

    testWidgets('auch „Ohne Verbindung weiter“ gilt nur für die Adresse der Anmeldung', (t) async {
      saved(token: 'alt');
      backend.offline = true;
      await start(t);
      final address = find.widgetWithText(TextFormField, 'FoodStock-Adresse');
      await t.enterText(address, 'fremd:8002');
      await tap(t, find.text('Ohne Verbindung weiter'));
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.textContaining('Unter dieser Adresse bist du nicht angemeldet.'), findsOneWidget);
      expect(ApiConfig.baseUrl, 'http://zuhause:8002');
      await t.enterText(address, 'zuhause:8002/');
      await tap(t, find.text('Ohne Verbindung weiter'));
      expect(find.byType(NavigationBar), findsOneWidget);
    });

    testWidgets('Serverwechsel mit wartender Buchung: sie wartet, bis man wieder beim alten Server ist', (t) async {
      saved();
      backend.addProduct('96385074', 'Reis');
      await start(t);
      await logIn(t, 'test');
      Future<void> settle() async {
        // Die Meldung am unteren Rand läge sonst über dem Knopf.
        for (var i = 0; i < 7; i++) {
          await t.pump(const Duration(seconds: 1));
        }
      }

      Future<void> moveTo(String address) async {
        await tap(t, find.descendant(of: find.byType(NavigationBar), matching: find.text('Optionen')));
        await settle();
        await tap(t, find.text('Server'));
        await settle();
        await t.enterText(find.widgetWithText(TextFormField, 'FoodStock-Adresse', skipOffstage: false), address);
        await tap(t, find.text('Adresse speichern', skipOffstage: false));
        expect(find.text(AuthService.otherServer), findsOneWidget);
        expect(AuthService.user.value, isNull, reason: 'die alte Rolle gilt nicht mehr');
      }

      // Der Server ist da, nimmt aber gerade keine Buchungen an.
      backend.offline = true;
      await bookRice('99999999-9999-4999-8999-999999999999');
      backend
        ..offline = false
        ..answers['/inventory'] = (503, {'detail': 'Startet noch'});
      await moveTo('fremd:8002');
      backend.answers.clear();
      backend.requests.clear();
      await logIn(t, 'oma');
      expect(find.text('Trotzdem anmelden'), findsNothing, reason: 'beim neuen Server wartet nichts');
      expect(find.text('1 Buchung für eine andere Serveradresse'), findsOneWidget);
      await settle();
      expect(backend.sent('POST', '/inventory'), isEmpty);
      expect(backend.requests.map((r) => r.url.host).toSet(), {'fremd'});

      await moveTo('zuhause:8002');
      backend.requests.clear();
      await logIn(t, 'test');
      expect(find.text('Trotzdem anmelden'), findsNothing);
      expect(backend.sent('POST', '/inventory').single.url.host, 'zuhause');
      expect(find.textContaining('andere Serveradresse'), findsNothing);
      expect(tokenSentTo(), {'zuhause'});
      expect(backend.inventory, hasLength(1));
    });

    test('die Rolle vom alten Server zählt nach einem Wechsel nicht mehr', () async {
      saved();
      await ApiConfig.setBaseUrl('http://zuhause:8002');
      final late = Completer<http.Response>();
      final api = FoodStockApiClient()
        ..setAccessToken('alt')
        ..httpClient = MockClient((_) => late.future);
      final old = AuthService().loadUser();
      await pumpEventQueue();
      await ApiConfig.setBaseUrl('http://fremd:8002');
      api.setAccessToken('neu');
      AuthService.user.value = null;
      late.complete(http.Response('{"id": 1, "username": "chef", "role": "admin", "active": true, '
          '"created_at": "2026-01-01T00:00:00"}', 200));
      await expectLater(old, throwsA(isA<FoodStockApiException>()));
      expect(AuthService.user.value, isNull);
    });

    testWidgets('ist keine Adresse gespeichert, bekommt auch die Vorgabe den Token nicht', (t) async {
      saved(token: 'alt', url: null);
      await start(t);
      expect(find.text('Anmelden'), findsOneWidget);
      expect(tokenSentTo(), isEmpty);
    });
  });

  testWidgets('Abmelden sagt, was noch wartet, und die Anmeldeseite auch', (t) async {
    saved(token: 'alt');
    backend.addProduct('96385074', 'Reis');
    await start(t);
    await tap(t, find.text('Optionen'));
    await t.scrollUntilVisible(find.text('Abmelden'), 200, scrollable: find.byType(Scrollable).hitTestable().first);
    await tap(t, find.text('Abmelden'));
    expect(find.text('Du kommst zurück zur Anmeldung.'), findsOneWidget);
    await tap(t, find.text('Abbrechen'));
    await t.pump(const Duration(seconds: 1)); // Der Dialog blendet aus.
    backend.answers['/inventory'] = (503, {'detail': 'Startet noch'});
    await bookRice('12121212-1212-4212-8212-121212121212');
    await tap(t, find.text('Abmelden'));
    const kept = '1 Buchung wartet noch auf diesem Handy. Sie bleibt erhalten.';
    expect(find.text('Du kommst zurück zur Anmeldung.\n\n$kept'), findsOneWidget);
    await tap(t, find.text('Abmelden').last);
    expect(find.text(kept), findsOneWidget);
    backend.answers.clear();
    await logIn(t, 'test');
    expect(backend.inventory, hasLength(1));
  });

  group('eigenes Passwort ändern', () {
    Future<void> openOwnPassword(WidgetTester t) async {
      saved(token: 'alt');
      await start(t);
      await tap(t, find.text('Optionen'));
      await tap(t, find.text('Benutzer'));
      await t.pumpAndSettle();
      await tap(t, find.text('test (du)'));
      await t.pumpAndSettle();
    }

    Future<void> save(WidgetTester t) async {
      await t.enterText(find.widgetWithText(TextFormField, 'Passwort'), 'zwölf Zeichen!');
      await tap(t, find.text('Speichern'));
      await t.pumpAndSettle();
    }

    testWidgets('kündigt die neue Anmeldung an, Wartendes übersteht sie', (t) async {
      backend
        ..version = '1.0.4'
        ..addProduct('96385074', 'Reis');
      await openOwnPassword(t);
      backend.offline = true;
      await bookRice('12121212-1212-4212-8212-121212121212');
      backend
        ..offline = false
        ..answers['/inventory'] = (503, {'detail': 'Startet noch'});
      expect(find.text('Beendet die Anmeldung auf allen Geräten'), findsOneWidget);
      await tap(t, find.text('Neues Passwort'));
      await t.pumpAndSettle();
      expect(find.textContaining('Danach musst du dich mit dem neuen Passwort neu anmelden'), findsOneWidget);
      expect(find.textContaining('Wartende Buchungen bleiben erhalten.'), findsOneWidget);
      await save(t);
      expect(find.text('Benutzer'), findsNothing, reason: 'die Seite verdeckt die Anmeldung nicht');
      expect(find.text('Anmelden'), findsOneWidget);
      expect(find.text('Neues Passwort gespeichert. Bitte damit neu anmelden.'), findsOneWidget);
      expect(await stored('foodstock_access_token'), isNull);

      backend.answers.clear();
      for (var i = 0; i < 7; i++) {
        await t.pump(const Duration(seconds: 1));
      }
      expect(backend.inventory, isEmpty);
      await logIn(t, 'test');
      expect(find.text('Trotzdem anmelden'), findsNothing);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(backend.inventory, hasLength(1));
    });

    testWidgets('bei Server 1.0.3 bleibt man angemeldet und liest auch nichts anderes', (t) async {
      await openOwnPassword(t);
      expect(find.text('Gilt ab der nächsten Anmeldung'), findsOneWidget);
      await tap(t, find.text('Neues Passwort'));
      await t.pumpAndSettle();
      expect(find.textContaining('neu anmelden'), findsNothing);
      await save(t);
      expect(find.text('test (du)'), findsOneWidget);
      expect(find.text('Neues Passwort für test gespeichert'), findsOneWidget);
    });

    testWidgets('kommt keine Antwort, ist offen, welches gilt', (t) async {
      await openOwnPassword(t);
      await tap(t, find.text('Neues Passwort'));
      await t.pumpAndSettle();
      backend.loseAnswerFor = '/users/1';
      await save(t);
      expect(find.textContaining('Ob das neue Passwort schon gilt, ist offen.'), findsOneWidget);
    });
  });

  testWidgets('zu viele Anmeldeversuche: die Seite sagt, wie lange es dauert', (t) async {
    saved();
    await start(t);
    const wait = 'Zu viele Anmeldeversuche. Bitte in 42 Sekunden noch einmal versuchen.';
    backend.answers['/auth/token'] = (429, {'detail': wait});
    await logIn(t, 'test');
    expect(find.text(wait), findsOneWidget);
    backend.answers.clear();
    await tap(t, find.text('Anmelden'));
    expect(find.byType(NavigationBar), findsOneWidget, reason: 'die Eingaben sind noch da');
  });

  for (final (status, body, headers, message) in [
    (422, '{"detail": "Menge darf höchstens 1000 sein"}', <String, String>{}, 'Menge darf höchstens 1000 sein'),
    (422, '{"detail": [{"loc": ["body", "quantity"], "msg": "zu groß"}]}', <String, String>{}, 'quantity: zu groß'),
    (429, '', {'retry-after': '42'}, 'Zu viele Versuche. Bitte in 42 Sekunden noch einmal versuchen.'),
    (429, '', <String, String>{}, 'Zu viele Versuche. Bitte später noch einmal versuchen.'),
  ]) {
    test('Fehlertext bei $status: $message', () async {
      FoodStockApiClient().httpClient =
          MockClient((_) async => http.Response.bytes(utf8.encode(body), status, headers: headers));
      await expectLater(FoodStockApiClient().getJson('/'),
          throwsA(isA<FoodStockApiException>().having((e) => e.message, 'Meldung', message)));
    });
  }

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

  testWidgets('eine Anmeldung aus dem Heimnetz geht auf keinem Weg an eine Adresse im Internet', (t) async {
    saved(token: 'alt');
    backend.offline = true;
    await start(t);
    backend.offline = false;
    await t.enterText(find.widgetWithText(TextFormField, 'FoodStock-Adresse'), 'foodstock.example.com');
    await tap(t, find.text('Verbindung prüfen'));
    expect(find.textContaining('Ohne https könnten andere im Internet das Passwort mitlesen.'), findsOneWidget);
    await tap(t, find.text('Ohne Verbindung weiter'));
    expect(find.byType(NavigationBar), findsNothing);
    await tap(t, find.text('Wiederverbinden'));
    expect(tokenSentTo(), {'zuhause'});

    // Der Server ist ein anderer, also braucht es das Passwort. Davor kommt die Warnung.
    await logIn(t, 'test');
    expect(find.text('Verbindung ist nicht geschützt'), findsOneWidget);
    await tap(t, find.text('Adresse ändern'));
    expect(backend.sent('POST', '/auth/token'), isEmpty);
  });

  testWidgets('auch ein neues Passwort geht nicht ohne Warnung lesbar durchs Internet', (t) async {
    saved(token: 'alt', url: 'http://foodstock.example.com');
    await start(t);
    await tap(t, find.text('Optionen'));
    await tap(t, find.text('Benutzer'));
    await t.pumpAndSettle();
    await tap(t, find.text('test (du)'));
    await t.pumpAndSettle();
    await tap(t, find.text('Neues Passwort'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextFormField, 'Passwort'), 'zwölf Zeichen!');
    await tap(t, find.text('Speichern'));
    await t.pumpAndSettle();
    expect(find.text('Verbindung ist nicht geschützt'), findsOneWidget);
    await tap(t, find.text('Abbrechen').last);
    await t.pumpAndSettle();
    expect(backend.sent('PATCH', '/users/1'), isEmpty);
    await tap(t, find.text('Speichern'));
    await t.pumpAndSettle();
    await tap(t, find.text('Trotzdem speichern'));
    await t.pumpAndSettle();
    expect(backend.sent('PATCH', '/users/1'), hasLength(1));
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
      ('Bestand', 'Reis'), ('Produkte', 'Reis'), ('Optionen', 'Angemeldet als test'), //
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

  testWidgets('App-Start ohne Verbindung: Buchungen warten sichtbar und gehen bei der Rückkehr raus', (t) async {
    saved(token: 'alt');
    await ApiConfig.setBaseUrl('http://zuhause:8002');
    backend
      ..addProduct('96385074', 'Reis')
      ..offline = true;
    for (final id in ['11111111-1111-4111-8111-111111111111', '22222222-2222-4222-8222-222222222222']) {
      await Outbox().book(PendingBooking(
          server: ApiConfig.baseUrl, createdAt: DateTime.now(), addId: id, productId: 1, barcode: '96385074', //
          name: 'Reis', quantity: 1));
    }
    SharedPreferences.resetStatic();
    Outbox.restart();
    await start(t);
    expect(find.text('Wiederverbinden'), findsOneWidget);
    await tap(t, find.text('Ohne Verbindung weiter'));
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('2 Buchungen warten'), findsOneWidget);
    expect(backend.inventory, isEmpty);

    backend.offline = false;
    await lifecycle(t, [...toBackground, ...toForeground]);
    expect(find.text('2 Buchungen warten'), findsNothing);
    expect(backend.inventory, hasLength(2));
    expect(find.descendant(of: find.widgetWithText(ListTile, 'Lebensmittel gesamt'), matching: find.text('2')),
        findsOneWidget, reason: 'Startseite zählt neu');
  });

  testWidgets('abgelaufene Anmeldung: Wartendes geht nach dem Anmelden raus', (t) async {
    saved(token: 'alt');
    await ApiConfig.setBaseUrl('http://zuhause:8002');
    backend
      ..addProduct('96385074', 'Reis')
      ..offline = true;
    await Outbox().book(PendingBooking(
        server: ApiConfig.baseUrl, createdAt: DateTime.now(), addId: '44444444-4444-4444-8444-444444444444', //
        productId: 1, barcode: '96385074', name: 'Reis', quantity: 1));
    await start(t);
    await tap(t, find.text('Ohne Verbindung weiter'));
    expect(find.text('1 Buchung wartet'), findsOneWidget);
    backend
      ..offline = false
      ..meStatus = 401;
    await tap(t, find.text('1 Buchung wartet'));
    await t.pumpAndSettle();
    await tap(t, find.text('Jetzt senden'));
    await t.pumpAndSettle();
    expect(find.text('Anmeldung abgelaufen. Bitte neu anmelden.'), findsOneWidget);
    expect(find.text('Wartende Buchungen'), findsNothing, reason: 'die Liste verdeckt die Anmeldung nicht');
    expect(backend.inventory, isEmpty);
    backend.meStatus = 200;
    await logIn(t, 'test');
    // Ohne Verbindung gestartet, deshalb ist nicht bekannt, wer gebucht hat.
    expect(find.textContaining('Gebucht von: unbekannt.'), findsOneWidget);
    await tap(t, find.text('Trotzdem anmelden'));
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(backend.inventory, hasLength(1));
    expect(find.text('1 Buchung wartet'), findsNothing);
  });

  testWidgets('App-Start mit Verbindung sendet, was noch wartet', (t) async {
    saved(token: 'alt');
    await ApiConfig.setBaseUrl('http://zuhause:8002');
    backend
      ..addProduct('96385074', 'Reis')
      ..offline = true;
    await Outbox().book(PendingBooking(
        server: ApiConfig.baseUrl, createdAt: DateTime.now(), addId: '33333333-3333-4333-8333-333333333333', //
        productId: 1, barcode: '96385074', name: 'Reis', quantity: 1));
    SharedPreferences.resetStatic();
    Outbox.restart();
    FoodStockApiClient().reachable = true;
    backend.offline = false;
    await start(t);
    expect(backend.inventory, hasLength(1));
    expect(find.textContaining('wartet'), findsNothing);
  });

  testWidgets('App-Start ohne Verbindung: die Rolle kommt nach, sobald der Server antwortet', (t) async {
    saved(token: 'alt');
    backend.offline = true;
    await start(t);
    await tap(t, find.text('Ohne Verbindung weiter'));
    Future<void> open(String tab) =>
        tap(t, find.descendant(of: find.byType(NavigationBar), matching: find.text(tab)));
    await open('Produkte');
    final menu = find.byType(PopupMenuButton<void>);
    expect(menu, findsNothing);

    // Der Server antwortet wieder, nur auf die Frage nach dem Benutzer noch nicht.
    backend
      ..offline = false
      ..meStatus = 500;
    await open('Bestand');
    await open('Produkte');
    expect(menu, findsNothing);
    backend.meStatus = 200;
    await open('Bestand');
    await open('Produkte');
    expect(menu, findsOneWidget);
    final asked = backend.sent('GET', '/auth/me').length;
    await open('Bestand');
    expect(backend.sent('GET', '/auth/me'), hasLength(asked), reason: 'einmal genügt');
  });

  testWidgets('Wartendes wird jede Minute versucht, aber nur solange die App zu sehen ist', (t) async {
    saved(token: 'alt');
    await ApiConfig.setBaseUrl('http://zuhause:8002');
    backend.addProduct('96385074', 'Reis');
    await start(t);
    var runs = 0;
    Outbox().addListener(() => runs++);
    await t.pump(const Duration(minutes: 5));
    expect(runs, 0, reason: 'leere Warteschlange, kein Timer');

    backend.offline = true;
    await bookRice('55555555-5555-4555-8555-555555555555');
    await t.pump(const Duration(milliseconds: 100));
    int tries() => backend.sent('POST', '/inventory').length;
    var before = tries();
    await t.pump(const Duration(seconds: 50));
    expect(tries(), before);
    await t.pump(const Duration(seconds: 20));
    expect(tries(), before + 1);
    await t.pump(const Duration(minutes: 1));
    expect(tries(), before + 2);

    await lifecycle(t, toBackground);
    before = tries();
    await t.pump(const Duration(minutes: 10));
    expect(tries(), before, reason: 'im Hintergrund kein Timer');
    await lifecycle(t, toForeground);
    before = tries();
    backend.offline = false;
    await t.pump(const Duration(seconds: 61));
    await t.pump(const Duration(milliseconds: 100));
    expect(tries(), before + 1);
    expect(backend.inventory, hasLength(1));
    expect(find.textContaining('wartet'), findsNothing);
    runs = 0;
    await t.pump(const Duration(minutes: 5));
    expect(runs, 0, reason: 'alles gesendet, kein Timer mehr');

    // Auf eine abgelehnte Buchung hilft Warten nicht.
    backend.answers['/inventory'] = (422, {'detail': 'Menge ungültig'});
    backend.offline = true;
    await bookRice('66666666-6666-4666-8666-666666666666');
    backend.offline = false;
    await Outbox().flush();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('1 abgelehnt'), findsOneWidget);
    runs = 0;
    await t.pump(const Duration(minutes: 5));
    expect(runs, 0);
  });

  testWidgets('anderer Benutzer am selben Server: erst fragen, unter welchem Namen gesendet wird', (t) async {
    saved(token: 'alt');
    await ApiConfig.setBaseUrl('http://zuhause:8002');
    backend.addProduct('96385074', 'Reis');
    await start(t);
    backend.offline = true;
    await bookRice('77777777-7777-4777-8777-777777777777');
    // Der Name übersteht auch einen Neustart.
    SharedPreferences.resetStatic();
    Outbox.restart();
    saved();
    FoodStockApiClient().clearAccessToken();
    backend.offline = false;
    await t.pumpWidget(const SizedBox());
    await start(t);

    await logIn(t, 'oma');
    expect(find.text('1 Buchung wartet noch'), findsOneWidget);
    expect(find.textContaining('Gebucht von: test. Nach der Anmeldung wird sie unter dem Namen „oma“'), findsOneWidget);
    await tap(t, find.text('Abbrechen'));
    expect(backend.sent('POST', '/auth/token'), isEmpty);
    expect(backend.inventory, isEmpty);
    expect(find.text('Anmelden'), findsOneWidget, reason: 'die Seite ist wieder bedienbar');

    // Eine andere Adresse geht diese Buchung nichts an.
    final address = find.byType(TextFormField).first;
    await t.enterText(address, 'http://woanders:8002');
    await logIn(t, 'oma');
    expect(find.text('1 Buchung wartet noch'), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(backend.inventory, isEmpty);
  });

  for (final (name, asks) in [('test', false), ('oma', true)]) {
    testWidgets('Anmeldung als $name nach Buchung von test: ${asks ? 'nach Zustimmung' : 'ohne Frage'}', (t) async {
      saved();
      await ApiConfig.setBaseUrl('http://zuhause:8002');
      backend.addProduct('96385074', 'Reis');
      await AuthService().login('test', 'geheim');
      backend.offline = true;
      await bookRice('88888888-8888-4888-8888-888888888888');
      await AuthService().logout();
      saved();
      backend
        ..offline = false
        ..requests.clear();
      await start(t);
      await logIn(t, name);
      expect(find.text('Trotzdem anmelden'), asks ? findsOneWidget : findsNothing);
      if (asks) {
        expect(backend.requests, isEmpty);
        await tap(t, find.text('Trotzdem anmelden'));
      }
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(backend.inventory, hasLength(1));
    });
  }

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

  test('der Token einer Anmeldung gehört dem gefragten Server, auch nach einem Wechsel mittendrin', () async {
    saved();
    await ApiConfig.setBaseUrl('http://zuhause:8002');
    backend.hold = Completer();
    final login = AuthService().login('test', 'geheim123');
    await pumpEventQueue();
    await ApiConfig.setBaseUrl('http://fremd:8002');
    backend.hold!.complete();
    await login;
    expect(AuthService().hasToken, isFalse);
    expect(AuthService.user.value, isNull);
    expect(await stored('foodstock_token_server'), 'http://zuhause:8002');
    await ApiConfig.setBaseUrl('http://zuhause:8002');
    expect(AuthService().hasToken, isTrue);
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
