import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/core/app_theme.dart';
import 'package:foodstockmobile/models/pending_booking.dart';
import 'package:foodstockmobile/scan/barcode_vote.dart';
import 'package:foodstockmobile/scan/scan_camera.dart';
import 'package:foodstockmobile/scan/scan_engine.dart';
import 'package:foodstockmobile/services/api_config.dart';
import 'package:foodstockmobile/services/auth_service.dart';
import 'package:foodstockmobile/services/foodstock_api_client.dart';
import 'package:foodstockmobile/services/offline_cache.dart';
import 'package:foodstockmobile/services/outbox.dart';
import 'package:foodstockmobile/ui/history_page.dart';
import 'package:foodstockmobile/ui/inventory_list.dart';
import 'package:foodstockmobile/ui/product_list.dart';
import 'package:foodstockmobile/ui/product_page.dart';
import 'package:foodstockmobile/ui/read_barcode_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_backend.dart';
import 'scan/fakes.dart';

/// „Barcodes“ und „Zusammenführen“ auf der Produktseite.
void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;

  const bottle = '4006381333931', six = '4006381333948', crate = '4006381333955', rice = '96385074';
  const mergeButton = 'Mit anderem Produkt zusammenführen';
  late FakeBackend backend;
  late FakeHardware hw;
  late FakeRecognizer ocr;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    backend = FakeBackend()
      ..version = '1.0.7'
      ..addProduct(bottle, 'Cola', brand: 'Hof')
      ..addProduct(rice, 'Reis')
      ..addBarcode(1, six, 6);
    hw = FakeHardware();
    ocr = FakeRecognizer();
    ReadBarcodePage.createEngine = () => ScanEngine(camera: ScanCamera(hw.create), recognizer: ocr);
    addTearDown(() => ReadBarcodePage.createEngine = ScanEngine.new);
  });

  Future<void> show(WidgetTester t, Widget page, {double text = 1.15, ThemeData? theme}) async {
    t.view
      ..physicalSize = const Size(1080, 2094)
      ..devicePixelRatio = 3;
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    FoodStockApiClient().setAccessToken('test');
    await AuthService().loadUser();
    addTearDown(() => AuthService.user.value = null);
    await t.pumpWidget(MaterialApp(theme: theme, home: page));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder what) async {
    await t.ensureVisible(what.last);
    await t.pumpAndSettle();
    await t.tap(what.last);
    await t.pumpAndSettle();
  }

  Future<void> openBarcodes(WidgetTester t, {String name = 'Hof Cola', double text = 1.15, ThemeData? theme}) async {
    await show(t, const ProductListPage(), text: text, theme: theme);
    await tap(t, find.text(name));
    await tap(t, find.text('Barcodes'));
  }

  /// Öffnet die Kameraseite. Solange sie offen ist, kommt `pumpAndSettle` nicht zur Ruhe.
  Future<void> openCamera(WidgetTester t) async {
    await t.ensureVisible(find.text('Barcode hinzufügen'));
    await t.pumpAndSettle();
    await t.tap(find.text('Barcode hinzufügen'));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> frames(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      hw.frame();
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.pumpAndSettle();
  }

  Future<void> type(WidgetTester t, String code) async {
    await openCamera(t);
    await t.enterText(find.widgetWithText(TextField, 'Oder von Hand eingeben'), code);
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
  }

  /// Antwort auf „Wie viele Stück sind in einer Packung?“.
  Future<void> answer(WidgetTester t, int size) async {
    if (find.text('$size').evaluate().isEmpty) await tap(t, find.text('Andere'));
    await tap(t, find.text('$size'));
  }

  List<(Object?, Object?)> extra([int product = 1]) => [
        for (final e in backend.products.firstWhere((p) => p['id'] == product)['extra_barcodes'] as List)
          (e['barcode'], e['package_size']),
      ];
  Finder inDialog(Finder what) => find.descendant(of: find.byType(AlertDialog), matching: what);

  /// Der Knopf mit der Aufschrift [text]. Zwei Finger können ihn im selben Augenblick
  /// auslösen, noch bevor er gesperrt ist. Mit zweimal `tap` lässt sich das nicht nachstellen.
  void pressTwice(WidgetTester t, Finder text) {
    final button = t.widget<ButtonStyleButton>(
        find.ancestor(of: text.last, matching: find.bySubtype<ButtonStyleButton>()).first);
    button.onPressed!();
    button.onPressed!();
  }

  /// Danach löscht die App die Datei vom Bild, und das geht im Test nur in `runAsync`.
  Future<void> confirm(WidgetTester t, {bool twice = false}) async {
    await t.ensureVisible(inDialog(find.text('Zusammenführen')));
    await t.pumpAndSettle();
    twice ? pressTwice(t, inDialog(find.text('Zusammenführen'))) : await t.tap(inDialog(find.text('Zusammenführen')));
    for (var i = 0; i < 5; i++) {
      await t.pump();
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    }
    await t.pumpAndSettle();
  }

  group('Barcodes', () {
    testWidgets('eingeklappt eine Zusammenfassung, offen alle mit ihrer Packungsgröße', (t) async {
      await show(t, const ProductListPage());
      expect(find.text('$bottle und 1 weiterer'), findsOneWidget);
      await t.enterText(find.byType(TextField), six);
      await t.pumpAndSettle();
      expect(find.text('Hof Cola'), findsOneWidget, reason: 'jeder Barcode ist zu finden');
      expect(find.text('Reis'), findsNothing);
      await tap(t, find.text('Hof Cola'));
      expect(find.text('2 Barcodes mit 1 und 6 Stück'), findsOneWidget);
      expect(find.text(six), findsNothing);
      await tap(t, find.text('Barcodes'));
      expect(find.widgetWithText(TextField, 'Hauptbarcode'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Stück pro Packung'), findsOneWidget);
      expect(find.widgetWithText(ListTile, six), findsOneWidget);
      expect(find.text('6 Stück pro Packung'), findsOneWidget);

      // Der Hauptbarcode gehört weiter zum Formular.
      await t.enterText(find.widgetWithText(TextField, 'Hauptbarcode'), six);
      await tap(t, find.text('Speichern'));
      expect(find.text('Der Barcode ist schon ein weiterer Barcode dieses Produkts'), findsOneWidget);
      await t.enterText(find.widgetWithText(TextField, 'Hauptbarcode'), bottle);
      await t.enterText(find.widgetWithText(TextField, 'Stück pro Packung'), '2');
      await tap(t, find.text('Speichern'));
      expect((backend.products[0]['package_size'], backend.products[0]['barcode']), (2, bottle));
      expect(extra(), [(six, 6)]);
    });

    testWidgets('hinzufügen von Hand, Größe ändern, entfernen', (t) async {
      await openBarcodes(t);
      await type(t, '12');
      expect(find.text('Der Barcode ist zu kurz.'), findsOneWidget);
      await t.enterText(find.byType(TextField).last, crate);
      await t.tap(find.byTooltip('Übernehmen'));
      await t.pumpAndSettle();
      expect(find.text('Der Barcode $crate gehört dann zu diesem Produkt.'), findsOneWidget);
      await answer(t, 24);
      expect(extra(), [(six, 6), (crate, 24)]);
      expect(find.text('Barcode $crate hinzugefügt, 24 Stück pro Packung.'), findsOneWidget);
      expect(find.text('3 Barcodes mit 1, 6 und 24 Stück'), findsOneWidget);
      expect(hw.openNow, 0);
      await type(t, '4006381333962');
      await tap(t, find.text('Andere'));
      await tap(t, find.text('Abbrechen'));
      await tap(t, find.text('Abbrechen'));
      expect(extra(), hasLength(2), reason: 'abgebrochen');

      await tap(t, find.byTooltip('Barcode $crate ändern'));
      await tap(t, find.text('Packungsgröße ändern'));
      await t.enterText(inDialog(find.byType(TextField)), '20');
      await t.pump();
      await tap(t, find.text('OK'));
      expect(extra().last, (crate, 20));

      await tap(t, find.byTooltip('Barcode $six ändern'));
      await tap(t, find.text('Entfernen'));
      await tap(t, find.text('Abbrechen'));
      expect(extra(), hasLength(2));
      await tap(t, find.byTooltip('Barcode $six ändern'));
      await tap(t, find.text('Entfernen'));
      expect(find.textContaining('Beim nächsten Scannen ist $six wieder unbekannt.'), findsOneWidget);
      await tap(t, inDialog(find.text('Entfernen')));
      expect(extra(), [(crate, 20)]);
      expect(find.widgetWithText(ListTile, six), findsNothing);
      expect(find.text('Änderungen verwerfen?'), findsNothing);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Produkte'), findsOneWidget, reason: 'nichts davon braucht „Speichern“');
    });

    testWidgets('hinzufügen mit der Kamera: mehrere im Bild sind markiert und lassen sich antippen', (t) async {
      await openBarcodes(t);
      await openCamera(t);
      ocr.nextHits = const [
        BarcodeHit(rice, Rect.fromLTRB(0.05, 0.4, 0.3, 0.45)),
        BarcodeHit(crate, Rect.fromLTRB(0.7, 0.4, 0.95, 0.45)),
      ];
      for (var i = 0; i < 6; i++) {
        hw.frame();
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Barcode antippen oder in die Mitte halten'), findsOneWidget);
      await t.tap(find.bySemanticsLabel('Barcode rechts, $crate'));
      await t.pumpAndSettle();
      await answer(t, 6);
      expect(extra().last, (crate, 6));
      expect(hw.openNow, 0);
    });

    testWidgets('steht keiner in der Mitte und wird keiner angetippt, kommt die Auswahl', (t) async {
      await openBarcodes(t);
      await openCamera(t);
      ocr.nextHits = const [
        BarcodeHit(crate, Rect.fromLTRB(0.05, 0.4, 0.3, 0.45)),
        BarcodeHit(rice, Rect.fromLTRB(0.7, 0.4, 0.95, 0.45)),
      ];
      for (var i = 0; i < 30; i++) {
        if (hw.openNow > 0) hw.frame();
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('2 Barcodes im Bild. Welcher gehört dazu?'), findsOneWidget);
      expect(hw.openNow, 0);
      ocr.nextHits = null;
      await t.tap(find.text('Neu scannen'));
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      ocr.nextBarcode = crate;
      await frames(t);
      expect(hw.openNow, 0, reason: 'die Kamera ist wieder aus');
      await answer(t, 12);
      expect(extra().last, (crate, 12));
      expect(hw.maxOpen, 1);
    });

    testWidgets('nach „Zurück“ zählt kein Barcode mehr, der gerade noch erkannt wird', (t) async {
      await show(t, const ProductListPage());
      await tap(t, find.text('Hof Cola'));
      await t.enterText(find.widgetWithText(TextField, 'Name'), 'Cola Zero');
      await tap(t, find.text('Barcodes'));
      await openCamera(t);
      ocr.nextBarcode = crate;
      hw.frame();
      await t.pump(const Duration(milliseconds: 30));
      await t.tap(find.byTooltip('Back'));
      await t.pump();
      for (var i = 0; i < 3; i++) {
        await t.pump(const Duration(milliseconds: 30));
        expect(hw.openNow, 1, reason: 'die Seite ist noch nicht ganz weg');
        hw.frame();
      }
      await t.pumpAndSettle();
      expect(find.byType(ReadBarcodePage), findsNothing);
      expect(find.byType(ProductPage), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Cola Zero'), findsOneWidget);
      expect(find.textContaining('Wie viele Stück'), findsNothing);
      expect(hw.openNow, 0);
    });

    testWidgets('zweimal im selben Augenblick ausgelöst geschieht alles nur einmal', (t) async {
      await openBarcodes(t);
      await t.ensureVisible(find.text('Barcode hinzufügen'));
      await t.pumpAndSettle();
      pressTwice(t, find.text('Barcode hinzufügen'));
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(ReadBarcodePage, skipOffstage: false), findsOneWidget);
      expect(hw.maxOpen, 1);

      final field = find.widgetWithText(TextField, 'Oder von Hand eingeben');
      await t.enterText(field, crate);
      final submit = t.widget<TextField>(field).onSubmitted!;
      submit(crate);
      submit(crate);
      await t.pumpAndSettle();
      expect(find.byType(ProductPage), findsOneWidget);

      pressTwice(t, find.text('6'));
      await t.pumpAndSettle();
      expect(find.byType(ProductPage), findsOneWidget);
      expect(extra(), [(six, 6), (crate, 6)]);
      expect(backend.sent('POST', '/products/1/barcodes'), hasLength(1));
    });

    testWidgets('einen schon eingetragenen nimmt die App nicht noch einmal', (t) async {
      await openBarcodes(t);
      for (final code in [bottle, six]) {
        await type(t, code);
        expect(find.text('Den Barcode $code hat dieses Produkt schon.'), findsOneWidget);
      }
      expect(backend.sent('POST', '/products/1/barcodes'), isEmpty);
    });

    testWidgets('verlorene Antwort: der zweite Versuch setzt auch eine andere Größe durch', (t) async {
      await openBarcodes(t);
      backend.loseAnswerFor = '/products/1/barcodes';
      await type(t, crate);
      await answer(t, 12);
      expect(find.textContaining('Server nicht erreichbar'), findsOneWidget);
      await type(t, crate);
      await answer(t, 24);
      expect(extra(), [(six, 6), (crate, 24)]);
    });

    testWidgets('inzwischen entfernt: Grund und der neue Stand', (t) async {
      await openBarcodes(t);
      (backend.products[0]['extra_barcodes'] as List).clear();
      await tap(t, find.byTooltip('Barcode $six ändern'));
      await tap(t, find.text('Packungsgröße ändern'));
      await tap(t, find.text('12'));
      expect(find.text('Diesen weiteren Barcode hat das Produkt nicht'), findsOneWidget);
      expect(find.widgetWithText(ListTile, six), findsNothing);
    });

    testWidgets('ohne Administratorrechte nur zum Ansehen', (t) async {
      backend.admin = false;
      await openBarcodes(t);
      expect(find.text('Hauptbarcode, 1 Stück pro Packung'), findsOneWidget);
      expect(find.text('6 Stück pro Packung'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Hauptbarcode'), findsNothing);
      expect(find.byTooltip('Barcode $six ändern'), findsNothing);
      expect(find.text('Barcode hinzufügen'), findsNothing);
      expect(find.text(mergeButton), findsNothing);
    });

    testWidgets('ohne Hauptbarcode reicht ein weiterer für Open Food Facts', (t) async {
      backend
        ..products[0]['barcode'] = null
        ..publicData[six] = {
          'barcode': six, 'name': 'Cola', 'manufacturer': 'Hof', 'category': 'Limo', 'package_size': 6, //
        };
      await show(t, const ProductListPage());
      expect(find.text(six), findsOneWidget);
      await tap(t, find.text('Hof Cola'));
      expect(find.text('$six, 6 Stück pro Packung'), findsOneWidget);
      expect(find.text('Bild aus Open Food Facts holen'), findsOneWidget);
      await tap(t, find.text('Daten aktualisieren'));
      expect(find.text('Kategorie: Limo'), findsOneWidget);
      expect(find.textContaining('Stück pro Packung: '), findsNothing, reason: 'die 6 gehört zum weiteren Barcode');
    });

    testWidgets('mit einem Server bis 1.0.6 sieht die Seite aus wie bisher', (t) async {
      backend = FakeBackend()
        ..version = '1.0.6'
        ..addProduct(bottle, 'Cola', brand: 'Hof');
      await show(t, const ProductListPage());
      expect(find.text(bottle), findsOneWidget);
      await tap(t, find.text('Hof Cola'));
      expect(find.text('Barcodes'), findsNothing);
      expect(find.widgetWithText(TextField, 'Barcode'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Stück pro Packung'), findsOneWidget);
    });
  });

  group('Zusammenführen', () {
    setUp(() => backend
      ..addProduct(crate, 'Cola Kasten', brand: 'Hof', packageSize: 24)
      ..stockUp(1, 3, '2031-05-01')
      ..stockUp(3, 24, '2031-08-01'));

    testWidgets('sagt vorher, was bleibt, was verschwindet und was dazukommt', (t) async {
      await openBarcodes(t);
      await tap(t, find.text(mergeButton));
      expect(find.text('Welches Produkt gehört zu „Hof Cola“ und soll darin aufgehen?'), findsOneWidget);
      expect(find.text('Hof Cola'), findsNothing, reason: 'nicht mit sich selbst');
      await t.enterText(find.byType(TextField).last, 'kasten');
      await t.pumpAndSettle();
      expect(find.text('Reis'), findsNothing);
      for (final last in [false, true]) {
        await tap(t, find.text('Hof Cola Kasten'));
        double y(String text) => t.getTopLeft(inDialog(find.text(text))).dy;
        final order = [
          'Das lässt sich nicht rückgängig machen.', 'Bleibt', 'Hof Cola', 'Verschwindet', 'Hof Cola Kasten', //
        ].map(y).toList();
        expect(order, [...order]..sort());
        expect(find.textContaining('24 Stück kommen dazu, danach sind es 27 Stück.'), findsOneWidget);
        last ? await confirm(t) : await tap(t, find.text('Abbrechen'));
        if (!last) expect(backend.products, hasLength(3));
      }
      expect(backend.products.map((p) => p['name']), ['Cola', 'Reis']);
      expect(extra(), [(six, 6), (crate, 24)]);
      expect(find.text('„Hof Cola Kasten“ ist jetzt hier enthalten. Im Bestand sind 27 Stück.'), findsOneWidget);
      expect(find.text('Aktuell 27 Stück im Bestand', skipOffstage: false), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Hof Cola Kasten'), findsNothing);
      expect(find.text('27 Stück'), findsOneWidget);
    });

    testWidgets('bekommt das gebliebene ein Bild, ist es gleich zu sehen', (t) async {
      backend.products[2].addAll({'image_path': 'products/3.jpg', 'updated_at': 'b'});
      backend.images[3] = base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');
      await openBarcodes(t);
      await tap(t, find.text(mergeButton));
      await tap(t, find.text('Hof Cola Kasten'));
      await confirm(t);
      expect(find.text('Bild entfernen', skipOffstage: false), findsOneWidget);
    });

    testWidgets('gehört ein neuer Barcode zu einem anderen Produkt, wird es angeboten', (t) async {
      backend.products[2]['package_size'] = 1;
      await openBarcodes(t);
      await type(t, crate);
      await answer(t, 24);
      expect(find.textContaining('Der Barcode gehört schon zu „Cola Kasten“. Ist das dasselbe Produkt?'), findsOneWidget);
      await tap(t, find.text('Abbrechen'));
      expect(find.text('Der Barcode gehört schon zu „Cola Kasten“'), findsOneWidget);
      expect(extra(), [(six, 6)]);

      await type(t, crate);
      await answer(t, 24);
      expect(find.text('Wie viele Stück sind in einer Packung?'), findsNothing, reason: 'gerade beantwortet');
      await confirm(t);
      expect(extra(), [(six, 6), (crate, 24)], reason: 'die eben genannte Größe gilt');
      expect(backend.products, hasLength(2));
      expect(find.textContaining('ist jetzt hier enthalten'), findsOneWidget);
      expect(find.text('3 Barcodes mit 1, 6 und 24 Stück'), findsOneWidget);
    });

    /// Öffnet die Rückfrage zum Kasten.
    Future<void> askCrate(WidgetTester t, {double text = 1.15, ThemeData? theme}) async {
      await openBarcodes(t, text: text, theme: theme);
      await tap(t, find.text(mergeButton));
      await tap(t, find.text('Hof Cola Kasten'));
    }

    const question = 'Wie viele Stück sind in einer Packung?';
    const merged = '„Hof Cola Kasten“ ist jetzt hier enthalten. Im Bestand sind 27 Stück.';
    Finder button(String text) => find.ancestor(of: inDialog(find.text(text)), matching: find.bySubtype<ButtonStyleButton>());

    testWidgets('zweimal im selben Augenblick bestätigt geht ein Auftrag raus', (t) async {
      await askCrate(t);
      await confirm(t, twice: true);
      expect(backend.sent('POST', '/products/1/merge'), hasLength(1));
      expect(find.text(merged), findsOneWidget);
      expect(find.byType(ProductPage), findsOneWidget);
    });

    testWidgets('steht das verschwindende mit 1 Stück da, lässt sich seine Packungsgröße nennen', (t) async {
      backend.products[2]['package_size'] = 1;
      await askCrate(t);
      expect(find.textContaining('Der Barcode $crate steht dort mit 1 Stück pro Packung.'), findsOneWidget);
      expect(t.widget<ButtonStyleButton>(button('Zusammenführen')).enabled, isTrue, reason: 'ohne Zwang');
      await answer(t, 10);
      expect(find.text(question), findsNothing);
      expect(find.text('Barcode $crate: danach 10 Stück pro Packung'), findsOneWidget);
      await tap(t, inDialog(find.text('Ändern')));
      await answer(t, 24);
      expect(find.text('Barcode $crate: danach 24 Stück pro Packung'), findsOneWidget);
      await confirm(t);
      expect(extra(), [(six, 6), (crate, 24)]);
      expect(find.text('$merged\nBarcode $crate: 24 Stück pro Packung.'), findsOneWidget);
      expect(find.text('3 Barcodes mit 1, 6 und 24 Stück'), findsOneWidget);
    });

    testWidgets('kommt der Bestand erst nach der neuen Packungsgröße an, bleibt sie stehen', (t) async {
      backend.products[2]['package_size'] = 1;
      await askCrate(t);
      await answer(t, 24);
      final slow = backend.slowReads['/inventory'] = Completer();
      await confirm(t);
      expect(extra(), [(six, 6), (crate, 24)]);
      slow.complete();
      await t.pumpAndSettle();
      expect(find.text('3 Barcodes mit 1, 6 und 24 Stück'), findsOneWidget);
      expect(find.text('Aktuell 27 Stück im Bestand', skipOffstage: false), findsOneWidget);
    });

    for (final size in [null, 1]) {
      testWidgets('${size == null ? 'ohne Antwort' : 'mit der Antwort 1'} bleibt es bei 1', (t) async {
        backend.products[2]['package_size'] = 1;
        await askCrate(t);
        if (size != null) await answer(t, size);
        await confirm(t);
        expect(extra(), [(six, 6), (crate, 1)]);
        expect(find.text(merged), findsOneWidget);
        expect(backend.sent('PATCH', '/products/1/barcodes/$crate'), isEmpty);
      });
    }

    testWidgets('mit einer anderen Größe oder ohne Barcode fragt die App nicht danach', (t) async {
      await askCrate(t);
      expect(find.text(question), findsNothing);
      await tap(t, find.text('Abbrechen'));
      backend.products[2].addAll({'package_size': 1, 'barcode': null});
      await tap(t, find.text('Hof Cola Kasten'));
      expect(find.text('Verschwindet'), findsOneWidget);
      expect(find.text(question), findsNothing);
    });

    testWidgets('klappt nur das Setzen der Packungsgröße nicht, steht beides da', (t) async {
      backend.products[2]['package_size'] = 1;
      await askCrate(t);
      await answer(t, 6);
      backend.failFor = '/products/1/barcodes/$crate';
      await confirm(t);
      expect(find.text(merged), findsOneWidget);
      expect(find.textContaining('Nur die Packungsgröße 6 ist noch nicht eingetragen: Server nicht erreichbar'), findsOneWidget);
      expect(extra(), [(six, 6), (crate, 1)]);
      await tap(t, find.byTooltip('Barcode $crate ändern'));
      await tap(t, find.text('Packungsgröße ändern'));
      await t.enterText(inDialog(find.byType(TextField)), '6');
      await t.pump();
      await tap(t, find.text('OK'));
      expect(extra().last, (crate, 6));
    });

    testWidgets('sagt auch, dass Soll- und Idealbestand wegfallen', (t) async {
      await askCrate(t);
      expect(find.textContaining('Sollbestand'), findsNothing);
      for (final (soll, ideal, text) in [
        (4, null, 'Sollbestand 4 von „Hof Cola Kasten“ fällt weg.'),
        (4, 8, 'Sollbestand 4 und Idealbestand 8 von „Hof Cola Kasten“ fallen weg.'),
      ]) {
        await tap(t, find.text('Abbrechen'));
        backend.products[2].addAll({'minimum_stock': soll, 'ideal_stock': ideal});
        await tap(t, find.text('Hof Cola Kasten'));
        expect(find.text(text), findsOneWidget);
      }
    });

    testWidgets('ist es inzwischen woanders aufgegangen, wird nichts behauptet', (t) async {
      await askCrate(t);
      backend.merge(2, 3);
      await confirm(t);
      expect(find.text('„Cola Kasten“ gibt es nicht mehr. In „Cola“ ist es nicht aufgegangen.'), findsOneWidget);
      await tap(t, find.text('Abbrechen'));
      expect(find.text('Zusammenführen'), findsOneWidget, reason: 'zurück in der Auswahl');
    });

    PendingBooking waiting(String barcode) => PendingBooking(
        server: ApiConfig.baseUrl, createdAt: DateTime.now(), addId: 'wartet', productId: 3, barcode: barcode, //
        name: 'Cola Kasten', quantity: 6);

    testWidgets('was für das verschwindende wartet, geht zuerst raus', (t) async {
      backend.offline = true;
      await Outbox().book(waiting(crate));
      await Outbox().flush();
      backend.answers['/inventory'] = (503, {'detail': 'gleich'});
      backend.offline = false;
      await openBarcodes(t);
      await tap(t, find.text(mergeButton));
      await tap(t, find.text('Hof Cola Kasten'));
      expect(find.textContaining('1 Buchung für „Hof Cola Kasten“ ist noch nicht beim Server.'), findsOneWidget);
      expect(inDialog(find.text('Zusammenführen')), findsNothing);
      await tap(t, find.text('Abbrechen'));
      backend.answers.clear();
      await tap(t, find.text('Hof Cola Kasten'));
      expect(find.textContaining('30 Stück kommen dazu, danach sind es 33 Stück.'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('eine abgelehnte Buchung muss erst geklärt sein', (t) async {
      backend.offline = true;
      await Outbox().book(waiting(crate));
      await Outbox().flush();
      backend
        ..offline = false
        ..answers['/inventory'] = (422, {'detail': 'Menge ungültig'});
      await Outbox().flush();
      backend.answers.clear();
      await openBarcodes(t);
      await tap(t, find.text(mergeButton));
      await tap(t, find.text('Hof Cola Kasten'));
      expect(find.textContaining('Menge ungültig'), findsOneWidget);
      expect(find.textContaining('Tippe auf der Startseite'), findsOneWidget);
      expect(inDialog(find.text('Zusammenführen')), findsNothing);
      expect(backend.sent('POST', '/products/1/merge'), isEmpty);
    });

    testWidgets('kommt keine Antwort, steht das da, und der zweite Versuch gelingt', (t) async {
      await openBarcodes(t);
      await tap(t, find.text(mergeButton));
      await tap(t, find.text('Hof Cola Kasten'));
      backend.failFor = '/products/1/merge';
      await confirm(t);
      expect(find.textContaining('Ob es geklappt hat, ist offen.'), findsOneWidget);
      backend.loseAnswerFor = '/products/1/merge';
      await confirm(t);
      expect(find.textContaining('ist jetzt hier enthalten'), findsOneWidget);
      expect(backend.products, hasLength(2));
      expect((await OfflineCache.find(crate))!.$1.id, 1);
    });

    testWidgets('verschiedene Einheiten: die Frage warnt davor', (t) async {
      backend.products[2]['unit'] = 'Packung';
      await openBarcodes(t);
      await tap(t, find.text(mergeButton));
      await tap(t, find.text('Reis'));
      expect(find.textContaining('verschiedene Einheiten'), findsNothing);
      await tap(t, find.text('Abbrechen'));
      await tap(t, find.text('Hof Cola Kasten'));
      expect(find.textContaining('„Hof Cola Kasten“ zählt in Packung, „Hof Cola“ in Stück.'), findsOneWidget);
    });

    testWidgets('ist das geöffnete inzwischen entfernt, bleibt alles, und der Grund steht da', (t) async {
      await openBarcodes(t);
      await tap(t, find.text(mergeButton));
      await tap(t, find.text('Hof Cola Kasten'));
      backend.products[0]['active'] = false;
      await confirm(t);
      expect(find.text('„Cola“ wurde entfernt. Bitte ein anderes Produkt behalten'), findsOneWidget);
      expect(backend.products, hasLength(3));
    });

    testWidgets('ohne Bestand und mit einem Minus steht es auch da', (t) async {
      backend.stockUp(2, 2, null);
      backend.inventory.last['status'] = 'missing';
      backend.addProduct('4006381333962', 'Wasser');
      await openBarcodes(t);
      await tap(t, find.text(mergeButton));
      await tap(t, find.text('Wasser'));
      expect(find.text('Am Bestand ändert sich nichts.'), findsOneWidget);
      await tap(t, find.text('Abbrechen'));
      await tap(t, find.text('Reis'));
      expect(find.text('Dort wurden 2 Stück mehr entnommen als eingelagert, danach sind es 1 Stück.'), findsOneWidget);
    });
  });

  group('unter „Bestand“ gebucht', () {
    setUp(() => backend
      ..addProduct(crate, 'Cola Kasten', brand: 'Hof', packageSize: 24)
      ..stockUp(3, 24, '2031-08-01'));

    for (final only in [false, true]) {
      testWidgets('findet es auch nach einem Zusammenführen sein Produkt${only ? ', nur mit weiterem Barcode' : ''}', (t) async {
        if (only) {
          backend
            ..products[2]['barcode'] = null
            ..addBarcode(3, crate, 24)
            ..addBarcode(3, '4006381333962', 6);
        }
        await OfflineCache.refresh();
        await show(t, const InventoryListPage(active: true));
        await tap(t, find.text('Hof Cola Kasten'));
        backend.offline = true;
        await tap(t, find.text('1 verbraucht'));
        expect(find.textContaining('wird später gesendet'), findsOneWidget);
        expect(Outbox().waiting.single.barcode, crate);
        backend
          ..offline = false
          ..merge(1, 3);
        await OfflineCache.fetch(OfflineCache.products); // Danach kennt das Handy das alte nicht mehr.
        await Outbox().flush();
        expect(Outbox().waiting, isEmpty);
        expect([for (final i in backend.inventory) (i['product_id'], i['quantity'])], [(1, 23)]);
        await t.pumpWidget(const SizedBox());
      });
    }
  });

  testWidgets('der Verlauf nennt das Zusammenführen, ohne „Rückgängig“', (t) async {
    backend
      ..addProduct(crate, 'Cola Kasten', brand: 'Hof')
      ..log(3, 'consumed', -1, 'verbraucht')
      ..merge(1, 3);
    backend.transactions.last['undone'] = false; // selbst wenn der Server es anböte
    await show(t, const HistoryPage());
    expect(find.textContaining('Zusammengeführt mit „Cola Kasten“ von test, '), findsOneWidget);
    expect(find.textContaining('Grund'), findsNothing);
    expect(find.text('Rückgängig'), findsOneWidget, reason: 'nur bei der Auslagerung');
    expect(find.text('Hof Cola'), findsNWidgets(2));
  });

  for (final (theme, name) in [(AppTheme.light, 'hell'), (AppTheme.dark, 'dunkel')]) {
    testWidgets('schmal und mit großer Schrift ohne Überlauf, $name', (t) async {
      // Die Testschrift ist etwa doppelt so breit wie eine echte.
      backend
        ..addProduct(crate, 'Erfrischungsgetränk mit Koffein im Kasten', brand: 'Hof Sonnenschein')
        ..stockUp(3, 240, '2031-08-01');
      await openBarcodes(t, text: 1.5, theme: theme);
      await type(t, crate);
      await answer(t, 24);
      expect(find.textContaining('240 Stück kommen dazu'), findsOneWidget);
      await tap(t, find.text('Abbrechen'));
      await tap(t, find.text(mergeButton));
      backend.products[2].addAll({'minimum_stock': 48, 'ideal_stock': 240});
      await tap(t, find.textContaining('Erfrischungsgetränk'));
      await answer(t, 24);
      await confirm(t);
      expect(find.textContaining('ist jetzt hier enthalten'), findsOneWidget);
    });
  }
}
