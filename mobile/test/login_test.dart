import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/core/app_theme.dart';
import 'package:foodstockmobile/main.dart';
import 'package:foodstockmobile/services/api_config.dart';
import 'package:foodstockmobile/services/connection_check.dart';
import 'package:foodstockmobile/services/foodstock_api_client.dart';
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
