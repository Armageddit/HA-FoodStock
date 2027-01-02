import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/main.dart';
import 'package:foodstockmobile/models/recipe_needs.dart';
import 'package:foodstockmobile/services/auth_service.dart';
import 'package:foodstockmobile/ui/expiring_list.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_backend.dart';

void main() {
  late FakeBackend backend;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues(
        {'foodstock_home_url': 'http://zuhause:8002', 'foodstock_access_token': 'alt'});
    AuthService.user.value = null;
    backend = FakeBackend();
  });

  /// `pumpAndSettle` endet nie: Auf den verborgenen Seiten dreht sich der Ladekreis.
  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> start(WidgetTester t) async {
    t.view
      ..physicalSize = const Size(1080, 2094)
      ..devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(const FoodStockApp());
    await settle(t);
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await settle(t);
    await t.tap(f);
    await settle(t);
  }

  Finder title(String text) => find.descendant(of: find.byType(AppBar), matching: find.text(text));

  /// Die Zahl im Feld [label] auf „Start“.
  String count(WidgetTester t, String label) => t
      .widget<Text>(find.descendant(
          of: find.widgetWithText(ListTile, label), matching: find.byWidgetPredicate((w) => w is Text && int.tryParse(w.data ?? '') != null)))
      .data!;

  String inDays(int days) {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + days).toIso8601String().substring(0, 10);
  }

  /// Je eine Packung an den Grenzen der Zeiträume, benannt nach den Tagen bis zum MHD.
  void stockAtLimits() {
    for (final (i, days) in [-30, -1, 0, 3, 4, 7, 8, 14, 15].indexed) {
      backend
        ..addProduct('$i', 'Tag $days')
        ..stockUp(i + 1, 1, inDays(days));
    }
    backend
      ..addProduct('99', 'Salz')
      ..stockUp(10, 1, null);
  }

  testWidgets('die Leiste hat vier Ziele, und nichts schwebt über den Feldern', (t) async {
    await start(t);
    expect(find.byType(FloatingActionButton), findsNothing);
    final bar = t.widget<NavigationBar>(find.byType(NavigationBar));
    expect([for (final d in bar.destinations) (d as NavigationDestination).label],
        ['Start', 'Scannen', 'Bestand', 'Optionen']);
  });

  testWidgets('die Produkte stehen in den Optionen, auch ohne Bestand', (t) async {
    backend.addProduct('96385074', 'Reis');
    await start(t);
    await tap(t, find.text('Optionen'));
    await tap(t, find.text('Produkte'));
    await tap(t, find.text('Reis'));
    expect(find.text('Produkt bearbeiten'), findsOneWidget);
    await tap(t, find.byType(BackButton));
    expect(find.text('Reis'), findsOneWidget);
    await tap(t, find.byType(BackButton));
    expect(find.text('Einstellungen'), findsOneWidget);
  });

  group('jedes Feld auf „Start“ führt zu seiner Liste', () {
    for (final (field, range, days) in [
      ('Abgelaufen', ExpiryRange.expired, [-30, -1]),
      ('Dringend (bis 3 Tage)', ExpiryRange.urgent, [0, 3]),
      ('Bald (4 bis 7 Tage)', ExpiryRange.soon, [4, 7]),
    ]) {
      testWidgets(field, (t) async {
        stockAtLimits();
        await start(t);
        expect(count(t, field), '${days.length}');
        await tap(t, find.text(field));
        expect(title('Ablauf'), findsOneWidget);
        expect(t.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, range.label)).selected, isTrue);
        expect({for (final w in t.widgetList<Text>(find.textContaining('Tag '))) w.data}, {for (final d in days) 'Tag $d'},
            reason: 'so viele, wie das Feld zählt');
        await tap(t, find.text('Alle'));
        expect(find.text('Tag -30'), findsOneWidget);
        await t.scrollUntilVisible(find.text('Tag 14'), 200, scrollable: find.byType(Scrollable).hitTestable().last);
        expect(find.text('Tag 15'), findsNothing);
        expect(find.text('Salz'), findsNothing);
        await t.tap(find.byType(BackButton));
        await settle(t);
        expect(title('FoodStock'), findsOneWidget);
      });
    }

    testWidgets('leerer Zeitraum sagt, was gemeint ist', (t) async {
      await start(t);
      await tap(t, find.text('Abgelaufen'));
      expect(find.text(ExpiryRange.expired.empty), findsOneWidget);
      await tap(t, find.text('Bald'));
      expect(find.text(ExpiryRange.soon.empty), findsOneWidget);
    });

    testWidgets('Lebensmittel gesamt', (t) async {
      backend
        ..addProduct('1', 'Reis')
        ..stockUp(1, 2, null);
      await start(t);
      await tap(t, find.text('Lebensmittel gesamt'));
      expect(t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 2);
      expect(title('Bestand'), findsOneWidget);
      expect(find.text('Reis'), findsOneWidget);
    });

    testWidgets('Einkaufsliste, und „Start“ zählt danach neu', (t) async {
      backend.shopping.add({
        'product_id': 1, 'name': 'Reis', 'manufacturer': null, 'quantity': 2, 'unit': 'Stück', //
        'current_stock': 0, 'minimum_stock': 2, 'ideal_stock': null, 'status': 'on_list',
      });
      await start(t);
      expect(count(t, 'Einkaufsliste'), '1');
      await tap(t, find.text('Einkaufsliste'));
      expect(title('Einkaufsliste'), findsOneWidget);
      expect(find.text('Reis'), findsOneWidget);
      backend.shopping.clear();
      await t.tap(find.byType(BackButton));
      await settle(t);
      expect(count(t, 'Einkaufsliste'), '0');
    });
  });

  group('Lagerorte', () {
    testWidgets('von „Start“ aus anlegen, umbenennen und entfernen', (t) async {
      await start(t);
      expect(count(t, 'Lagerorte'), '2');
      expect(find.text('Keller, Kühlschrank'), findsOneWidget);
      await tap(t, find.text('Lagerorte'));
      await tap(t, find.text('Hinzufügen'));
      await t.enterText(find.byType(TextField), 'Garage');
      await tap(t, find.text('Speichern'));
      expect(find.text('Garage'), findsOneWidget);
      await tap(t, find.byTooltip('Keller umbenennen'));
      await t.enterText(find.byType(TextField), 'Speisekammer');
      await tap(t, find.text('Speichern'));
      expect(find.text('Speisekammer'), findsOneWidget);
      expect(find.text('Keller'), findsNothing);
      await tap(t, find.byTooltip('Kühlschrank entfernen'));
      expect(find.text('Eingelagerte Produkte bleiben erhalten.'), findsOneWidget);
      await tap(t, find.text('Entfernen'));
      expect(find.text('Kühlschrank'), findsNothing);
      await t.tap(find.byType(BackButton));
      await settle(t);
      expect(find.text('Speisekammer, Garage'), findsOneWidget);
    });

    testWidgets('ohne Administratorrechte nur ansehen', (t) async {
      backend.admin = false;
      await start(t);
      await tap(t, find.text('Lagerorte'));
      expect(find.text('Keller'), findsOneWidget);
      expect(find.text('Hinzufügen'), findsNothing);
      expect(find.byType(IconButton), findsOneWidget, reason: 'nur der Zurück-Pfeil');
    });

    testWidgets('geänderte Rechte gelten beim Öffnen und nach einer Ablehnung', (t) async {
      backend.admin = false;
      await start(t);
      backend.admin = true;
      await tap(t, find.text('Lagerorte'));
      expect(find.text('Hinzufügen'), findsOneWidget);
      backend.admin = false;
      await tap(t, find.byTooltip('Keller entfernen'));
      await tap(t, find.text('Entfernen'));
      expect(find.text('Administratorrechte erforderlich'), findsOneWidget);
      expect(find.text('Keller'), findsOneWidget);
      expect(find.text('Hinzufügen'), findsNothing);
    });

    testWidgets('sind nur sie nicht zu laden, bleiben die anderen Felder nutzbar', (t) async {
      backend.answers['/storage-locations'] = (500, {'detail': 'Interner Fehler'});
      await start(t);
      expect(find.text('Nicht geladen'), findsOneWidget);
      await tap(t, find.text('Abgelaufen'));
      expect(title('Ablauf'), findsOneWidget);
    });

    testWidgets('eine Ablehnung des Servers wird gemeldet', (t) async {
      await start(t);
      await tap(t, find.text('Lagerorte'));
      backend.answers['/storage-locations/1'] = (409, {'detail': 'Lagerort existiert bereits'});
      await tap(t, find.byTooltip('Keller umbenennen'));
      await t.enterText(find.byType(TextField), 'Kühlschrank');
      await tap(t, find.text('Speichern'));
      expect(find.text('Lagerort existiert bereits'), findsOneWidget);
      expect(find.text('Keller'), findsOneWidget);
    });
  });

  group('Ernährung und Allergien', () {
    String? copied;
    void watchClipboard(WidgetTester t) {
      copied = null;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
        return null;
      });
      addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    }

    testWidgets('auswählen, selbst eintragen, und der kopierte Text enthält es', (t) async {
      watchClipboard(t);
      await start(t);
      await tap(t, find.text('Optionen'));
      expect(find.text('Ernährung und Allergien angeben'), findsOneWidget);
      await tap(t, find.text('Rezeptvorschläge'));
      for (final name in ['Glutenfrei', 'Vegan', 'Nüsse', 'Sesam', 'Milch']) {
        await tap(t, find.text(name));
      }
      await tap(t, find.text('Milch')); // doch nicht
      await t.ensureVisible(find.byType(TextField));
      await t.enterText(find.byType(TextField), 'kein Koriander\nwenig Zucker');
      await t.tap(find.byType(BackButton));
      await settle(t);
      const summary = 'Vegan, Glutenfrei, ohne Nüsse, ohne Sesam, kein Koriander, wenig Zucker';
      expect(find.text(summary), findsOneWidget);
      await tap(t, find.text('Start'));
      expect(find.text('Vorrat für KI kopieren\n$summary'), findsOneWidget);
      await tap(t, find.text('Rezeptideen'));
      expect(copied, startsWith('Erstelle 3 Rezeptvorschläge\n\nDas gilt für jedes Rezept'));
      expect(copied!.split('\n'), containsAllInOrder([
        '- Ernährung: Vegan, Glutenfrei',
        '- Allergien, darf auch nicht in Spuren enthalten sein: Gluten, Nüsse, Sesam',
        '- Außerdem: kein Koriander, wenig Zucker',
      ]));
      expect(copied, isNot(contains('Milch')));
    });

    testWidgets('bleibt nach einem Neustart erhalten', (t) async {
      await const RecipeNeeds(chosen: {'Vegetarisch', 'Erdnüsse'}, other: 'scharf').save();
      await start(t);
      await tap(t, find.text('Optionen'));
      await tap(t, find.text('Rezeptvorschläge'));
      final selected = [
        for (final c in t.widgetList<FilterChip>(find.byType(FilterChip)))
          if (c.selected) (c.label as Text).data,
      ];
      expect(selected, ['Vegetarisch', 'Erdnüsse']);
      await t.scrollUntilVisible(find.text('scharf'), 200, scrollable: find.byType(Scrollable).hitTestable().first);
    });

    testWidgets('eine Auswahl, während der Server noch antwortet, steht im Text', (t) async {
      watchClipboard(t);
      await start(t);
      final answer = backend.slowReads['/ai/prompt'] = Completer<void>();
      await tap(t, find.text('Rezeptideen'));
      await const RecipeNeeds(chosen: {'Nüsse'}).save();
      answer.complete();
      await settle(t);
      expect(copied, endsWith('prüfen muss.'));
      expect(copied, contains('Nüsse'));
    });

    test('ohne Angaben bleibt der Text vom Server, wie er ist', () {
      expect(const RecipeNeeds().addTo('Text'), 'Text');
      expect(const RecipeNeeds(other: ' \n ').addTo('Text'), 'Text');
    });
  });

  testWidgets('Optionen: Server eingeklappt mit Adresse, keine Lagerorte mehr', (t) async {
    await start(t);
    await tap(t, find.text('Optionen'));
    expect(find.text('http://zuhause:8002'), findsOneWidget);
    expect(find.text('Verbindung prüfen'), findsNothing);
    expect(find.textContaining('Lagerort'), findsNothing);
    await tap(t, find.text('Server'));
    expect(find.text('Verbindung prüfen'), findsOneWidget);
    await tap(t, find.text('Server'));
    expect(find.text('Verbindung prüfen'), findsNothing);
  });
}
