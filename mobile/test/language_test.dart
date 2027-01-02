import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/core/app_language.dart';
import 'package:foodstockmobile/main.dart';
import 'package:foodstockmobile/models/inventory_entry.dart';
import 'package:foodstockmobile/models/pending_booking.dart';
import 'package:foodstockmobile/models/product.dart';
import 'package:foodstockmobile/services/api_config.dart';
import 'package:foodstockmobile/services/auth_service.dart';
import 'package:foodstockmobile/services/connection_check.dart';
import 'package:foodstockmobile/services/foodstock_api_client.dart';
import 'package:foodstockmobile/services/offline_cache.dart';
import 'package:foodstockmobile/services/outbox.dart';
import 'package:foodstockmobile/services/product_images.dart';
import 'package:foodstockmobile/services/product_service.dart';
import 'package:foodstockmobile/services/public_images.dart';
import 'package:foodstockmobile/services/server_version.dart';
import 'package:foodstockmobile/ui/history_page.dart';
import 'package:foodstockmobile/ui/maintenance_form_page.dart';
import 'package:foodstockmobile/ui/outbox_page.dart';
import 'package:foodstockmobile/ui/widgets/correct_stock_dialog.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_backend.dart';

void main() {
  const home = 'http://zuhause:8002', milk = '4006381333931';
  late FakeBackend backend;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'de'});
    FlutterSecureStorage.setMockInitialValues({});
    await ApiConfig.setBaseUrl(home);
    backend = FakeBackend()..version = '1.0.7';
    AuthService.user.value = null;
    await AppLanguage.load();
  });
  tearDown(() {
    AppLanguage.chosen.value = 'de';
    AppLanguage.apply();
  });

  /// Als würde die App neu gestartet: Nur was gespeichert ist, zählt.
  Future<void> restart() async {
    AppLanguage.chosen.value = null;
    AppLanguage.apply();
    await AppLanguage.load();
  }

  Future<void> wait(WidgetTester t) async {
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await wait(t);
    await t.tap(f);
    await wait(t);
  }

  void phone(WidgetTester t, List<String> languages) {
    t.platformDispatcher.localesTestValue = [for (final l in languages) Locale(l)];
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
  }

  group('Welche Sprache gilt', () {
    testWidgets('ohne Auswahl die des Handys, sonst Englisch', (t) async {
      await AppLanguage.save(null);
      for (final (languages, expected) in [
        (['de'], 'de'), (['fr'], 'fr'), (['ko', 'en'], 'ko'), //
        (['pl'], 'en'), (['pl', 'it', 'de'], 'it'), (<String>[], 'en'),
      ]) {
        phone(t, languages);
        await restart();
        expect(l10n.localeName, expected, reason: '$languages');
      }
    });

    testWidgets('mit Land und Schrift zählt nur die Sprache', (t) async {
      t.platformDispatcher.localesTestValue = [
        const Locale.fromSubtags(languageCode: 'de', scriptCode: 'Latn', countryCode: 'AT'),
      ];
      addTearDown(t.platformDispatcher.clearLocalesTestValue);
      await AppLanguage.save(null);
      await restart();
      expect(l10n.localeName, 'de');
    });

    testWidgets('eine Auswahl gilt vor der des Handys und übersteht den Neustart', (t) async {
      phone(t, ['de']);
      await AppLanguage.save('en');
      await restart();
      expect((l10n.localeName, AppLanguage.chosen.value), ('en', 'en'));
      await AppLanguage.save(null);
      await restart();
      expect((l10n.localeName, AppLanguage.chosen.value), ('de', null));
    });

    testWidgets('eine unbekannte gespeicherte Sprache zählt wie keine', (t) async {
      phone(t, ['de']);
      SharedPreferences.setMockInitialValues({'language': 'xx'});
      await restart();
      expect((l10n.localeName, AppLanguage.chosen.value), ('de', null));
    });
  });

  group('Umschalten', () {
    Future<void> start(WidgetTester t, {bool loggedIn = false}) async {
      FlutterSecureStorage.setMockInitialValues(
          {'foodstock_home_url': home, if (loggedIn) 'foodstock_access_token': 'alt'});
      await t.pumpWidget(const FoodStockApp());
      await wait(t);
    }

    testWidgets('auf der Anmeldeseite sofort, Eingaben bleiben stehen', (t) async {
      await start(t);
      await t.enterText(find.widgetWithText(TextFormField, 'Benutzername'), 'anna');
      await tap(t, find.text('Anmelden'));
      expect(find.text('Bitte Passwort eingeben'), findsOneWidget);
      expect(find.text('FoodStock-Adresse'), findsOneWidget);

      await tap(t, find.text('🇩🇪 Deutsch'));
      await tap(t, find.text('🇬🇧 English').last);
      expect(find.widgetWithText(TextFormField, 'Username'), findsOneWidget);
      expect(find.text('anna'), findsOneWidget);
      expect(find.text('FoodStock address'), findsOneWidget);
      expect(find.text('Log in'), findsOneWidget);
      expect(find.text('Anmelden'), findsNothing);
      expect((await SharedPreferences.getInstance()).getString('language'), 'en');

      await tap(t, find.text('Log in'));
      expect(find.text('Please enter a password'), findsOneWidget);
      expect(backend.requests, isEmpty);
    });

    testWidgets('auch eine Meldung, die schon auf der Anmeldeseite steht', (t) async {
      backend.meStatus = 401;
      await start(t, loggedIn: true);
      expect(find.textContaining('Anmeldung abgelaufen'), findsOneWidget);
      await tap(t, find.text('🇩🇪 Deutsch'));
      await tap(t, find.text('🇬🇧 English').last);
      expect(find.textContaining('Your login has expired'), findsOneWidget);
      expect(find.textContaining('abgelaufen'), findsNothing);
    });

    testWidgets('in den Einstellungen, alle Seiten wechseln mit', (t) async {
      backend
        ..addProduct(milk, 'Milch')
        ..stockUp(1, 3, '2031-05-01');
      await start(t, loggedIn: true);
      await tap(t, find.descendant(of: find.byType(NavigationBar), matching: find.text('Bestand')));
      expect(find.textContaining('3 Stück'), findsWidgets);
      await tap(t, find.text('Optionen'));
      await tap(t, find.text('Sprache'));
      await tap(t, find.text('🇬🇧 English').last);

      List<String> tabs() => [
            for (final d in t.widgetList<NavigationDestination>(find.byType(NavigationDestination))) d.label,
          ];
      expect(tabs(), ['Home', 'Scan', 'Stock', 'Options']);
      expect(find.text('Language'), findsOneWidget);
      expect(find.text('Appearance'), findsOneWidget);
      await tap(t, find.descendant(of: find.byType(NavigationBar), matching: find.text('Stock')));
      expect(find.textContaining('3 pcs'), findsWidgets);
      expect(find.textContaining('Stück'), findsNothing);
      await tap(t, find.text('Home'));
      expect(find.text('All food'), findsOneWidget);
      expect(find.text('Lebensmittel gesamt'), findsNothing);
      // Flutters eigene Texte wechseln mit, und die Woche beginnt wie in Europa am Montag.
      final context = t.element(find.byType(NavigationBar));
      expect(Localizations.localeOf(context), const Locale('en', 'GB'));
      expect(MaterialLocalizations.of(context).firstDayOfWeekIndex, 1);
    });

    testWidgets('mit dem Handy, solange keine Sprache gewählt ist', (t) async {
      phone(t, ['de']);
      await AppLanguage.save(null);
      await start(t);
      expect(find.text('Anmelden'), findsOneWidget);
      phone(t, ['en']);
      await wait(t);
      expect(find.text('Log in'), findsOneWidget);

      await AppLanguage.save('de');
      await wait(t);
      expect(find.text('Anmelden'), findsOneWidget);
      phone(t, ['en', 'de']);
      await wait(t);
      expect(find.text('Anmelden'), findsOneWidget);
    });

    testWidgets('die Auswahl zeigt jede Sprache unter ihrem eigenen Namen', (t) async {
      await start(t);
      await tap(t, find.text('🇩🇪 Deutsch'));
      final shown = [
        for (final tile in t.widgetList<ListTile>(
            find.descendant(of: find.byType(SimpleDialog), matching: find.byType(ListTile))))
          tile,
      ];
      expect(shown, hasLength(AppLanguage.all.length + 1));
      expect(find.byIcon(Icons.radio_button_checked), findsOneWidget);
      expect(find.byIcon(Icons.smartphone), findsOneWidget);
      expect(find.text('Wie das Handy'), findsOneWidget);
      const names = [
        '🇩🇪 Deutsch', '🇬🇧 English', '🇫🇷 Français', '🇮🇹 Italiano', //
        '🇪🇸 Español', '🇳🇱 Nederlands', '🇯🇵 日本語', '🇰🇷 한국어',
      ];
      for (final l in AppLanguage.all) {
        final name = '${AppLanguage.flagOf(l)} ${AppLanguage.nameOf(l)}';
        expect(names, contains(name));
        expect(find.text(name), findsWidgets);
      }
    });

    testWidgets('TalkBack liest nur den Namen vor, nicht die Flagge', (t) async {
      final semantics = t.ensureSemantics();
      final flag = RegExp('[\u{1F1E6}-\u{1F1FF}]', unicode: true);
      await start(t);
      expect(find.bySemanticsLabel('Sprache: Deutsch'), findsOneWidget);
      expect(find.bySemanticsLabel(flag), findsNothing);
      await tap(t, find.text('🇩🇪 Deutsch'));
      expect(find.bySemanticsLabel(RegExp(r'(^|\n)English($|\n)')), findsWidgets);
      expect(find.bySemanticsLabel(flag), findsNothing);
      await tap(t, find.text('🇬🇧 English').last);
      expect(find.bySemanticsLabel('Language: English'), findsOneWidget);
      semantics.dispose();
    });
  });

  group('Accept-Language', () {
    final photo = Uint8List.fromList([0xFF, 0xD8, 0xFF, 1]);
    Set<String?> sentLanguages() => {for (final r in backend.requests) r.headers['Accept-Language']};

    for (final l in AppLanguage.all) {
      test('steht auf ${AppLanguage.nameOf(l)} in jeder Anfrage', () async {
        await AppLanguage.save(l.languageCode);
        backend
          ..addProduct(milk, 'Milch')
          ..setImage(1, photo)
          ..publicImages[milk] = photo;
        final api = FoodStockApiClient()..setAccessToken('test');
        await api.getJson('/products');
        await api.postJson('/storage-locations', {'name': 'Keller'});
        await api.patchJson('/products/1', {'name': 'Milch', 'barcode': milk});
        await api.deleteJson('/products/1/image');
        await ProductService().uploadImage(1, photo);
        await ProductImages.load(home, 1, 'neu');
        await checkConnection(home);
        expect(sentLanguages(), {l.languageCode});
        expect(backend.requests.length, greaterThan(6));
      });
    }

    test('gilt beim Nachsenden die Sprache von jetzt, und nicht die vom Buchen', () async {
      backend
        ..addProduct(milk, 'Milch')
        ..offline = true;
      await Outbox().book(PendingBooking(
          server: home, createdAt: DateTime.now(), addId: 'a', productId: 1, barcode: milk, name: 'Milch', quantity: 2));
      await Outbox().flush();
      await AppLanguage.save('en');
      backend
        ..offline = false
        ..requests.clear();
      await Outbox().flush();
      expect(backend.sent('POST', '/inventory'), hasLength(1));
      expect(sentLanguages(), {'en'});
    });

    test('Open Food Facts erfährt die Sprache nicht', () async {
      backend.publicImages[milk] = photo;
      await PublicImages.load('https://images.openfoodfacts.org/$milk.jpg');
      expect(backend.requests.single.headers.keys.map((k) => k.toLowerCase()), isNot(contains('accept-language')));
    });
  });

  group('Server mit und ohne Kürzel', () {
    void answer(int status, Map<String, dynamic> body) => FoodStockApiClient().httpClient = MockClient((r) async =>
        r.url.path == '/'
            ? http.Response(jsonEncode({'application': 'FoodStock', 'version': '1.0.3'}), 200)
            : http.Response.bytes(utf8.encode(jsonEncode(body)), status));
    Future<String> problem() async {
      try {
        await ProductService().publicData(1);
        return '';
      } on FoodStockApiException catch (e) {
        return e.message;
      }
    }

    test('eine unbekannte Adresse wird in jeder Sprache erkannt', () async {
      await AppLanguage.save('en');
      answer(404, {'detail': 'この機能は見つかりません', 'code': 'unknown_address'});
      expect(await problem(), contains('1.0.3 or newer'));
      answer(404, {'detail': 'Not Found'}); // Server vor 1.0.8
      expect(await problem(), contains('1.0.3 or newer'));
    });

    test('ein fehlendes Produkt ist keine unbekannte Adresse', () async {
      answer(404, {'detail': 'Produkt nicht gefunden'});
      expect(await problem(), 'Produkt nicht gefunden');
      answer(404, {'detail': 'Not Found', 'code': 'product_not_found'});
      expect(await problem(), 'Not Found');
    });

    test('das Kürzel kommt beim Aufrufer an, ein falsches stört nicht', () async {
      for (final (body, code) in [
        ({'detail': 'Weg', 'code': 'package_gone'}, 'package_gone'),
        ({'detail': 'Weg'}, null),
        ({'detail': 'Weg', 'code': 7}, null),
      ]) {
        answer(409, body);
        await expectLater(FoodStockApiClient().getJson('/x'),
            throwsA(isA<FoodStockApiException>().having((e) => (e.code, e.message), 'Fehler', (code, 'Weg'))));
      }
    });
  });

  group('Gespeichertes', () {
    testWidgets('eine wartende Buchung der Vorversion bleibt lesbar, ihr deutscher Fehler auch', (t) async {
      const old = {
        'server': home, 'created_at': '2026-12-01T10:00:00.000', 'add_id': 'a', 'product_id': 1, 'barcode': milk, //
        'name': 'Milch', 'quantity': 2, 'expiration_date': '2031-05-01', 'location_id': 1,
        'error': 'Den gewählten Lagerort gibt es nicht', 'rejected': true,
      };
      SharedPreferences.setMockInitialValues({'language': 'en', 'outbox': jsonEncode([old])});
      await AppLanguage.load();
      Outbox.restart();
      await Outbox().load();
      await t.pumpWidget(const MaterialApp(home: OutboxPage()));
      await wait(t);
      expect(find.text('Store 2 × Milch'), findsOneWidget);
      expect(find.textContaining('best before 1 May 2031'), findsOneWidget);
      expect(find.textContaining('Refused: Den gewählten Lagerort gibt es nicht'), findsOneWidget);
    });

    test('die Einheit geht und bleibt auf Deutsch', () async {
      await AppLanguage.save('en');
      backend.addProduct(milk, 'Milch');
      FoodStockApiClient().setAccessToken('test');
      final product = (await ProductService().getProducts()).single;
      expect(product.unit, 'Stück');
      expect(amountText(2, product.unit), '2 pcs');
      await OfflineCache.refresh();
      final prefs = await SharedPreferences.getInstance();
      final kept = [for (final k in prefs.getKeys()) '${prefs.get(k)}'].join();
      expect(kept, contains('Stück'));
      expect(kept, isNot(contains('pcs')));

      // Ein Produkt, das der Server noch nicht kennt, hat seine Einheit vom Handy.
      final waiting = PendingBooking(
          server: home, createdAt: DateTime.now(), addId: 'b', productId: 9, barcode: '96385074', name: 'Reis', //
          quantity: 2, expirationDate: null, locationId: 1);
      expect(stockAfter([], [waiting]).single.unit, 'Stück');
    });
  });

  testWidgets('der Verlauf übersetzt feste Gründe, eingetippte bleiben', (t) async {
    await AppLanguage.save('en');
    backend
      ..addProduct(milk, 'Milch')
      ..log(1, 'added', 3, 'eingelagert')
      ..log(1, 'consumed', -1, 'verbraucht')
      ..log(1, 'consumed', -1, 'geöffnet')
      ..log(1, 'merged', 0, 'Zusammengeführt mit „Alte Milch“')
      ..log(1, 'corrected', -1, 'Schimmel, Fehlmenge ausgeglichen')
      ..log(1, 'corrected', 1, 'Auslagerung rückgängig gemacht')
      ..log(1, 'corrected', -1, 'Nachgezählt')
      ..log(1, 'corrected', -1, 'Verschenkt, Fehlmenge ausgeglichen')
      ..log(1, 'corrected', -1, 'Fiel herunter');
    FoodStockApiClient().setAccessToken('test');
    await AuthService().loadUser();
    t.view
      ..physicalSize = const Size(1080, 4000)
      ..devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: HistoryPage()));
    await wait(t);
    final shown = [for (final w in t.widgetList<Text>(find.byType(Text))) w.data ?? ''].join('\n');
    expect(shown, contains('Merged with “Alte Milch” by test'));
    expect(shown, contains('Reason: opened'));
    expect(shown, contains('Reason: Schimmel, shortage settled'));
    expect(shown, contains('Reason: Taking out was undone'));
    expect(shown, contains('Reason: Counted again'));
    expect(shown, contains('Reason: Given away, shortage settled'));
    expect(shown, contains('Reason: Fiel herunter'));
    // Diese beiden sagen nur, was ohnehin dasteht.
    expect(shown, isNot(contains('Reason: Used')));
    expect(shown, isNot(contains('Reason: Stored')));
    expect(shown, isNot(contains('verbraucht')));
  });

  testWidgets('die Knöpfe beim Korrigieren gehen in jeder Sprache und speichern denselben Grund', (t) async {
    backend
      ..addProduct(milk, 'Milch', location: 2)
      ..stockUp(1, 40, '2031-05-12', location: 2);
    FoodStockApiClient().setAccessToken('test');
    await ServerVersion.refresh();
    final sent = <String>[];
    for (final Locale(languageCode: code) in AppLanguage.all) {
      await AppLanguage.save(code);
      for (final chip in [l10n.reasonCounted, l10n.reasonThrownAway, l10n.reasonGivenAway]) {
        final stock = [for (final i in backend.inventory) InventoryEntry.fromJson(i)], n = stock.single.quantity;
        final product = Product.fromJson({...backend.products.single, 'stock': n, 'surplus': 0});
        await t.pumpWidget(MaterialApp(
          key: UniqueKey(),
          home: CorrectStockDialog(product: product, stock: n, packages: stock, places: const {2: 'B'}),
        ));
        await tap(t, find.byIcon(Icons.remove).first);
        final save = find.byType(FilledButton);
        await t.enterText(find.byType(TextField).last, '卵卵');
        await wait(t);
        expect(t.widget<FilledButton>(save).onPressed, isNull);
        expect(find.text(l10n.atLeast(n: 3)), findsOneWidget, reason: code);
        await tap(t, find.widgetWithText(ActionChip, chip));
        expect(find.text(l10n.atLeast(n: 3)), findsNothing, reason: '$code $chip');
        await tap(t, save);
        sent.add(jsonDecode(backend.requests.lastWhere((r) => r.url.path.endsWith('/correct')).body)['reason'] as String);
      }
    }
    expect(sent, [for (final _ in AppLanguage.all) ...['Nachgezählt', 'Weggeworfen', 'Verschenkt']]);
  });

  test('„Übernehmen“ und „Neu aufnehmen“ sind in keiner Sprache zu verwechseln', () async {
    for (final Locale(languageCode: code) in AppLanguage.all) {
      await AppLanguage.save(code);
      final accept = l10n.accept.toLowerCase();
      for (final retake in [l10n.retake, l10n.retakeDate]) {
        expect(retake.toLowerCase(), isNot(startsWith(accept)), reason: code);
      }
    }
  });

  testWidgets('im Englischen gibt es nur den Kalender, kein mehrdeutiges Eintippen', (t) async {
    for (final (code, typing) in [('de', findsOneWidget), ('en', findsNothing)]) {
      await AppLanguage.save(code);
      await t.pumpWidget(MaterialApp(key: ValueKey(code), home: const MaintenanceFormPage()));
      await wait(t);
      await tap(t, find.text(l10n.nextDueDate));
      expect(find.byType(DatePickerDialog), findsOneWidget);
      expect(find.byIcon(Icons.edit_outlined), typing, reason: code);
      await t.pumpWidget(const SizedBox());
    }
  });

  test('die Testversion nennt sich in Sätzen nicht anders', () {
    expect(ServerVersion.tooOld('Dafür', '1.0.4'), 'Dafür braucht der Server FoodStock 1.0.4 oder neuer.');
  });
}
