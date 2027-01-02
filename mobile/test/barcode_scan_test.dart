import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/core/app_theme.dart';
import 'package:foodstockmobile/models/pending_booking.dart';
import 'package:foodstockmobile/scan/scan_camera.dart';
import 'package:foodstockmobile/scan/scan_engine.dart';
import 'package:foodstockmobile/services/api_config.dart';
import 'package:foodstockmobile/services/offline_cache.dart';
import 'package:foodstockmobile/services/outbox.dart';
import 'package:foodstockmobile/ui/link_barcode_page.dart';
import 'package:foodstockmobile/ui/scan_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_backend.dart';
import 'scan/fakes.dart';

/// Scannen, wenn ein Produkt mehrere Barcodes hat.
void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;

  const bottle = '4006381333931', six = '4006381333948', rice = '96385074';
  const link = 'Gehört zu einem vorhandenen Produkt';
  late FakeBackend backend;
  late FakeHardware hw;
  late FakeRecognizer ocr;
  late ScanCamera camera;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    backend = FakeBackend()..version = '1.0.7';
    hw = FakeHardware();
    ocr = FakeRecognizer();
  });

  /// Cola mit Flasche und Sechserpack, im Kühlschrank.
  void cola() => backend
    ..addProduct(bottle, 'Cola', location: 2, brand: 'Hof')
    ..addBarcode(1, six, 6);

  Future<void> run(WidgetTester t, [int tenths = 6]) async {
    for (var i = 0; i < tenths; i++) {
      await t.pump(const Duration(milliseconds: 100));
      if (camera.status == CameraStatus.running) hw.frame();
    }
    await t.pump();
  }

  Future<void> open(WidgetTester t, {Size size = const Size(360, 698), double text = 1.15, ThemeData? theme}) async {
    t.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    camera = ScanCamera(hw.create);
    await t.pumpWidget(MaterialApp(
      theme: theme,
      home: ScanPage(
          active: true, onNavigateToHome: () {}, engine: ScanEngine(camera: camera, recognizer: ocr)),
    ));
    await run(t, 5);
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 12));
  }

  Future<void> tap(WidgetTester t, String text) async {
    await t.ensureVisible(find.text(text).last);
    await t.pump();
    await t.tap(find.text(text).last);
    await run(t);
  }

  Future<void> type(WidgetTester t, String code) async {
    await t.enterText(find.widgetWithText(TextField, 'EAN von Hand eingeben'), code);
    await t.testTextInput.receiveAction(TextInputAction.done);
    await run(t);
  }

  Map<String, dynamic> booked() =>
      jsonDecode(backend.sent('POST', '/inventory').last.body) as Map<String, dynamic>;
  int sixSize() => (backend.products[0]['extra_barcodes'] as List).single['package_size'] as int;

  group('ein weiterer Barcode', () {
    setUp(cola);

    testWidgets('findet das Produkt, schlägt seine Packungsgröße vor und merkt sich eine neue', (t) async {
      await open(t);
      await type(t, six);
      await tap(t, 'Ohne MHD');
      expect(find.text('Hof Cola'), findsOneWidget);
      expect(find.text('1 Packung = 6 Stück'), findsOneWidget);
      expect(find.text(link), findsNothing);
      await tap(t, '6 Stück einlagern');
      expect(booked(), allOf(containsPair('quantity', 6), isNot(contains('package_size'))));

      await type(t, six);
      await tap(t, 'Ohne MHD');
      await tap(t, 'Ändern');
      expect(find.text('FoodStock merkt sich die Zahl für diesen Barcode.'), findsOneWidget);
      await tap(t, '8');
      await tap(t, '8 Stück einlagern');
      expect(booked(), allOf(containsPair('barcode', six), containsPair('package_size', 8)));
      expect((sixSize(), backend.products[0]['package_size']), (8, 1));

      await type(t, bottle);
      await tap(t, 'Ohne MHD');
      await tap(t, '1 Stück einlagern');
      expect(backend.inventory.map((i) => i['quantity']), [6, 8, 1]);
      await close(t);
    });

    testWidgets('beim Auslagern bleibt es bei 1', (t) async {
      backend.stockUp(1, 12, '2031-05-01');
      await open(t);
      await tap(t, 'Auslagern');
      await type(t, six);
      expect(find.text('12 Stück im Bestand'), findsOneWidget);
      expect(find.textContaining('1 × 01.05.2031'), findsOneWidget);
      await t.tap(find.widgetWithText(FilledButton, 'Auslagern'));
      await run(t);
      expect(backend.inventory.single['quantity'], 11);
      await close(t);
    });

    testWidgets('ohne Verbindung genauso, und was über die Flasche wartet, zählt mit', (t) async {
      backend.stockUp(1, 3, '2031-05-01');
      await OfflineCache.refresh();
      backend.offline = true;
      await open(t);
      await type(t, bottle);
      await tap(t, 'Ohne MHD');
      await tap(t, '1 Stück einlagern');
      await type(t, six);
      await tap(t, 'Ohne MHD');
      expect(find.text('Bekannt, aktuell 4 im Bestand'), findsOneWidget);
      expect(find.text('1 Packung = 6 Stück'), findsOneWidget);
      await tap(t, 'Ändern');
      await tap(t, '12');
      await tap(t, '12 Stück einlagern');
      // Die neue Größe gilt auf dem Handy sofort, aber nur für den Sechserpack.
      await type(t, six);
      await tap(t, 'Ohne MHD');
      expect(find.text('1 Packung = 12 Stück'), findsOneWidget);
      expect(find.text('Bekannt, aktuell 16 im Bestand'), findsOneWidget);
      await tap(t, 'Neu beginnen');
      await type(t, bottle);
      await tap(t, 'Ohne MHD');
      expect(find.text('1 Stück einlagern'), findsOneWidget);

      backend.offline = false;
      await Outbox().flush();
      expect(Outbox().waiting, isEmpty);
      expect((sixSize(), backend.products[0]['package_size']), (12, 1));
      await close(t);
    });

    testWidgets('wartet etwas über den anderen Barcode, geht es vor dem Nachsehen raus', (t) async {
      await OfflineCache.refresh();
      backend.offline = true;
      await Outbox().book(PendingBooking(
          server: ApiConfig.baseUrl, createdAt: DateTime.now(), addId: 'a', productId: 1, barcode: bottle, //
          name: 'Cola', quantity: 2));
      await open(t);
      backend
        ..offline = false
        ..requests.clear();
      await type(t, six);
      final paths = [for (final r in backend.requests) r.url.path];
      expect(paths.indexOf('/inventory'), lessThan(paths.lastIndexOf('/scan/$six')));
      expect(find.text('Bekannt, aktuell 2 im Bestand'), findsOneWidget);
      await close(t);
    });
  });

  group('ein unbekannter Barcode', () {
    setUp(() => backend
      ..addProduct(bottle, 'Cola', location: 2, brand: 'Hof')
      ..addProduct(rice, 'Reis', location: 1));

    testWidgets('gehört zu einem vorhandenen Produkt: MHD bleibt, weiter geht es mit 6 Stück', (t) async {
      backend
        ..admin = false
        ..suggestions[six] = 'Cola Sechserpack';
      await open(t);
      ocr
        ..nextBarcode = six
        ..nextText = 'MHD 12.05.2031';
      await run(t, 12);
      ocr
        ..nextBarcode = null
        ..nextText = '';
      await tap(t, 'Übernehmen');
      expect(find.text('Cola Sechserpack'), findsOneWidget);

      await tap(t, link);
      await t.pumpAndSettle();
      expect(find.text('Produkt auswählen'), findsOneWidget);
      await t.enterText(find.byType(TextField).last, 'hof');
      await run(t);
      expect(find.text('Reis'), findsNothing);
      await tap(t, 'Hof Cola');
      expect(find.textContaining('Der Barcode $six gehört dann zu „Hof Cola“.'), findsOneWidget);
      await tap(t, '6');
      await t.pumpAndSettle();
      expect(find.text('Produkt auswählen'), findsNothing);
      expect(sixSize(), 6);
      expect(find.text('Bekannt, aktuell 0 im Bestand'), findsOneWidget);
      expect(find.text('MHD 12.05.2031'), findsOneWidget);
      expect(find.text('1 Packung = 6 Stück'), findsOneWidget);
      expect(find.text(link), findsNothing);

      await tap(t, '6 Stück einlagern');
      expect(find.text('6 × Hof Cola eingelagert'), findsOneWidget);
      expect(backend.inventory.single,
          allOf(containsPair('product_id', 1), containsPair('quantity', 6), containsPair('expiration_date', '2031-05-12')));
      expect(backend.products, hasLength(2), reason: 'kein neues Produkt');
      await close(t);
    });

    testWidgets('schon beim MHD zugeordnet: die Kamera ruht dabei und läuft danach weiter', (t) async {
      await open(t);
      ocr.nextBarcode = six;
      await run(t);
      ocr
        ..nextBarcode = null
        ..nextText = 'MHD 12.05.2031';
      await t.ensureVisible(find.text(link));
      await t.tap(find.text(link));
      await t.pumpAndSettle();
      expect(camera.status, CameraStatus.off);
      await run(t, 10);
      await tap(t, 'Hof Cola');
      await tap(t, '6');
      await run(t, 15);
      expect(find.text('Erkanntes Datum'), findsOneWidget);
      await tap(t, 'Übernehmen');
      expect(find.text('6 Stück einlagern'), findsOneWidget);
      await close(t);
      expect(hw.maxOpen, 1);
    });

    testWidgets('wer es sich anders überlegt, legt das Produkt wie bisher an', (t) async {
      await open(t);
      await type(t, six);
      await tap(t, 'Ohne MHD');
      await t.enterText(find.widgetWithText(TextField, 'Produkt'), 'Limo');
      await run(t);
      await tap(t, link);
      await t.pumpAndSettle();
      await tap(t, 'Reis');
      await tap(t, 'Abbrechen');
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Limo'), findsOneWidget);
      expect(find.text(link), findsOneWidget);
      expect(backend.sent('POST', '/products/2/barcodes'), isEmpty);
      await close(t);
    });

    testWidgets('lehnt der Server es ab, steht der Grund da, und es geht noch einmal', (t) async {
      await open(t);
      await type(t, six);
      await tap(t, link);
      await t.pumpAndSettle();
      backend.answers['/products/1/barcodes'] = (503, {'detail': 'Das Produkt wird gerade geändert.'});
      await tap(t, 'Hof Cola');
      await tap(t, '6');
      expect(find.text('Das Produkt wird gerade geändert.'), findsOneWidget);
      backend.answers.clear();
      backend.loseAnswerFor = '/products/1/barcodes';
      await tap(t, 'Hof Cola');
      await tap(t, '6');
      expect(find.textContaining('Server nicht erreichbar'), findsOneWidget);
      await tap(t, 'Hof Cola');
      await tap(t, '6');
      await t.pumpAndSettle();
      expect(find.text('Hof Cola'), findsOneWidget);
      expect(sixSize(), 6, reason: 'einmal eingetragen');
      await close(t);
    });

    testWidgets('ist die Packungsgröße schon beantwortet, fragt die App nicht noch einmal', (t) async {
      await open(t);
      await type(t, six);
      await tap(t, 'Ohne MHD');
      await tap(t, 'Andere');
      await tap(t, '4');
      await tap(t, '+ Packung');
      expect(find.text('2 Packungen = 8 Stück'), findsOneWidget);
      await tap(t, link);
      await t.pumpAndSettle();
      for (final last in [false, true]) {
        await tap(t, 'Hof Cola');
        expect(find.text('Wie viele Stück sind in einer Packung?'), findsNothing);
        expect(find.text('Der Barcode $six gehört dann zu „Hof Cola“, 4 Stück pro Packung.'), findsOneWidget);
        await tap(t, last ? 'Zuordnen' : 'Abbrechen');
        expect(backend.products[0]['extra_barcodes'], hasLength(last ? 1 : 0));
      }
      await t.pumpAndSettle();
      expect(sixSize(), 4);
      expect(find.text('2 Packungen = 8 Stück'), findsOneWidget);
      await close(t);
    });

    testWidgets('hat ihn inzwischen jemand mit einer anderen Größe eingetragen, bleibt die Zahl der Packungen', (t) async {
      await open(t);
      await type(t, six);
      await tap(t, 'Ohne MHD');
      await tap(t, 'Andere');
      await tap(t, '4');
      await tap(t, '+ Packung');
      backend.addBarcode(1, six, 6);
      await tap(t, link);
      await t.pumpAndSettle();
      await tap(t, 'Hof Cola');
      await tap(t, 'Zuordnen');
      await t.pumpAndSettle();
      expect(find.text('2 Packungen = 12 Stück'), findsOneWidget);
      expect(sixSize(), 6);
      await close(t);
    });

    int? place(WidgetTester t) => t.widget<DropdownButton<int>>(find.byType(DropdownButton<int>)).value;

    for (final chosen in [true, false]) {
      testWidgets('der Lagerort ist danach ${chosen ? 'der von Hand gewählte' : 'der vom Produkt'}', (t) async {
        await open(t);
        await type(t, six);
        await tap(t, 'Ohne MHD');
        if (chosen) {
          await t.ensureVisible(find.byType(DropdownButton<int>));
          await t.tap(find.byType(DropdownButton<int>));
          await t.pumpAndSettle();
          await tap(t, 'Keller');
          expect(place(t), 1);
        }
        await tap(t, link);
        await t.pumpAndSettle();
        await tap(t, 'Hof Cola');
        await tap(t, '6');
        await t.pumpAndSettle();
        expect(place(t), chosen ? 1 : 2);
        await tap(t, '6 Stück einlagern');
        expect(backend.inventory.single['storage_location_id'], chosen ? 1 : 2);

        // Von Hand gewählt gilt nur für diesen Artikel.
        await type(t, six);
        await tap(t, 'Ohne MHD');
        expect(place(t), 2);
        await close(t);
      });
    }

    testWidgets('zweimal im selben Augenblick angetippt öffnet sich eine Auswahl', (t) async {
      await open(t);
      await type(t, six);
      await tap(t, 'Ohne MHD');
      final button = t.widget<ButtonStyleButton>(
          find.ancestor(of: find.text(link), matching: find.bySubtype<ButtonStyleButton>()).first);
      button.onPressed!();
      button.onPressed!();
      await t.pumpAndSettle();
      expect(find.byType(LinkBarcodePage, skipOffstage: false), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.byType(LinkBarcodePage, skipOffstage: false), findsNothing);
      await close(t);
    });

    testWidgets('die Zahl von Open Food Facts ist beim Zuordnen hervorgehoben', (t) async {
      backend
        ..suggestions[six] = 'Cola Sechserpack'
        ..packages[six] = 8;
      await open(t);
      await type(t, six);
      await tap(t, 'Ohne MHD');
      await tap(t, link);
      await t.pumpAndSettle();
      await tap(t, 'Hof Cola');
      expect(find.widgetWithText(FilledButton, '8'), findsOneWidget);
      await tap(t, '8');
      await t.pumpAndSettle();
      expect(find.text('1 Packung = 8 Stück'), findsOneWidget);
      expect(find.text('Wie viele Stück sind in einer Packung?'), findsNothing);
      await close(t);
    });

    testWidgets('auch beim Auslagern, dann mit dem Bestand des Produkts und Menge 1', (t) async {
      backend.stockUp(1, 12, '2031-05-01');
      await open(t);
      await tap(t, 'Auslagern');
      await type(t, six);
      expect(find.text('Dieses Produkt ist aktuell nicht eingelagert.'), findsOneWidget);
      await tap(t, link);
      await t.pumpAndSettle();
      await tap(t, 'Hof Cola');
      await tap(t, '6');
      await t.pumpAndSettle();
      expect(find.text('12 Stück im Bestand'), findsOneWidget);
      await t.tap(find.widgetWithText(FilledButton, 'Auslagern'));
      await run(t);
      expect(backend.inventory.single['quantity'], 11);
      await close(t);
    });

    testWidgets('verspätet fertig gilt es nicht für den nächsten Artikel', (t) async {
      await open(t);
      await type(t, six);
      await tap(t, link);
      await t.pumpAndSettle();
      final hold = backend.hold = Completer();
      await tap(t, 'Hof Cola');
      await tap(t, '6');
      await t.binding.handlePopRoute();
      await run(t);
      expect(find.text('Produkt auswählen'), findsOneWidget, reason: 'bleibt offen, bis die Antwort da ist');
      hold.complete();
      backend.hold = null;
      await t.pumpAndSettle();
      expect(find.text('Hof Cola'), findsOneWidget);
      await close(t);
    });
  });

  for (final (what, set) in <(String, void Function(FakeBackend))>[
    ('ein Server bis 1.0.6', (b) => b.version = '1.0.6'),
    ('keine Verbindung', (b) => b.offline = true),
  ]) {
    testWidgets('$what: die Zuordnung wird nicht angeboten', (t) async {
      await OfflineCache.refresh();
      set(backend);
      for (final mode in ['Einlagern', 'Auslagern']) {
        await open(t);
        await tap(t, mode);
        await type(t, six);
        expect(find.text(link), findsNothing);
        await close(t);
      }
    });
  }

  for (final (theme, name) in [(AppTheme.light, 'hell'), (AppTheme.dark, 'dunkel')]) {
    testWidgets('schmal und mit doppelter Schrift ohne Überlauf, $name', (t) async {
      backend
        ..addProduct(bottle, 'Erfrischungsgetränk mit Koffein', location: 2, brand: 'Hof Sonnenschein')
        ..stockUp(1, 120, '2031-05-01');
      await open(t, text: 2, theme: theme);
      await type(t, six);
      await tap(t, 'Ohne MHD');
      await tap(t, link);
      await t.pumpAndSettle();
      await tap(t, 'Hof Sonnenschein Erfrischungsgetränk mit Koffein');
      await t.pumpAndSettle();
      await tap(t, 'Andere');
      await tap(t, '24');
      await t.pumpAndSettle();
      expect(find.text('1 Packung = 24 Stück'), findsOneWidget);
      await close(t);
    });
  }
}
