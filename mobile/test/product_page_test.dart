import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/models/pending_booking.dart';
import 'package:foodstockmobile/services/api_config.dart';
import 'package:foodstockmobile/services/offline_cache.dart';
import 'package:foodstockmobile/services/outbox.dart';
import 'package:foodstockmobile/services/server_version.dart';
import 'package:foodstockmobile/ui/home_page.dart';
import 'package:foodstockmobile/ui/inventory_list.dart';
import 'package:foodstockmobile/ui/product_list.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'fake_backend.dart';

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  const code = '4002221050136';
  late FakeBackend backend;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    backend = FakeBackend();
  });

  Future<void> show(WidgetTester t, Widget page) async {
    t.view
      ..physicalSize = const Size(1080, 2094)
      ..devicePixelRatio = 3;
    t.platformDispatcher.textScaleFactorTestValue = 1.15;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(MaterialApp(home: page));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder what) async {
    await t.ensureVisible(what.last);
    await t.pumpAndSettle();
    await t.tap(what.last);
    await t.pumpAndSettle();
  }

  Future<void> openProduct(WidgetTester t, String name) async {
    await show(t, const ProductListPage());
    await tap(t, find.text(name));
    expect(find.text('Produkt bearbeiten'), findsOneWidget);
  }

  Finder more(int row) => find.byTooltip('Mehr').at(row);

  testWidgets('Name, Lagerort, Soll- und Idealbestand ändern', (t) async {
    backend.addProduct(code, 'Tee', location: 1);
    await openProduct(t, 'Tee');
    expect(t.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull, reason: 'nichts geändert');
    await t.enterText(find.widgetWithText(TextField, 'Name'), 'Apfeltee');
    await tap(t, find.text('Keller'));
    await tap(t, find.text('Kühlschrank'));
    expect(find.text('Idealbestand'), findsNothing);
    for (var i = 0; i < 2; i++) {
      await tap(t, more(0));
    }
    expect(find.text('Sind weniger als 2 da, kommt es auf die Einkaufsliste.'), findsOneWidget);
    await tap(t, more(1));
    expect(find.text('Nachgekauft wird, bis wieder 3 da sind.'), findsOneWidget);
    await tap(t, find.text('Speichern'));
    expect(find.text('Produkt bearbeiten'), findsNothing);
    expect(find.text('Apfeltee'), findsOneWidget, reason: 'Liste neu geladen');
    expect(backend.products.single, containsPair('default_storage_location_id', 2));
    expect(backend.products.single, containsPair('minimum_stock', 2));
    expect(backend.products.single, containsPair('ideal_stock', 3));
    expect(backend.products.single, containsPair('barcode', code));
  });

  testWidgets('Stück pro Packung: erst ab Server 1.0.5, leer heißt 1', (t) async {
    final size = find.widgetWithText(TextField, 'Stück pro Packung');
    backend.addProduct(code, 'Eier');
    await openProduct(t, 'Eier');
    expect(size, findsNothing);
    await t.enterText(find.widgetWithText(TextField, 'Name'), 'Bio-Eier');
    await tap(t, find.text('Speichern'));
    expect(backend.products.single.containsKey('package_size'), isFalse);

    backend.version = '1.0.5';
    backend.products.single['package_size'] = 1;
    backend.answers['/products/1'] = (422, {'detail': 'Stück pro Packung muss mindestens 1 sein'});
    await t.pumpWidget(const SizedBox());
    await openProduct(t, 'Bio-Eier');
    await t.ensureVisible(size);
    await t.enterText(size, '0');
    await tap(t, find.text('Speichern'));
    expect(find.text('Stück pro Packung muss mindestens 1 sein').hitTestable(), findsOneWidget, reason: 'im Bild');
    backend.answers.clear();

    for (final (text, saved) in [('10', 10), ('', 1)]) {
      await t.pumpWidget(const SizedBox()); // Liste neu laden
      await openProduct(t, 'Bio-Eier');
      expect(t.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull, reason: 'nichts geändert');
      await t.ensureVisible(size);
      await t.enterText(size, text);
      await tap(t, find.text('Speichern'));
      expect(backend.products.single['package_size'], saved);
    }
  });

  testWidgets('während des Speicherns geht kein Zahlenfenster auf, die Seite schließt sich', (t) async {
    backend.addProduct(code, 'Tee');
    await openProduct(t, 'Tee');
    await t.enterText(find.widgetWithText(TextField, 'Name'), 'Apfeltee');
    await t.pump();
    final number = find.byTooltip('Zahl eingeben');
    await t.ensureVisible(number);
    await t.pumpAndSettle();
    final hold = backend.hold = Completer();
    await t.tap(find.text('Speichern'));
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(number, warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byType(AlertDialog), findsNothing);
    hold.complete();
    backend.hold = null;
    await t.pumpAndSettle();
    expect(find.text('Produkt bearbeiten'), findsNothing);
    expect(find.text('Apfeltee'), findsOneWidget);
  });

  testWidgets('Stück pro Packung kommen auf Wunsch von Open Food Facts', (t) async {
    backend
      ..version = '1.0.6'
      ..addProduct(code, 'Eier')
      ..publicData[code] = {'barcode': code, 'name': 'Eier', 'manufacturer': null, 'category': null, 'package_size': 10};
    await openProduct(t, 'Eier');
    await tap(t, find.text('Daten aktualisieren'));
    expect(find.text('Bisher: 1'), findsOneWidget);
    expect(t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Übernehmen')).onPressed, isNull, reason: 'nicht vorausgewählt');
    await tap(t, find.text('Stück pro Packung: 10'));
    await tap(t, find.text('Übernehmen'));
    await tap(t, find.text('Speichern'));
    expect(backend.products.single['package_size'], 10);
  });

  testWidgets('öffentliche Daten ersetzen eigene nur auf Wunsch', (t) async {
    backend
      ..addProduct(code, 'Mein Tee')
      ..publicData[code] = {'barcode': code, 'name': 'Cold Tea Apfel', 'manufacturer': 'Meßmer', 'category': 'Getränke, Tees'};
    await openProduct(t, 'Mein Tee');
    await tap(t, find.text('Daten aktualisieren'));
    expect(find.text('Bisher: Mein Tee'), findsOneWidget);
    expect(find.text('Marke: Meßmer'), findsOneWidget);
    await tap(t, find.text('Übernehmen'));
    // Vorausgewählt war nur, was leer war.
    expect(find.widgetWithText(TextField, 'Mein Tee'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Meßmer'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Getränke'), findsOneWidget);
    expect(backend.products.single['manufacturer'], isNull, reason: 'noch nicht gespeichert');

    await tap(t, find.text('Daten aktualisieren'));
    await tap(t, find.text('Name: Cold Tea Apfel'));
    await tap(t, find.text('Übernehmen'));
    await tap(t, find.text('Speichern'));
    expect(backend.products.single, containsPair('name', 'Cold Tea Apfel'));
    expect(backend.products.single, containsPair('manufacturer', 'Meßmer'));

    // In der Liste steht die Marke vor dem Namen.
    await tap(t, find.text('Meßmer Cold Tea Apfel'));
    await tap(t, find.text('Daten aktualisieren'));
    expect(find.text('Die Daten stimmen schon mit Open Food Facts überein.'), findsOneWidget);
  });

  testWidgets('nach geändertem Barcode erst speichern, dann aktualisieren', (t) async {
    const other = '96385074';
    backend
      ..addProduct(code, 'Tee')
      ..publicData[code] = {'barcode': code, 'name': 'Falscher Tee', 'manufacturer': null, 'category': null}
      ..publicData[other] = {'barcode': other, 'name': 'Richtiger Tee', 'manufacturer': null, 'category': null};
    const hint = 'Der Barcode ist geändert. Bitte erst speichern, dann aktualisieren.';
    VoidCallback? refresh() => t
        .widget<ButtonStyleButton>(
            find.ancestor(of: find.text('Daten aktualisieren'), matching: find.bySubtype<ButtonStyleButton>()))
        .onPressed;
    await openProduct(t, 'Tee');
    expect(refresh(), isNotNull);
    expect(find.text(hint), findsNothing);

    await t.enterText(find.widgetWithText(TextField, 'Barcode'), other);
    await t.pumpAndSettle();
    expect(refresh(), isNull);
    expect(find.text(hint), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'Barcode'), code);
    await t.pumpAndSettle();
    expect(refresh(), isNotNull, reason: 'wieder der gespeicherte');

    await t.enterText(find.widgetWithText(TextField, 'Barcode'), other);
    await t.pumpAndSettle();
    await tap(t, find.text('Speichern'));
    await tap(t, find.text('Tee'));
    await tap(t, find.text('Daten aktualisieren'));
    expect(find.text('Name: Richtiger Tee'), findsOneWidget);
  });

  testWidgets('auch ein neu eingetragener Barcode muss erst gespeichert werden', (t) async {
    backend.addProduct('', 'Tee');
    await openProduct(t, 'Tee');
    expect(find.text('Daten aktualisieren'), findsNothing);
    await t.enterText(find.widgetWithText(TextField, 'Barcode'), code);
    await t.pumpAndSettle();
    expect(find.textContaining('Bitte erst speichern'), findsOneWidget);
  });

  testWidgets('Bestand zeigt und findet die Marke', (t) async {
    backend
      ..addProduct(code, 'Cold Tea', brand: 'Meßmer')
      ..addProduct('96385074', 'DM Bio Kekse', brand: 'dmBio')
      ..stockUp(1, 2, '2031-05-12')
      ..stockUp(2, 1, null);
    await show(t, const InventoryListPage(active: true));
    expect(find.text('Meßmer Cold Tea'), findsOneWidget);
    expect(find.text('DM Bio Kekse'), findsOneWidget, reason: 'Marke steht schon im Namen');
    await t.enterText(find.byType(TextField), 'meßmer');
    await t.pumpAndSettle();
    expect(find.text('Meßmer Cold Tea'), findsOneWidget);
    expect(find.text('DM Bio Kekse'), findsNothing);
  });

  testWidgets('Bestand: Antwort verloren, danach zählt jedes weitere Stück', (t) async {
    backend
      ..addProduct(code, 'Tee')
      ..stockUp(1, 5, '2031-05-12')
      ..loseAnswerFor = '/products/1/consume';
    await show(t, const InventoryListPage(active: true));
    await tap(t, find.text('Tee'));
    await tap(t, find.text('1 verbraucht'));
    expect(find.text('1 Stück Tee verbraucht. Gespeichert, wird später gesendet.'), findsOneWidget);
    expect(find.textContaining('4 Stück'), findsOneWidget);
    await tap(t, find.text('1 verbraucht'));
    await tap(t, find.text('1 verbraucht'));
    expect(backend.inventory.single['quantity'], 2);
    expect(find.textContaining('2 Stück'), findsOneWidget);
    expect(Outbox().waiting, isEmpty);
  });

  group('Bestand mit einzelnen Packungen', () {
    List<Object?> quantities() => [for (final i in backend.inventory) i['quantity']];
    setUp(() => backend
      ..version = '1.0.4'
      ..addProduct(code, 'Tee')
      ..stockUp(1, 1, '2031-05-12', location: 1)
      ..stockUp(1, 5, '2031-08-01', location: 2));

    Finder consume(int row) => find.text('1 verbraucht').at(row);

    testWidgets('bucht genau die angetippte', (t) async {
      await show(t, const InventoryListPage(active: true));
      await tap(t, find.text('Tee'));
      expect(find.text('1 verbraucht'), findsNWidgets(2));
      await tap(t, consume(1));
      expect(quantities(), [1, 4]);
      await tap(t, consume(0));
      expect(quantities(), [0, 4]);
      expect(find.text('1 verbraucht'), findsOneWidget);
    });

    testWidgets('ein älterer Server bekommt wie bisher keine Auswahl', (t) async {
      backend.version = '1.0.3';
      await show(t, const InventoryListPage(active: true));
      await tap(t, find.text('Tee'));
      expect(find.text('1 verbraucht'), findsOneWidget);
      await tap(t, consume(0));
      expect(quantities(), [0, 5]);
      expect(backend.sent('POST', '/products/1/consume').single.body, isNot(contains('inventory_id')));
    });

    testWidgets('ohne Verbindung zählt die richtige herunter', (t) async {
      await OfflineCache.refresh();
      ServerVersion.restart();
      backend.offline = true;
      await show(t, const InventoryListPage(active: true));
      await tap(t, find.text('Tee'));
      await tap(t, consume(1));
      await t.pump(const Duration(seconds: 5)); // Die Meldung verdeckt sonst den Knopf.
      await tap(t, consume(1));
      expect(find.textContaining('3 × 01.08.2031'), findsOneWidget);
      expect(find.textContaining('1 × 12.05.2031'), findsOneWidget);
      backend.offline = false;
      await Outbox().flush();
      expect(quantities(), [1, 3]);
      await t.pumpAndSettle();
    });

    testWidgets('ist sie schon weg, erscheint der Grund und der neue Bestand', (t) async {
      await show(t, const InventoryListPage(active: true));
      await tap(t, find.text('Tee'));
      backend.inventory.first['quantity'] = 0;
      await tap(t, consume(0));
      expect(find.text('Diese Packung ist nicht mehr im Bestand'), findsOneWidget);
      expect(find.textContaining('12.05.2031'), findsNothing);
      expect(quantities(), [0, 5]);
    });

    testWidgets('was selbst noch wartet, lässt sich nur als zuerst ablaufende verbrauchen', (t) async {
      await OfflineCache.refresh();
      backend.offline = true;
      Future<void> add(DateTime until) => Outbox().book(PendingBooking(
          server: ApiConfig.baseUrl, createdAt: DateTime.now(), addId: const Uuid().v4(), productId: 1, //
          barcode: code, name: 'Tee', quantity: 2, expirationDate: until, locationId: 1));
      await add(DateTime(2031, 1, 1));
      await add(DateTime(2031, 9, 1));
      await show(t, const InventoryListPage(active: true));
      await tap(t, find.text('Tee'));
      expect(find.text('1 verbraucht'), findsNWidgets(3));
      expect(find.text('wartet noch'), findsOneWidget);
      await tap(t, consume(0));
      expect(find.textContaining('1 × 01.01.2031'), findsOneWidget);
      backend.offline = false;
      await Outbox().flush();
      expect(quantities(), [1, 5, 1, 2]);
      await t.pumpAndSettle();
    });
  });

  testWidgets('Bestand: eine spätere Ablehnung ist zu sehen, und das Stück ist wieder da', (t) async {
    backend
      ..addProduct(code, 'Tee')
      ..stockUp(1, 5, '2031-05-12');
    await OfflineCache.refresh();
    backend.offline = true;
    await show(t, const InventoryListPage(active: true));
    await tap(t, find.text('Tee'));
    await tap(t, find.text('1 verbraucht'));
    expect(find.text('1 Buchung wartet'), findsOneWidget);
    expect(find.textContaining('4 Stück'), findsOneWidget);
    backend
      ..offline = false
      ..answers['/products/1/consume'] = (422, {'detail': 'geht nicht'});
    await Outbox().flush();
    await t.pumpAndSettle();
    expect(find.textContaining('1 abgelehnt, bitte ansehen'), findsOneWidget);
    expect(find.textContaining('5 Stück'), findsOneWidget);
    // Von hier geht es zur Liste. Nach „Erneut senden“ stimmt der Bestand wieder.
    backend.answers.clear();
    await tap(t, find.text('1 Buchung wartet'));
    await tap(t, find.text('Erneut senden'));
    await tap(t, find.byType(BackButton));
    expect(find.textContaining('4 Stück'), findsOneWidget);
    expect(find.textContaining('abgelehnt'), findsNothing);
  });

  testWidgets('Bestand: das Produkt ist inzwischen angelegt, die Liste noch die alte', (t) async {
    const other = '0012345678905';
    await OfflineCache.refresh();
    backend.offline = true;
    await Outbox().book(PendingBooking(
        server: ApiConfig.baseUrl, createdAt: DateTime.now(), addId: const Uuid().v4(), barcode: other, //
        name: 'Tee', quantity: 3, locationId: 1));
    await show(t, const InventoryListPage(active: true));
    await tap(t, find.text('Tee'));
    backend
      ..offline = false
      ..answers['/inventory'] = (503, {'detail': 'Startet noch'});
    await Outbox().flush();
    expect(backend.products.single['barcode'], other);
    await tap(t, find.text('1 verbraucht'));
    expect(find.text('1 Stück Tee verbraucht. Gespeichert, wird später gesendet.'), findsOneWidget);
    backend.answers.clear();
    await Outbox().flush();
    await t.pumpAndSettle();
    expect(Outbox().waiting, isEmpty);
    expect(backend.inventory.single['quantity'], 2);
    expect(find.textContaining('2 Stück'), findsOneWidget);
  });

  testWidgets('Bestand: mit 500 beantwortet und trotzdem gebucht zählt nur einmal', (t) async {
    backend
      ..addProduct(code, 'Tee')
      ..stockUp(1, 5, '2031-05-12')
      ..failAfter = '/products/1/consume';
    await show(t, const InventoryListPage(active: true));
    await tap(t, find.text('Tee'));
    await tap(t, find.text('1 verbraucht'));
    expect(find.text('1 Stück Tee verbraucht. Gespeichert, wird später gesendet.'), findsOneWidget);
    await Outbox().flush();
    await t.pumpAndSettle();
    expect(backend.inventory.single['quantity'], 4);
    expect(find.textContaining('4 Stück'), findsOneWidget);
  });

  testWidgets('Bestand ohne Verbindung: gemerkter Stand, Verbrauch zählt sofort, Rückkehr lädt neu', (t) async {
    backend
      ..addProduct(code, 'Tee')
      ..stockUp(1, 5, '2031-05-12');
    await OfflineCache.refresh();
    backend.offline = true;
    await show(t, const InventoryListPage(active: true));
    expect(find.textContaining('Keine Verbindung. Stand von heute'), findsOneWidget);
    await tap(t, find.text('Tee'));
    await tap(t, find.text('1 verbraucht'));
    await t.pump(const Duration(seconds: 5)); // Die Meldung verdeckt sonst den Knopf.
    await tap(t, find.text('1 verbraucht'));
    expect(find.textContaining('3 Stück'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'tee');
    await t.pumpAndSettle();

    backend
      ..offline = false
      ..stockUp(1, 10, '2031-06-01');
    for (final s in [
      AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused, //
      AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await t.pumpAndSettle();
    expect(find.textContaining('Keine Verbindung'), findsNothing);
    expect(find.textContaining('13 Stück'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'tee'), findsOneWidget, reason: 'die Suche bleibt stehen');
    expect(backend.inventory.map((i) => i['quantity']), [3, 10]);
  });

  testWidgets('klare Meldungen: unbekannt, alter Server, keine Rechte, Barcode vergeben', (t) async {
    backend
      ..addProduct(code, 'Tee')
      ..addProduct('96385074', 'Reis');
    await openProduct(t, 'Tee');
    await tap(t, find.text('Daten aktualisieren'));
    expect(find.text('Open Food Facts kennt diesen Barcode nicht.'), findsOneWidget);
    backend.oldServer = true;
    await tap(t, find.text('Daten aktualisieren'));
    expect(find.text('Dafür braucht der Server FoodStock 1.0.3 oder neuer.'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'Barcode'), '96385074');
    await t.pumpAndSettle();
    await tap(t, find.text('Speichern'));
    expect(find.text('Barcode existiert bereits'), findsOneWidget);
    backend.admin = false;
    await tap(t, find.text('Speichern'));
    expect(find.text('Produkte ändern dürfen nur Administratoren.'), findsOneWidget);
    expect(backend.products.first['barcode'], code);
  });

  testWidgets('ungespeicherte Änderungen gehen nicht versehentlich verloren', (t) async {
    backend.addProduct(code, 'Tee');
    await openProduct(t, 'Tee');
    await t.enterText(find.widgetWithText(TextField, 'Name'), 'Kaffee');
    await t.pumpAndSettle();
    await tap(t, find.byType(BackButton));
    await tap(t, find.text('Weiter bearbeiten'));
    expect(find.widgetWithText(TextField, 'Kaffee'), findsOneWidget);
    await tap(t, find.byType(BackButton));
    await tap(t, find.text('Verwerfen'));
    expect(find.text('Produkt bearbeiten'), findsNothing);
    expect(backend.products.single['name'], 'Tee');
  });

  testWidgets('Vorrat für KI kopieren', (t) async {
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await show(t, HomePage(active: true, onStock: () {}));
    await tap(t, find.text('Rezeptideen'));
    expect(copied, 'Erstelle 3 Rezeptvorschläge');
    expect(find.text('Kopiert. Jetzt in eine KI deiner Wahl einfügen.'), findsOneWidget);
    // Die Meldung liegt auf diesem kleinen Bildschirm über dem Feld.
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    backend.offline = true;
    await tap(t, find.text('Rezeptideen'));
    expect(find.textContaining('nicht erreichbar'), findsOneWidget);
  });
}
