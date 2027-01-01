import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/core/app_theme.dart';
import 'package:foodstockmobile/models/pending_booking.dart';
import 'package:foodstockmobile/models/transaction.dart';
import 'package:foodstockmobile/services/api_config.dart';
import 'package:foodstockmobile/services/auth_service.dart';
import 'package:foodstockmobile/services/foodstock_api_client.dart';
import 'package:foodstockmobile/services/outbox.dart';
import 'package:foodstockmobile/services/product_service.dart';
import 'package:foodstockmobile/ui/history_page.dart';
import 'package:foodstockmobile/ui/product_list.dart';
import 'package:foodstockmobile/ui/settings_page.dart';
import 'package:foodstockmobile/ui/users_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'fake_backend.dart';

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  const code = '4002221050136';
  late FakeBackend backend;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    backend = FakeBackend();
    FoodStockApiClient().setAccessToken('angemeldet');
    AuthService.user.value = null;
  });

  Future<void> show(WidgetTester t, Widget page) async {
    t.view
      ..physicalSize = const Size(1080, 2094)
      ..devicePixelRatio = 3;
    t.platformDispatcher.textScaleFactorTestValue = 1.15;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await AuthService().loadUser();
    await t.pumpWidget(MaterialApp(theme: AppTheme.dark, home: page));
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

  bool enabled(WidgetTester t, String button) =>
      t.widget<FilledButton>(find.widgetWithText(FilledButton, button)).onPressed != null;

  Finder inDialog(Finder what) => find.descendant(of: find.byType(AlertDialog), matching: what);

  Map<String, dynamic> body(String method, String path) =>
      jsonDecode(backend.sent(method, path).last.body) as Map<String, dynamic>;

  group('Bestand korrigieren', () {
    const path = '/products/1/correct';
    List<Object?> quantities() => [for (final i in backend.inventory) i['quantity']];
    setUp(() => backend
      ..version = '1.0.4'
      ..addProduct(code, 'Butter', brand: 'Hof')
      ..stockUp(1, 2, '2031-05-01')
      ..stockUp(1, 3, '2031-08-01'));

    testWidgets('bucht die Differenz und zeigt vorher, was passiert', (t) async {
      await openProduct(t, 'Hof Butter');
      await tap(t, find.text('Korrigieren'));
      expect(find.text('Wie viel Hof Butter ist wirklich da?'), findsOneWidget);
      expect(find.text('So viel steht schon in FoodStock.'), findsOneWidget);
      await tap(t, find.text('Nachgezählt'));
      expect(enabled(t, 'Korrigieren'), isFalse, reason: 'nichts geändert');
      await tap(t, inDialog(find.byTooltip('Weniger')));
      await tap(t, inDialog(find.byTooltip('Weniger')).first);
      expect(find.text('Von 5 auf 3 Stück, also 2 weniger.'), findsOneWidget);
      await t.enterText(inDialog(find.byType(TextField)), ' ab ');
      await t.pump();
      expect(enabled(t, 'Korrigieren'), isFalse, reason: 'Grund zu kurz für das Backend');
      await t.enterText(inDialog(find.byType(TextField)), 'Schimmel');
      await t.pump();
      expect(backend.sent('POST', path), isEmpty);
      await tap(t, find.widgetWithText(FilledButton, 'Korrigieren'));

      expect(body('POST', path), containsPair('quantity_delta', -2));
      expect(body('POST', path), containsPair('reason', 'Schimmel'));
      expect(find.text('Bestand korrigiert: von 5 auf 3 Stück.'), findsOneWidget);
      expect(find.text('Aktuell 3 Stück im Bestand'), findsOneWidget);
      await tap(t, find.byType(BackButton));
      expect(find.text('3 Stück'), findsOneWidget, reason: 'Liste neu geladen');
    });

    group('nach unten', () {
      final correct = find.widgetWithText(FilledButton, 'Korrigieren');
      Future<void> less(WidgetTester t, int by) async {
        await tap(t, find.text('Korrigieren'));
        for (var i = 0; i < by; i++) {
          await tap(t, inDialog(find.byTooltip('Weniger')).first);
        }
        await tap(t, find.text('Nachgezählt'));
      }

      /// Die Knöpfe einer Packung. Ganz oben stehen die für die gezählte Menge.
      Finder button(String label, int row) => inDialog(find.byTooltip(label)).at(row + 1);

      testWidgets('fragt, welche Packungen fehlen, und schlägt das früheste MHD vor', (t) async {
        backend
          ..stockUp(1, 1, '2031-08-01')
          ..stockUp(1, 2, '2031-08-01', location: 2)
          ..stockUp(1, 1, null);
        await openProduct(t, 'Hof Butter');
        await less(t, 3);
        expect(find.text('Welche 3 fehlen?'), findsOneWidget);
        expect(find.text('MHD 01.05.2031'), findsOneWidget);
        expect(find.text('MHD 01.08.2031'), findsNWidgets(2), reason: 'je Lagerort eine Zeile');
        expect(find.text('4 Stück'), findsOneWidget, reason: 'zwei gleiche Einträge zusammen');
        expect(find.text('Kühlschrank, 2 Stück'), findsOneWidget);
        expect(find.text('ohne MHD'), findsOneWidget);
        expect(find.text('Ausgewählt: 3 von 3'), findsOneWidget);
        expect(enabled(t, 'Korrigieren'), isTrue);

        await tap(t, button('Weniger', 0));
        expect(find.text('Ausgewählt: 2 von 3'), findsOneWidget);
        expect(enabled(t, 'Korrigieren'), isFalse);
        await tap(t, button('Mehr', 2));
        await tap(t, button('Mehr', 2));
        expect(find.text('Ausgewählt: 4 von 3'), findsOneWidget);
        expect(enabled(t, 'Korrigieren'), isFalse);
        await tap(t, button('Weniger', 1));
        await tap(t, correct);
        expect(body('POST', path)['quantity_delta'], -3);
        expect(body('POST', path)['packages'], [
          {'inventory_id': 1, 'quantity': 1},
          {'inventory_id': 4, 'quantity': 2},
        ]);
        expect(quantities(), [1, 3, 1, 0, 1]);
        expect(find.text('Aktuell 6 Stück im Bestand'), findsOneWidget);
        expect(find.textContaining('stehen noch'), findsNothing);
      });

      testWidgets('eine andere Menge schlägt neu vor, mehr als da ist geht nicht', (t) async {
        await openProduct(t, 'Hof Butter');
        await less(t, 1);
        expect(find.text('Welche fehlt?'), findsOneWidget);
        await tap(t, button('Weniger', 0));
        await tap(t, button('Mehr', 1));
        await tap(t, inDialog(find.byTooltip('Weniger')).first);
        await tap(t, correct);
        expect(body('POST', path)['packages'], [
          {'inventory_id': 1, 'quantity': 2},
        ]);

        await less(t, 1);
        final plus = find.ancestor(of: inDialog(find.byIcon(Icons.add)).last, matching: find.byType(IconButton));
        VoidCallback? more() => t.widget<IconButton>(plus).onPressed;
        expect(find.text('Welche fehlt?'), findsNothing, reason: 'nur noch eine Packung da');
        expect(more(), isNotNull);
      });

      for (final (name, by, expected) in [
        ('alles', 5, [(1, 2), (2, 3)]),
        ('nur ein Eintrag', 2, [(2, 2)]),
        ('lauter gleiche', 2, [(1, 1), (2, 1)]),
      ]) {
        testWidgets('$name: keine Frage, genannt werden die Packungen trotzdem', (t) async {
          if (name == 'nur ein Eintrag') backend.inventory.first['quantity'] = 0;
          if (name == 'lauter gleiche') {
            backend.inventory.first['quantity'] = 1;
            backend.inventory.last['expiration_date'] = '2031-05-01';
          }
          await openProduct(t, 'Hof Butter');
          await less(t, by);
          expect(find.textContaining('fehlen?'), findsNothing);
          expect(find.textContaining('Ausgewählt'), findsNothing);
          await tap(t, correct);
          final sent = body('POST', path)['packages'] as List;
          expect([for (final p in sent) (p['inventory_id'], p['quantity'])], expected);
          expect(find.textContaining('Bestand korrigiert: von'), findsOneWidget);
        });
      }

      testWidgets('eine Packung ist inzwischen weg: neu laden und noch einmal fragen', (t) async {
        await openProduct(t, 'Hof Butter');
        await less(t, 1);
        backend.inventory.first['quantity'] = 0;
        await tap(t, correct);
        expect(find.textContaining('Diese Packung ist nicht mehr im Bestand\nDer Bestand ist neu geladen.'),
            findsOneWidget);
        expect(find.text('Von 3 auf 4 Stück, also 1 mehr, ohne MHD.'), findsOneWidget);
        expect(find.text('Welche fehlt?'), findsNothing);
        for (var i = 0; i < 2; i++) {
          await tap(t, inDialog(find.byTooltip('Weniger')).first);
        }
        await tap(t, correct);
        expect(find.text('Bestand korrigiert: von 3 auf 2 Stück.'), findsOneWidget);
        expect(quantities(), [0, 2]);
      });

      testWidgets('gerade beschäftigt: dieselbe Korrektur noch einmal', (t) async {
        backend.stockUp(1, 3, '2031-08-01');
        await openProduct(t, 'Hof Butter');
        await less(t, 2);
        backend.answers[path] = (503, {'detail': 'Das Produkt wird gerade an anderer Stelle geändert.'});
        await tap(t, correct);
        expect(find.textContaining('an anderer Stelle geändert.\nOb die Korrektur'), findsOneWidget);
        expect(find.text('2 × MHD 01.05.2031'), findsOneWidget);
        backend.answers.clear();
        await tap(t, find.text('Erneut versuchen'));
        final [first, second] = [for (final r in backend.sent('POST', path)) r.body];
        expect(second, first);
        expect(find.text('Bestand korrigiert: von 8 auf 6 Stück.'), findsOneWidget);
      });

      testWidgets('Server 1.0.3: verringern geht nicht, erhöhen schon', (t) async {
        backend.version = '1.0.3';
        await openProduct(t, 'Hof Butter');
        await less(t, 1);
        expect(find.text('Zum Verringern braucht der Server FoodStock 1.0.4 oder neuer.'), findsOneWidget);
        expect(find.text('So viel steht schon in FoodStock.'), findsOneWidget);
        expect(enabled(t, 'Korrigieren'), isFalse);
        await tap(t, inDialog(find.byTooltip('Mehr')));
        await tap(t, correct);
        expect(body('POST', path)['quantity_delta'], 1);
        expect(body('POST', path).containsKey('packages'), isFalse);
        expect(find.text('Aktuell 6 Stück im Bestand'), findsOneWidget);
      });

      test('an einen Server, der die Packungen übersieht, geht nichts', () async {
        backend.version = '1.0.3';
        await expectLater(
            ProductService().correctStock(1, delta: -1, reason: 'Test', operationId: const Uuid().v4()),
            throwsA(isA<FoodStockApiException>().having((e) => e.message, 'Grund', contains('FoodStock 1.0.4'))));
        expect(backend.sent('POST', path), isEmpty);
      });
    });

    group('stehen mehr Packungen da als gezählt sind', () {
      // So hinterlässt es eine Korrektur mit einem Server bis 1.0.3.
      setUp(() {
        backend.stockUp(1, 2, null);
        backend.inventory.last['status'] = 'missing';
      });

      testWidgets('lässt es sich mit derselben Menge richtigstellen', (t) async {
        await show(t, const ProductListPage());
        expect(find.textContaining('Unter „Bestand“ stehen 2 Stück zu viel. Bitte korrigieren.'), findsOneWidget);
        await openProduct(t, 'Hof Butter');
        expect(find.text('Aktuell 3 Stück im Bestand'), findsOneWidget);
        await tap(t, find.text('Korrigieren'));
        await tap(t, find.text('Nachgezählt'));
        expect(find.text('So viel steht schon in FoodStock, unter „Bestand“ aber noch 5 Stück.'), findsOneWidget);
        expect(find.text('Welche 2 fehlen?'), findsOneWidget);
        await tap(t, find.widgetWithText(FilledButton, 'Korrigieren'));
        expect(body('POST', path)['quantity_delta'], 0);
        expect(quantities(), [0, 3, 0]);
        expect(find.text('Die fehlenden Packungen sind ausgetragen. Es bleiben 3 Stück.'), findsOneWidget);
        expect(find.textContaining('stehen noch'), findsNothing);
      });

      testWidgets('auch mit einer größeren Menge, dann kommt keine Packung dazu', (t) async {
        await openProduct(t, 'Hof Butter');
        expect(find.textContaining('stehen noch 5 Stück. FoodStock weiß nicht, welche Packungen davon fehlen.'),
            findsOneWidget);
        await tap(t, find.text('Korrigieren'));
        expect(find.textContaining('Mit „Korrigieren“ kannst du sie austragen.'), findsOneWidget);
        await tap(t, inDialog(find.byTooltip('Mehr')).first);
        await tap(t, find.text('Nachgezählt'));
        expect(find.text('Von 3 auf 4 Stück, also 1 mehr. Unter „Bestand“ stehen noch 5 Stück.'), findsOneWidget);
        expect(find.text('Welche fehlt?'), findsOneWidget);
        await tap(t, find.widgetWithText(FilledButton, 'Korrigieren'));
        expect(body('POST', path)['quantity_delta'], 1);
        expect(quantities(), [1, 3, 0]);
      });

      testWidgets('mit Server 1.0.3 bleibt es beim Hinweis', (t) async {
        backend.version = '1.0.3';
        await openProduct(t, 'Hof Butter');
        await tap(t, find.text('Korrigieren'));
        expect(find.text('So viel steht schon in FoodStock.'), findsOneWidget);
        expect(find.textContaining('fehlen?'), findsNothing);
        await tap(t, find.text('Abbrechen'));
        expect(find.textContaining('stehen noch 5 Stück.'), findsOneWidget);
        expect(find.textContaining('austragen'), findsNothing);
        await tap(t, find.byType(BackButton));
        expect(find.textContaining('zu viel'), findsNothing);
      });
    });

    testWidgets('rechnet mit dem Bestand vom Server, nicht mit der alten Liste', (t) async {
      await openProduct(t, 'Hof Butter');
      backend.stockUp(1, 4, null);
      await tap(t, find.text('Korrigieren'));
      await tap(t, inDialog(find.byTooltip('Mehr')));
      expect(find.text('Von 9 auf 10 Stück, also 1 mehr, ohne MHD.'), findsOneWidget);
      await tap(t, find.text('Nachgezählt'));
      await tap(t, find.widgetWithText(FilledButton, 'Korrigieren'));
      expect(body('POST', path)['quantity_delta'], 1);
      expect(find.text('Aktuell 10 Stück im Bestand'), findsOneWidget);
      expect(find.textContaining('Unter „Bestand“ stehen noch'), findsNothing);
    });

    testWidgets('meldet, wenn während der Eingabe jemand anderes bucht', (t) async {
      await openProduct(t, 'Hof Butter');
      await tap(t, find.text('Korrigieren'));
      await tap(t, inDialog(find.byTooltip('Mehr')));
      await tap(t, find.text('Nachgezählt'));
      backend.inventory.first['quantity'] = 1;
      await tap(t, find.widgetWithText(FilledButton, 'Korrigieren'));
      expect(find.textContaining('Inzwischen wurde noch etwas gebucht, jetzt sind es 5 Stück.'), findsOneWidget);
    });

    testWidgets('nach verlorener Antwort wird dieselbe Korrektur wiederholt, gebucht wird einmal', (t) async {
      await openProduct(t, 'Hof Butter');
      await tap(t, find.text('Korrigieren'));
      await tap(t, inDialog(find.byTooltip('Weniger')));
      await tap(t, find.text('Weggeworfen'));
      backend.loseAnswerFor = path;
      await tap(t, find.widgetWithText(FilledButton, 'Korrigieren'));
      expect(find.textContaining('bucht sie nicht doppelt'), findsOneWidget);
      expect(inDialog(find.byTooltip('Weniger')), findsNothing, reason: 'Menge und Packungen stehen jetzt fest');
      expect(find.text('1 × MHD 01.05.2031'), findsOneWidget);
      expect(t.widget<TextField>(inDialog(find.byType(TextField))).readOnly, isTrue);
      await tap(t, find.text('Erneut versuchen'));

      final sent = backend.sent('POST', path);
      expect(sent, hasLength(2));
      expect(sent[1].body, sent[0].body);
      expect(quantities(), [1, 3]);
      expect(find.text('Aktuell 4 Stück im Bestand'), findsOneWidget);

      // Die nächste Korrektur ist eine neue Buchung.
      await tap(t, find.text('Korrigieren'));
      await tap(t, inDialog(find.byTooltip('Weniger')));
      await tap(t, find.text('Weggeworfen'));
      await tap(t, find.widgetWithText(FilledButton, 'Korrigieren'));
      expect(body('POST', path)['client_operation_id'], isNot(jsonDecode(sent[0].body)['client_operation_id']));
      expect(find.text('Aktuell 3 Stück im Bestand'), findsOneWidget);
    });

    testWidgets('Abbruch nach verlorener Antwort zeigt den wirklichen Bestand', (t) async {
      await openProduct(t, 'Hof Butter');
      await tap(t, find.text('Korrigieren'));
      await tap(t, inDialog(find.byTooltip('Weniger')));
      await tap(t, find.text('Weggeworfen'));
      backend.loseAnswerFor = path;
      await tap(t, find.widgetWithText(FilledButton, 'Korrigieren'));
      await tap(t, find.text('Abbrechen'));
      expect(find.text('Aktuell 4 Stück im Bestand'), findsOneWidget);
    });

    testWidgets('ohne Verbindung geht es gar nicht erst los', (t) async {
      await openProduct(t, 'Hof Butter');
      backend.offline = true;
      await tap(t, find.text('Korrigieren'));
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.textContaining('nicht erreichbar'), findsOneWidget);
    });

    group('mit wartenden Buchungen', () {
      Future<void> bookOffline({bool take = false}) async {
        final id = const Uuid().v4();
        backend.offline = true;
        await Outbox().book(PendingBooking(
            server: ApiConfig.baseUrl, createdAt: DateTime.now(), addId: take ? null : id, takeId: take ? id : null, //
            productId: 1, barcode: code, name: 'Butter', quantity: 2));
        await Outbox().flush();
      }

      testWidgets('gehen sie zuerst raus, dann zählt der neue Bestand', (t) async {
        await openProduct(t, 'Hof Butter');
        await bookOffline();
        backend.offline = false;
        await tap(t, find.text('Korrigieren'));
        await tap(t, inDialog(find.byTooltip('Weniger')));
        expect(find.text('Von 7 auf 6 Stück, also 1 weniger.'), findsOneWidget);
        await tap(t, find.text('Nachgezählt'));
        await tap(t, find.widgetWithText(FilledButton, 'Korrigieren'));
        expect(find.text('Aktuell 6 Stück im Bestand'), findsOneWidget);
      });

      testWidgets('ohne Verbindung ist Korrigieren und Entfernen gesperrt', (t) async {
        await openProduct(t, 'Hof Butter');
        await bookOffline();
        for (final button in [find.text('Korrigieren'), find.byTooltip('Produkt entfernen')]) {
          await tap(t, button);
          expect(find.byType(AlertDialog), findsNothing);
          expect(find.textContaining('1 Buchung für dieses Produkt ist noch nicht beim Server.'), findsOneWidget);
          expect(find.textContaining('nicht erreichbar'), findsOneWidget);
        }
      });

      testWidgets('eine abgelehnte sperrt, bis sie geklärt ist, aber nur ihr Produkt', (t) async {
        backend.addProduct('96385074', 'Reis');
        await openProduct(t, 'Hof Butter');
        await bookOffline(take: true);
        backend
          ..offline = false
          ..answers['/products/1/consume'] = (422, {'detail': 'Menge ungültig'});
        await tap(t, find.text('Korrigieren'));
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.textContaining('Menge ungültig'), findsOneWidget);
        expect(find.textContaining('Tippe auf der Startseite auf die wartenden Buchungen'), findsOneWidget);

        await tap(t, find.byType(BackButton));
        await tap(t, find.text('Reis'));
        await tap(t, find.text('Korrigieren'));
        expect(find.byType(AlertDialog), findsOneWidget);
        await tap(t, find.text('Abbrechen'));
        await tap(t, find.byType(BackButton));

        await Outbox().discard(Outbox().waiting.single);
        backend.answers.clear();
        await tap(t, find.text('Hof Butter'));
        await tap(t, find.text('Korrigieren'));
        expect(find.byType(AlertDialog), findsOneWidget);
      });

      testWidgets('zählt auch, was nur über den Barcode dazugehört', (t) async {
        await openProduct(t, 'Hof Butter');
        backend.offline = true;
        await Outbox().book(PendingBooking(
            server: ApiConfig.baseUrl, createdAt: DateTime.now(), addId: const Uuid().v4(), barcode: code, //
            name: 'Irgendwas', quantity: 1));
        await tap(t, find.text('Korrigieren'));
        expect(find.textContaining('1 Buchung für dieses Produkt'), findsOneWidget);
      });
    });

    testWidgets('verlorene Adminrechte: klare Meldung, danach ist der Knopf weg', (t) async {
      await openProduct(t, 'Hof Butter');
      await tap(t, find.text('Korrigieren'));
      await tap(t, inDialog(find.byTooltip('Weniger')));
      await tap(t, find.text('Weggeworfen'));
      backend.admin = false;
      await tap(t, find.widgetWithText(FilledButton, 'Korrigieren'));
      expect(find.text('Das dürfen nur Administratoren.'), findsOneWidget);
      await tap(t, find.text('Abbrechen'));
      expect(find.text('Korrigieren'), findsNothing);
      expect(find.byTooltip('Produkt entfernen'), findsNothing);
      expect(find.text('Aktuell 5 Stück im Bestand'), findsOneWidget);
    });
  });

  testWidgets('Produkt entfernen und zurückholen', (t) async {
    backend
      ..addProduct(code, 'Butter', brand: 'Hof')
      ..addProduct('96385074', 'Reis')
      ..stockUp(1, 5, '2031-05-01');
    await openProduct(t, 'Hof Butter');
    await tap(t, find.byTooltip('Produkt entfernen'));
    expect(find.text('„Hof Butter“ entfernen?'), findsOneWidget);
    expect(find.textContaining('noch 5 Stück eingelagert'), findsOneWidget);
    await tap(t, find.text('Abbrechen'));
    expect(backend.sent('DELETE', '/products/1'), isEmpty);
    await tap(t, find.byTooltip('Produkt entfernen'));
    await tap(t, find.text('Entfernen'));
    expect(backend.sent('DELETE', '/products/1'), hasLength(1));
    expect(find.text('Hof Butter'), findsNothing);
    expect(find.text('Reis'), findsOneWidget);

    await tap(t, find.byType(PopupMenuButton<void>));
    await tap(t, find.text('Entfernte Produkte'));
    expect(find.text('Hof Butter'), findsOneWidget);
    expect(find.text('Reis'), findsNothing);
    await tap(t, find.text('Zurückholen'));
    expect(find.text('Hof Butter ist wieder da'), findsOneWidget);
    expect(find.text('Keine entfernten Produkte.'), findsOneWidget);
    // Nur diese beiden Felder, sonst gingen andere Angaben verloren.
    expect(body('PATCH', '/products/1'), {'name': 'Butter', 'active': true});
    await tap(t, find.byType(BackButton));
    expect(find.text('Hof Butter'), findsOneWidget);
  });

  testWidgets('ohne Bestand kommt beim Entfernen kein Hinweis darauf', (t) async {
    backend.addProduct(code, 'Tee');
    await openProduct(t, 'Tee');
    await tap(t, find.byTooltip('Produkt entfernen'));
    expect(find.textContaining('eingelagert'), findsNothing);
    expect(find.textContaining('Entfernte Produkte'), findsOneWidget);
  });

  group('Verlauf', () {
    test('Zeiten: mit und ohne Zeitzone dieselbe Ortszeit', () {
      final expected = DateTime.utc(2026, 7, 1, 22, 30).toLocal();
      for (final text in ['2026-07-01T22:30:00', '2026-07-01T22:30:00+00:00', '2026-07-02T00:30:00+02:00']) {
        expect(localTime(text), expected);
        expect(localTime(text).isUtc, isFalse);
      }
    });

    testWidgets('neueste zuerst, deutsch, mit Marke, durchsuchbar', (t) async {
      String utc(DateTime local) => local.toUtc().toIso8601String().replaceFirst('Z', '');
      final now = DateTime.now();
      backend
        ..version = '1.0.4'
        ..addProduct(code, 'Butter', brand: 'Hof')
        ..addProduct('96385074', 'Reis')
        ..log(1, 'added', 3, 'eingelagert', at: utc(DateTime(2026, 7, 1, 9, 5)), until: '2031-08-05')
        ..log(2, 'consumed', -1, 'geöffnet', at: utc(DateTime(now.year, now.month, now.day, 0, 1)), user: 'kind')
        ..log(1, 'consumed', -2, 'verbraucht', at: utc(DateTime(now.year, now.month, now.day, 0, 2)))
        ..log(1, 'corrected', -4, 'Schimmel',
            at: utc(DateTime(now.year, now.month, now.day, 0, 2)), until: '2031-05-01')
        ..log(1, 'umgelagert', 0, null, at: utc(DateTime(2026, 7, 1, 9, 4)));
      await show(t, const HistoryPage());
      t.view.physicalSize = const Size(1080, 2600); // Damit alle Zeilen aufgebaut sind.
      await t.pumpAndSettle();
      double y(String text) => t.getTopLeft(find.text(text, skipOffstage: false)).dy;
      final order = [
        'Heute',
        'Korrigiert von test, 00:02\nMHD 01.05.2031\nGrund: Schimmel',
        'Verbraucht von test, 00:02',
        'Verbraucht von kind, 00:01\nGrund: geöffnet',
        '01.07.2026',
        'Eingelagert von test, 09:05\nMHD 05.08.2031',
        'umgelagert von test, 09:04',
      ].map(y).toList();
      expect(order, [...order]..sort());
      expect(find.text('−4 Stück'), findsOneWidget);
      expect(find.text('+3 Stück', skipOffstage: false), findsOneWidget);
      expect(find.text('Hof Butter', skipOffstage: false), findsNWidgets(4));

      await t.enterText(find.byType(TextField), 'reis');
      await t.pumpAndSettle();
      expect(find.text('Reis'), findsOneWidget);
      expect(find.text('Hof Butter'), findsNothing);
      await t.enterText(find.byType(TextField), 'HOF');
      await t.pumpAndSettle();
      expect(find.text('Hof Butter', skipOffstage: false), findsNWidgets(4));
      await t.enterText(find.byType(TextField), 'xyz');
      await t.pumpAndSettle();
      expect(find.text('Kein Treffer.'), findsOneWidget);
    });

    group('Rückgängig', () {
      final button = find.widgetWithText(TextButton, 'Rückgängig');
      setUp(() => backend
        ..version = '1.0.5'
        ..addProduct(code, 'Butter', brand: 'Hof')
        ..log(1, 'added', 5, 'eingelagert', at: '2026-01-01T10:00:00')
        ..log(1, 'consumed', -1, 'verbraucht', at: '2026-01-01T11:00:00', until: '2031-01-01')
        ..log(1, 'consumed', -2, 'verbraucht', at: '2026-01-01T12:00:00', until: '2031-01-01')
        ..log(1, 'consumed', -1, 'verbraucht', at: '2026-01-01T12:00:00', until: '2031-02-02'));

      testWidgets('ein Knopf je Auslagerung, nimmt sie als Ganzes zurück', (t) async {
        await show(t, const HistoryPage());
        t.view.physicalSize = const Size(1080, 3600); // Damit alle Zeilen aufgebaut sind.
        await t.pumpAndSettle();
        expect(button, findsNWidgets(2));
        await t.tap(button.first);
        await t.pumpAndSettle();
        expect(find.textContaining('Hof Butter: Der Bestand steigt von 0 auf 3 Stück.'), findsOneWidget);
        await tap(t, find.text('Abbrechen'));
        expect(backend.sent('POST', '/transactions/3/undo'), isEmpty);

        await t.tap(button.first);
        await t.pumpAndSettle();
        await tap(t, find.text('Zurücklegen'));
        expect(backend.sent('POST', '/transactions/3/undo'), hasLength(1));
        expect(find.text('Hof Butter zurückgelegt. Bestand: 3 Stück'), findsOneWidget);
        expect(button, findsOneWidget, reason: 'Nur die andere Auslagerung ist noch offen.');
        expect(find.textContaining('Rückgängig gemacht'), findsNWidgets(2));
      });

      testWidgets('verlorene Antwort und Ablehnung', (t) async {
        await show(t, const HistoryPage());
        t.view.physicalSize = const Size(1080, 3600);
        await t.pumpAndSettle();
        backend.loseAnswerFor = '/transactions/3/undo';
        await t.tap(button.first);
        await t.pumpAndSettle();
        await tap(t, find.text('Zurücklegen'));
        expect(find.textContaining('bucht nicht doppelt'), findsOneWidget);
        expect(button, findsOneWidget, reason: 'Der neu geladene Verlauf zeigt, dass es angekommen ist.');

        await t.pump(const Duration(seconds: 5)); // Die Meldung verdeckt sonst den Knopf.
        await t.pumpAndSettle();
        const refused = 'Die Fehlmenge aus dieser Auslagerung ist inzwischen ausgeglichen.';
        backend.answers['/transactions/2/undo'] = (409, {'detail': refused});
        await tap(t, button);
        await tap(t, find.text('Zurücklegen'));
        expect(find.text(refused), findsOneWidget);
        expect(t.widget<TextButton>(button).onPressed, isNotNull);
      });

      testWidgets('am Ende der Liste kann ein Teil der Auslagerung fehlen', (t) async {
        backend.transactions.clear();
        for (var i = 0; i < 502; i++) {
          backend.log(1, 'consumed', -1, 'verbraucht', at: i < 3 ? '2026-01-01T10:00:00' : '2026-01-01T12:00:00');
        }
        await show(t, const HistoryPage());
        await t.scrollUntilVisible(find.textContaining('Hier stehen nur'), 4000,
            scrollable: find.byType(Scrollable).last, maxScrolls: 200);
        await t.pumpAndSettle();
        expect(find.textContaining('Hier stehen nur'), findsOneWidget);
        expect(button, findsOneWidget, reason: 'nur unter den vollständig gezeigten Zeilen von 12 Uhr');
      });

      testWidgets('ein älterer Server kann es nicht', (t) async {
        backend
          ..version = '1.0.4'
          ..transactions.clear()
          ..log(1, 'consumed', -1, 'verbraucht');
        await show(t, const HistoryPage());
        expect(find.textContaining('Verbraucht'), findsOneWidget);
        expect(button, findsNothing);
      });
    });

    testWidgets('sagt, wenn ältere Buchungen fehlen', (t) async {
      backend.addProduct(code, 'Tee');
      for (var i = 0; i < 501; i++) {
        backend.log(1, 'added', 1, 'eingelagert');
      }
      await show(t, const HistoryPage());
      await t.enterText(find.byType(TextField), 'xyz');
      await t.pumpAndSettle();
      expect(find.text('Hier stehen nur die letzten 500 Buchungen.'), findsOneWidget);
    });

    testWidgets('leer und ohne Rechte', (t) async {
      await show(t, const HistoryPage());
      expect(find.text('Noch keine Buchungen.'), findsOneWidget);
      backend.admin = false;
      await show(t, HistoryPage(key: UniqueKey()));
      expect(find.text('Das dürfen nur Administratoren.'), findsOneWidget);
    });
  });

  group('Benutzer', () {
    const password = 'zwölf Zeichen!';
    void addUser(String name, {String role = 'user', bool active = true}) => backend.users.add({
          'id': backend.users.length + 1, 'username': name, 'role': role, 'active': active, //
          'created_at': '2026-01-01T00:00:00',
        });

    testWidgets('anlegen: prüft wie das Backend, Passwort bleibt verdeckt', (t) async {
      addUser('kind');
      await show(t, const UsersPage());
      await tap(t, find.text('Neuer Benutzer'));
      final name = find.widgetWithText(TextFormField, 'Benutzername');
      final secret = find.widgetWithText(TextFormField, 'Passwort');
      EditableText field() => t.widget(find.descendant(of: secret, matching: find.byType(EditableText)));
      expect(field().controller.text, isEmpty);
      expect(field().obscureText, isTrue);
      expect((field().autocorrect, field().enableSuggestions), (false, false));

      await t.enterText(name, 'Jürgen');
      await t.enterText(secret, 'elf Zeichen');
      await tap(t, find.text('Anlegen'));
      expect(find.textContaining('ohne Umlaute'), findsOneWidget);
      expect(find.text('Mindestens 12 Zeichen, bisher 11'), findsOneWidget);
      expect(backend.sent('POST', '/users'), isEmpty);

      await t.enterText(name, 'kind');
      await t.enterText(secret, password);
      await tap(t, find.text('Anlegen'));
      expect(find.text('Benutzername existiert bereits'), findsOneWidget);
      await t.enterText(name, 'oma');
      await tap(t, find.text('Anlegen'));
      expect(body('POST', '/users'), {'username': 'oma', 'password': password, 'role': 'user'});
      expect(find.text('oma kann sich jetzt anmelden'), findsOneWidget);
      expect(find.text('oma'), findsOneWidget, reason: 'Liste neu geladen');
    });

    testWidgets('Administrator anlegen', (t) async {
      await show(t, const UsersPage());
      await tap(t, find.text('Neuer Benutzer'));
      await t.enterText(find.widgetWithText(TextFormField, 'Benutzername'), 'papa');
      await t.enterText(find.widgetWithText(TextFormField, 'Passwort'), password);
      await tap(t, inDialog(find.byType(Switch)));
      await tap(t, find.text('Anlegen'));
      expect(body('POST', '/users')['role'], 'admin');
    });

    testWidgets('Rolle, Sperre und Passwort ändern', (t) async {
      addUser('kind');
      await show(t, const UsersPage());
      Future<void> choose(String action) async {
        await tap(t, find.text('kind'));
        await tap(t, find.text(action));
      }

      await choose('Zum Administrator machen');
      await tap(t, find.text('Abbrechen'));
      expect(backend.sent('PATCH', '/users/2'), isEmpty);
      await choose('Zum Administrator machen');
      await tap(t, find.text('Rechte geben'));
      expect(body('PATCH', '/users/2'), {'role': 'admin'});
      expect(find.text('Administrator'), findsNWidgets(2));
      await choose('Administratorrechte entziehen');
      expect(body('PATCH', '/users/2'), {'role': 'user'});

      await choose('Sperren');
      await tap(t, find.widgetWithText(FilledButton, 'Sperren'));
      expect(body('PATCH', '/users/2'), {'active': false});
      expect(find.text('Benutzer, gesperrt'), findsOneWidget);
      await choose('Entsperren');
      expect(body('PATCH', '/users/2'), {'active': true});

      await choose('Neues Passwort');
      expect(find.widgetWithText(TextFormField, 'Benutzername'), findsNothing);
      await t.enterText(find.widgetWithText(TextFormField, 'Passwort'), password);
      await tap(t, find.text('Speichern'));
      expect(body('PATCH', '/users/2'), {'password': password});
    });

    testWidgets('sich selbst kann man nicht sperren oder herabstufen', (t) async {
      addUser('papa', role: 'admin');
      await show(t, const UsersPage());
      await tap(t, find.text('test (du)'));
      expect(find.textContaining('Das bist du.'), findsOneWidget);
      expect(find.text('Neues Passwort'), findsOneWidget);
      expect(find.text('Sperren'), findsNothing);
      expect(find.text('Administratorrechte entziehen'), findsNothing);
    });

    testWidgets('Fehler beim Ändern wird gemeldet, die Liste bleibt', (t) async {
      addUser('kind');
      await show(t, const UsersPage());
      await tap(t, find.text('kind'));
      backend.failFor = '/users/2';
      await tap(t, find.text('Zum Administrator machen'));
      await tap(t, find.text('Rechte geben'));
      expect(find.textContaining('nicht erreichbar'), findsOneWidget);
      expect(find.text('Benutzer'), findsNWidgets(2), reason: 'Überschrift und Rolle, nichts geändert');
    });
  });

  group('Einstellungen', () {
    testWidgets('Administrator: Benutzer, Rolle und Wege zur Verwaltung', (t) async {
      await show(t, SettingsPage(active: true, onLogout: () {}));
      expect(find.text('Angemeldet als test'), findsOneWidget);
      expect(find.text('Administrator'), findsOneWidget);
      await tap(t, find.text('Änderungsverlauf'));
      expect(find.byType(HistoryPage), findsOneWidget);
      await tap(t, find.byType(BackButton));
      await tap(t, find.text('Benutzer'));
      expect(find.byType(UsersPage), findsOneWidget);
    });

    testWidgets('normaler Benutzer sieht nichts, was er nicht darf', (t) async {
      backend
        ..admin = false
        ..addProduct(code, 'Tee');
      await show(t, SettingsPage(active: true, onLogout: () {}));
      expect(find.text('Angemeldet als test'), findsOneWidget);
      expect(find.text('Benutzer'), findsOneWidget, reason: 'nur die Rolle');
      expect(find.text('Änderungsverlauf'), findsNothing);
      await openProduct(t, 'Tee');
      expect(find.text('Korrigieren'), findsNothing);
      expect(find.byTooltip('Produkt entfernen'), findsNothing);
      await tap(t, find.byType(BackButton));
      expect(find.byType(PopupMenuButton<void>), findsNothing);
    });

    testWidgets('geänderte Rolle gilt, sobald die Seite wieder offen ist', (t) async {
      Widget page(bool active) => SettingsPage(active: active, onLogout: () {});
      await show(t, page(true));
      backend.admin = false;
      await t.pumpWidget(MaterialApp(home: page(false)));
      await t.pumpWidget(MaterialApp(home: page(true)));
      await t.pumpAndSettle();
      expect(find.text('Änderungsverlauf'), findsNothing);
    });
  });

  test('Anmelden lädt die Rolle, Abmelden vergisst sie', () async {
    final auth = AuthService();
    await auth.login('test', 'geheim');
    expect(AuthService.isAdmin, isTrue);
    await auth.logout();
    expect(AuthService.user.value, isNull);
    expect(AuthService.isAdmin, isFalse);
    // Antwortet der Server darauf nicht, gilt die Anmeldung trotzdem.
    backend.failFor = '/auth/me';
    backend.meStatus = 500;
    await auth.login('test', 'geheim');
    expect(auth.hasToken, isTrue);
    expect(AuthService.isAdmin, isFalse);
  });
}
