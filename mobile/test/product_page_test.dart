import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/ui/home_page.dart';
import 'package:foodstockmobile/ui/inventory_list.dart';
import 'package:foodstockmobile/ui/product_list.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    await show(t, const ProductListPage(active: true));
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
    await show(t, HomePage(active: true, onScan: () {}));
    await tap(t, find.text('Rezeptideen'));
    expect(copied, 'Erstelle 3 Rezeptvorschläge');
    expect(find.text('Kopiert. Jetzt in eine KI deiner Wahl einfügen.'), findsOneWidget);
    backend.offline = true;
    await tap(t, find.text('Rezeptideen'));
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(find.textContaining('nicht erreichbar'), findsOneWidget);
  });
}
