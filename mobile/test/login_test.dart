import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/core/app_theme.dart';
import 'package:foodstockmobile/main.dart';
import 'package:foodstockmobile/models/pending_booking.dart';
import 'package:foodstockmobile/services/api_config.dart';
import 'package:foodstockmobile/services/connection_check.dart';
import 'package:foodstockmobile/services/foodstock_api_client.dart';
import 'package:foodstockmobile/services/outbox.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_backend.dart';

void main() {
  late FakeBackend backend;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    backend = FakeBackend();
  });

  void saved({String? token, String url = 'http://zuhause:8002'}) => FlutterSecureStorage.setMockInitialValues({
        'foodstock_home_url': url,
        'foodstock_access_token': ?token,
      });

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

  testWidgets('alle Tabs lassen sich öffnen', (t) async {
    saved(token: 'alt');
    backend
      ..addProduct('96385074', 'Reis')
      ..stockUp(1, 2, '2031-05-01', location: 1);
    await start(t);
    for (final (tab, expected) in [
      ('Bestand', 'Reis'), ('Ablauf', 'Bald ablaufend'), ('Einkauf', 'Einkaufsliste'), //
      ('Produkte', 'Reis'), ('Optionen', 'Angemeldet als test'),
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
    for (final s in [
      AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused, //
      AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('2 Buchungen warten'), findsNothing);
    expect(backend.inventory, hasLength(2));
    expect(find.text('2'), findsOneWidget, reason: 'Startseite zählt neu');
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
    await t.enterText(find.widgetWithText(TextFormField, 'Benutzername'), 'test');
    await t.enterText(find.widgetWithText(TextFormField, 'Passwort'), 'geheim');
    await tap(t, find.text('Anmelden'));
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
}
