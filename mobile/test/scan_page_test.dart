import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/models/pending_booking.dart';
import 'package:foodstockmobile/scan/barcode_vote.dart';
import 'package:foodstockmobile/scan/scan_camera.dart';
import 'package:foodstockmobile/scan/scan_engine.dart';
import 'package:foodstockmobile/services/api_config.dart';
import 'package:foodstockmobile/services/auth_service.dart';
import 'package:foodstockmobile/services/foodstock_api_client.dart';
import 'package:foodstockmobile/services/offline_cache.dart';
import 'package:foodstockmobile/services/outbox.dart';
import 'package:foodstockmobile/services/server_version.dart';
import 'package:foodstockmobile/ui/scan_page.dart';
import 'package:foodstockmobile/ui/widgets/package_question.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_backend.dart';
import 'scan/fakes.dart';

void main() {
  // Ein verdeckter Knopf soll den Test scheitern lassen.
  WidgetController.hitTestWarningShouldBeFatal = true;

  const milk = '4006381333931', rice = '96385074';
  late FakeBackend backend;
  late FakeHardware hw;
  late FakeRecognizer ocr;
  late ScanCamera camera;
  late ValueNotifier<bool> active;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    backend = FakeBackend();
    hw = FakeHardware();
    ocr = FakeRecognizer();
    active = ValueNotifier(true);
  });

  /// Zeit vergeht, die Kamera liefert 10 Bilder pro Sekunde.
  Future<void> run(WidgetTester t, [int tenths = 10]) async {
    for (var i = 0; i < tenths; i++) {
      await t.pump(const Duration(milliseconds: 100));
      if (camera.status == CameraStatus.running) hw.frame();
    }
    await t.pump();
  }

  /// Bildschirm eines Galaxy S9+ mit leicht vergrößerter Schrift.
  Future<void> open(WidgetTester t) async {
    t.view
      ..physicalSize = const Size(1080, 2094)
      ..devicePixelRatio = 3;
    t.platformDispatcher.textScaleFactorTestValue = 1.15;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    camera = ScanCamera(hw.create);
    final engine = ScanEngine(camera: camera, recognizer: ocr);
    await t.pumpWidget(MaterialApp(
      home: ValueListenableBuilder(
        valueListenable: active,
        builder: (_, value, _) => ScanPage(active: value, onNavigateToHome: () {}, engine: engine),
      ),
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
    await run(t, 5);
  }

  /// Der Knopf nennt die Menge, damit eine falsche vorher auffällt.
  final storeButton = find.textContaining(RegExp(r'^\d+ Stück einlagern$'));
  Future<void> tapStore(WidgetTester t) async => tap(t, t.widget<Text>(storeButton).data!);

  Map<String, dynamic> bodyOf(dynamic request) => jsonDecode(request.body as String) as Map<String, dynamic>;

  testWidgets('zwei Artikel nacheinander einlagern, mit nur einer Kamera zur Zeit', (t) async {
    backend
      ..addProduct(milk, 'Milch', location: 2)
      ..suggestions[rice] = 'Basmatireis';
    await open(t);

    ocr
      ..nextBarcode = milk
      ..nextText = 'MHD 12.05.2031';
    await run(t);
    expect(find.text('Erkanntes Datum'), findsOneWidget);
    expect(find.text('12.05.2031'), findsOneWidget);
    ocr.nextBarcode = null;
    await tap(t, 'Übernehmen');
    expect(camera.status, CameraStatus.off);
    await tapStore(t);
    expect(backend.inventory.single, containsPair('expiration_date', '2031-05-12'));
    expect(backend.inventory.single, containsPair('storage_location_id', 2));

    expect(find.text('1 × Milch eingelagert'), findsOneWidget);

    // Sofort bereit für den nächsten Artikel.
    ocr
      ..nextBarcode = rice
      ..nextText = '08/2032';
    await run(t, 15);
    expect(find.text('31.08.2032'), findsOneWidget);
    expect(find.text('Basmatireis'), findsOneWidget);
    ocr.nextBarcode = null;
    await tap(t, 'Übernehmen');
    await tapStore(t);
    expect(backend.products.map((p) => p['name']), ['Milch', 'Basmatireis']);
    expect(backend.inventory.last, containsPair('expiration_date', '2032-08-31'));
    expect(hw.maxOpen, 1);
    await close(t);
    expect(hw.openNow, 0);
  });

  testWidgets('ein längst abgelaufenes Datum wird auch so angezeigt', (t) async {
    backend.addProduct(milk, 'Milch', location: 2);
    final year = DateTime.now().year - 2;
    await open(t);
    ocr
      ..nextBarcode = milk
      ..nextText = 'MHD 28.06.${year % 100}';
    await run(t);
    expect(find.text('28.06.$year'), findsOneWidget);
    expect(find.textContaining(RegExp(r'seit \d+ Tagen abgelaufen')), findsOneWidget);
    await close(t);
  });

  testWidgets('altes Datum ohne „MHD“: ruhig halten, dann mit Rückfrage', (t) async {
    backend.addProduct(milk, 'Milch', location: 2);
    final year = DateTime.now().year - 1, print = '28.06.${year % 100}';
    final question = find.textContaining('vielleicht das Herstelldatum');
    void show(String text, double x) => ocr
      ..nextText = text
      ..nextSpots = [(text: print, at: Offset(x, 0.15))];
    await open(t);
    ocr.nextBarcode = milk;
    show('… Zucker 28,5 % …\n$print\n… 440 kcal …', 0.5);
    await run(t, 10);
    expect(find.text('Ruhig halten'), findsOneWidget);
    ocr.nextText = '… Zucker 28,5 % …';
    await run(t, 3);
    expect(find.text('Ruhig halten'), findsOneWidget, reason: 'Der Hinweis flackert nicht.');
    expect(find.text('Datum weiter in die Mitte halten'), findsNothing);
    expect(find.text('Erkanntes Datum'), findsNothing);
    // Ohne Text im Bild verschwindet der Hinweis, aber nicht sofort.
    show('', 0.5);
    await run(t, 6);
    expect(find.text('Ruhig halten'), findsOneWidget);
    await run(t, 10); // bis zum nächsten Bild ohne Filter
    expect(find.text('Ruhig halten'), findsNothing);
    expect(find.text('MHD mittig in den Rahmen halten'), findsOneWidget);
    // Beim Schwenken zählt es nicht, danach schon.
    for (var x = 0.2; x < 0.8; x += 0.015) {
      show('… Zucker 28,5 % …\n$print\n… 440 kcal …', x);
      await run(t, 1);
    }
    expect(find.text('Erkanntes Datum'), findsNothing);
    await run(t, 18);
    expect(find.text('28.06.$year'), findsOneWidget);
    expect(find.textContaining(RegExp(r'seit \d+ Tagen abgelaufen')), findsOneWidget);
    expect(question, findsOneWidget);

    show('… Zucker 28,5 % …\nMindestens haltbar bis:\n$print', 0.5);
    await tap(t, 'Neu aufnehmen');
    await run(t, 8);
    expect(find.text('28.06.$year'), findsOneWidget);
    expect(question, findsNothing);
    await close(t);
  });

  testWidgets('„Foto auswerten“ nimmt ein altes Datum sofort', (t) async {
    backend.addProduct(milk, 'Milch', location: 2);
    final year = DateTime.now().year - 1, print = '28.06.${year % 100}';
    await open(t);
    ocr
      ..nextBarcode = milk
      ..nextText = '… Zucker 28,5 % …\n$print\n… 440 kcal …';
    await run(t, 6);
    expect(find.text('Erkanntes Datum'), findsNothing);
    await tap(t, 'Foto auswerten');
    expect(find.text('28.06.$year'), findsOneWidget);
    expect(find.textContaining('vielleicht das Herstelldatum'), findsOneWidget);
    await close(t);
  });

  group('mehrere Barcodes im Bild', () {
    const left = Rect.fromLTRB(0.05, 0.4, 0.4, 0.6), right = Rect.fromLTRB(0.6, 0.4, 0.95, 0.6);
    const center = Rect.fromLTRB(0.2, 0.4, 0.55, 0.6);
    const ask = 'Barcode antippen oder in die Mitte halten', wait = 'Kurz halten oder einen anderen antippen';
    final list = find.text('2 Barcodes im Bild'), dateStep = find.text('Foto auswerten');
    Finder mark(String code) => find.byKey(ValueKey(code));
    setUp(() => backend
      ..addProduct(milk, 'Milch', location: 1)
      ..addProduct(rice, 'Reis', location: 1));

    testWidgets('einen antippen', (t) async {
      await open(t);
      expect(hw.current!.zoom, 1, reason: 'Barcodes brauchen Überblick');
      expect(find.text('Barcode ins Bild halten'), findsOneWidget);
      ocr.nextHits = const [BarcodeHit(rice, right), BarcodeHit(milk, left)];
      await run(t, 5);
      expect(find.text(ask), findsOneWidget);
      expect([mark(milk), mark(rice)], everyElement(findsOneWidget));
      expect(t.getCenter(mark(milk)).dx, lessThan(t.getCenter(mark(rice)).dx));
      // Zwei schnelle Tipps, bevor neu gezeichnet ist: Der erste gilt.
      await t.tap(mark(rice));
      await t.tap(mark(milk));
      await run(t, 5);
      expect(dateStep, findsOneWidget);
      expect(find.text(rice), findsOneWidget);
      expect(find.text('Reis'), findsOneWidget);
      expect(hw.current!.zoom, 2, reason: 'Das MHD ist klein');
      expect(mark(rice), findsNothing);
      await tap(t, 'Neu beginnen');
      expect(hw.current!.zoom, 1);
      await close(t);
    });

    testWidgets('der in der Mitte gilt, wenn man kurz hält, aber nicht vorher', (t) async {
      await open(t);
      ocr.nextHits = const [BarcodeHit(rice, right), BarcodeHit(milk, center)];
      await run(t, 9);
      expect(find.text(wait), findsOneWidget);
      expect(dateStep, findsNothing);
      await run(t, 5);
      expect(list, findsNothing);
      expect(dateStep, findsOneWidget);
      expect(find.text('Milch'), findsOneWidget);
      await close(t);
    });

    testWidgets('liegt keiner in der Mitte, kommt nach einer Weile die Liste mit Namen', (t) async {
      await open(t);
      Future<void> wait() async {
        ocr.nextHits = const [BarcodeHit(rice, right), BarcodeHit(milk, left)];
        await run(t, 15);
        expect(list, findsNothing, reason: 'Zeit zum Antippen');
        await run(t, 10);
        ocr.nextHits = const [];
        expect(list, findsOneWidget);
      }

      await wait();
      expect(find.text('Milch'), findsOneWidget);
      expect(find.text('links, $milk'), findsOneWidget);
      expect(find.text('rechts, $rice'), findsOneWidget);
      await tap(t, 'Neu scannen');
      expect(find.text('EAN von Hand eingeben'), findsOneWidget);
      await wait();
      await tap(t, 'Reis');
      expect(dateStep, findsOneWidget);
      expect(find.text(rice), findsOneWidget);
      await close(t);
    });

    testWidgets('mit TalkBack: Hinweis wird vorgelesen, jeder Barcode ist ein Knopf', (t) async {
      final semantics = t.ensureSemantics();
      await open(t);
      ocr.nextHits = const [BarcodeHit(rice, right), BarcodeHit(milk, left)];
      await run(t, 5);
      expect(t.getSemantics(find.text(ask)), isSemantics(label: ask, isLiveRegion: true));
      for (final (code, where) in [(milk, 'links'), (rice, 'rechts')]) {
        expect(t.getSemantics(mark(code)),
            isSemantics(label: 'Barcode $where, $code', isButton: true, hasTapAction: true));
      }
      t.semantics.tap(find.semantics.byLabel('Barcode rechts, $rice'));
      await run(t, 5);
      expect(find.text('Reis'), findsOneWidget);
      semantics.dispose();
      await close(t);
    });

    testWidgets('auf einem schmalen Handy mit doppelter Schrift bleibt alles antippbar', (t) async {
      await open(t);
      t.view.physicalSize = const Size(1080, 1920);
      t.platformDispatcher.textScaleFactorTestValue = 2;
      // Einer unter dem Hinweis, einer unten bei den Knöpfen, ein winziger am Rand.
      const tiny = '40123455';
      ocr.nextHits = const [
        BarcodeHit(milk, Rect.fromLTRB(0.3, 0.05, 0.7, 0.2)),
        BarcodeHit(rice, Rect.fromLTRB(0.05, 0.85, 0.4, 0.98)),
        BarcodeHit(tiny, Rect.fromLTRB(0.1, 0.5, 0.13, 0.52)),
      ];
      await run(t, 5);
      expect(t.getSize(mark(tiny)), const Size(48, 48));
      await t.tap(mark(milk));
      await run(t, 5);
      expect(find.text('Milch'), findsOneWidget);
      await close(t);
    });
  });

  testWidgets('Marke wird bei neuen Artikeln vorgeschlagen und getrennt gespeichert', (t) async {
    backend
      ..suggestions[milk] = 'Cold Tea Apfel'
      ..brands[milk] = 'Meßmer, Ostfriesische Tee Gesellschaft';
    await open(t);
    ocr
      ..nextBarcode = milk
      ..nextText = 'MHD 12.05.2031';
    await run(t);
    ocr.nextBarcode = null;
    await tap(t, 'Übernehmen');
    expect(find.widgetWithText(TextField, 'Meßmer'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Cold Tea Apfel'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'Marke'), 'Messmer');
    await t.ensureVisible(find.byType(DropdownButton<int>));
    await t.tap(find.byType(DropdownButton<int>));
    await run(t, 5);
    await tap(t, 'Keller');
    await tapStore(t);
    expect(find.text('1 × Messmer Cold Tea Apfel eingelagert'), findsOneWidget);
    expect(backend.products.single, containsPair('name', 'Cold Tea Apfel'));
    expect(backend.products.single, containsPair('manufacturer', 'Messmer'));

    // Beim nächsten Mal ist es bekannt: ein Feld mit vollem Namen.
    ocr.nextBarcode = milk;
    await run(t);
    ocr.nextBarcode = null;
    await tap(t, 'Übernehmen');
    expect(find.widgetWithText(TextField, 'Messmer Cold Tea Apfel'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Marke'), findsNothing);
    await close(t);
  });

  testWidgets('Datum am Bildrand: Hinweis statt falschem Datum', (t) async {
    backend.addProduct(milk, 'Milch', location: 1);
    await open(t);
    ocr
      ..nextBarcode = milk
      ..nextText = '… 4.02.2031';
    await run(t, 20);
    expect(find.text('Erkanntes Datum'), findsNothing);
    expect(find.text('Datum weiter in die Mitte halten'), findsOneWidget);
    ocr.nextText = '… 02.2027\n⟳';
    await run(t, 5);
    expect(find.text('Packung oder Handy drehen'), findsOneWidget);
    expect(find.text('Datum weiter in die Mitte halten'), findsNothing);
    ocr.nextText = '14.02.2031';
    await run(t);
    expect(find.text('14.02.2031'), findsOneWidget);
    await close(t);
  });

  testWidgets('MHD beliebig oft neu aufnehmen', (t) async {
    backend.addProduct(milk, 'Milch', location: 1);
    await open(t);
    ocr
      ..nextBarcode = milk
      ..nextText = 'unleserlich';
    await run(t);
    await tap(t, 'Foto auswerten');
    await run(t);
    expect(find.text('Kein Datum erkannt.'), findsOneWidget);
    for (final day in ['11', '12', '13']) {
      ocr.nextText = 'MHD $day.05.2031';
      await tap(t, 'Neu aufnehmen');
      await run(t);
      expect(find.text('$day.05.2031'), findsOneWidget);
    }
    await tap(t, 'Übernehmen');
    expect(find.text('MHD 13.05.2031'), findsOneWidget);
    await t.tap(find.byTooltip('MHD neu aufnehmen'));
    ocr.nextText = 'MHD 14.05.2031';
    await run(t, 15);
    expect(find.text('14.05.2031'), findsOneWidget);
    expect(find.text('Milch'), findsOneWidget);
    await close(t);
  });

  testWidgets('MHD ohne Jahr: erst bei ruhigem Bild, und das ergänzte Jahr steht dabei', (t) async {
    backend.addProduct(milk, 'Eier', location: 1);
    final soon = DateTime.now().add(const Duration(days: 12));
    String two(int n) => '$n'.padLeft(2, '0');
    await open(t);
    ocr
      ..nextBarcode = milk
      ..nextText = 'mindestens\nhaltbar bis:\n${two(soon.day)}.${two(soon.month)}\nDE-140003';
    await run(t, 10);
    expect(find.text('Ruhig halten'), findsOneWidget);
    expect(find.text('Erkanntes Datum'), findsNothing);
    await run(t, 15);
    expect(find.text('${two(soon.day)}.${two(soon.month)}.${soon.year}'), findsOneWidget);
    expect(find.textContaining('Kein Jahr gelesen, deshalb ist ${soon.year} ergänzt.'), findsOneWidget);
    await tap(t, 'Übernehmen');
    await close(t);
  });

  testWidgets('Hilfe erscheint, wenn kein Datum erkannt wird, und „Ohne MHD“ geht', (t) async {
    backend.addProduct(milk, 'Milch', location: 1);
    await open(t);
    ocr.nextBarcode = milk;
    await run(t, 80);
    expect(find.textContaining('Noch kein Datum erkannt'), findsOneWidget);
    await tap(t, 'Ohne MHD');
    await tapStore(t);
    expect(backend.inventory.single['expiration_date'], isNull);
    await close(t);
  });

  testWidgets('Antwort verloren: die Buchung wartet und wird nicht doppelt gebucht', (t) async {
    await open(t);
    ocr
      ..nextBarcode = milk
      ..nextText = 'MHD 12.05.2031';
    await run(t);
    await tap(t, 'Übernehmen');
    expect(find.text('Es fehlt noch: Produktname, Lagerort'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'Produkt'), 'Hafermilch');
    await t.tap(find.byType(DropdownButton<int>));
    await run(t, 5);
    await tap(t, 'Keller');
    expect(find.textContaining('Es fehlt noch'), findsNothing);

    // Das Backend bucht, aber die Antwort kommt nicht an.
    backend.loseAnswerFor = '/inventory';
    ocr.nextBarcode = null;
    await tapStore(t);
    expect(find.textContaining('Auf dem Handy gespeichert, wird später gesendet'), findsOneWidget);
    expect(find.text('1 Buchung wartet'), findsOneWidget);
    expect(find.text('EAN von Hand eingeben'), findsOneWidget, reason: 'bereit für den nächsten Artikel');

    await tap(t, '1 Buchung wartet');
    await t.pumpAndSettle();
    expect(find.text('1 × Hafermilch einlagern'), findsOneWidget);
    await tap(t, 'Jetzt senden');
    expect(find.textContaining('Alles gesendet'), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(find.text('Alle wartenden Buchungen sind gesendet.'), findsOneWidget);
    expect(find.textContaining('wird später gesendet'), findsNothing);
    expect(backend.sent('POST', '/products'), hasLength(1));
    final sent = backend.sent('POST', '/inventory').map(bodyOf).toList();
    expect(sent, hasLength(2));
    expect(sent[0]['client_operation_id'], sent[1]['client_operation_id']);
    expect(backend.inventory, hasLength(1));
    await close(t);
  });

  testWidgets('abgelehntes Speichern behält alle Eingaben und die Buchungs-ID', (t) async {
    backend
      ..addProduct(milk, 'Milch', location: 1)
      ..answers['/inventory'] = (422, {'detail': 'Lagerort fehlt'});
    await open(t);
    ocr
      ..nextBarcode = milk
      ..nextText = 'MHD 12.05.2031';
    await run(t);
    await tap(t, 'Übernehmen');
    await tapStore(t);
    expect(find.text('Lagerort fehlt'), findsOneWidget);
    expect(find.text('MHD 12.05.2031'), findsOneWidget);
    expect(find.text('1 Buchung wartet'), findsNothing);
    backend.answers.clear();
    ocr.nextBarcode = null;
    await tapStore(t);
    final sent = backend.sent('POST', '/inventory').map(bodyOf).toList();
    expect(sent, hasLength(2));
    expect(sent[0]['client_operation_id'], sent[1]['client_operation_id']);
    expect(find.text('1 × Milch eingelagert'), findsOneWidget);
    await close(t);
  });

  testWidgets('Produkt schon angelegt, Buchung abgelehnt: der nächste Versuch nimmt das vorhandene', (t) async {
    backend
      ..suggestions[rice] = 'Basmatireis'
      ..answers['/inventory'] = (422, {'detail': 'Lagerort fehlt'});
    await open(t);
    ocr.nextBarcode = rice;
    await run(t);
    ocr.nextBarcode = null;
    await tap(t, 'Ohne MHD');
    await t.tap(find.byType(DropdownButton<int>));
    await run(t, 5);
    await tap(t, 'Keller');
    await tapStore(t);
    expect(find.text('Lagerort fehlt'), findsOneWidget);
    expect(backend.products, hasLength(1));
    backend.answers.clear();
    await tapStore(t);
    expect(find.text('1 × Basmatireis eingelagert'), findsOneWidget);
    expect(find.textContaining('existiert bereits'), findsNothing);
    expect((backend.products.length, backend.inventory.length), (1, 1));
    await close(t);
  });

  testWidgets('nicht geladene Lagerorte sind nicht „keine“ und werden nachgeladen', (t) async {
    backend
      ..addProduct(milk, 'Milch', location: 2)
      ..answers['/storage-locations'] = (500, {'detail': 'Interner Fehler'});
    await open(t);
    expect(find.text('Lagerorte nicht geladen: Interner Fehler'), findsOneWidget);
    ocr.nextBarcode = milk;
    await run(t);
    ocr.nextBarcode = null;
    await tap(t, 'Ohne MHD');
    expect(find.text('Nicht geladen'), findsOneWidget);
    expect(find.text('Keine vorhanden'), findsNothing);
    expect(find.text('Es fehlt noch: Lagerorte vom Server'), findsOneWidget);
    await tapStore(t);
    expect(backend.inventory, isEmpty);

    backend.answers.clear();
    await t.ensureVisible(find.byTooltip('Lagerorte neu laden'));
    await t.tap(find.byTooltip('Lagerorte neu laden'));
    await run(t, 5);
    expect(find.text('Kühlschrank'), findsOneWidget, reason: 'der übliche Lagerort');
    await tapStore(t);
    expect(backend.inventory.single['storage_location_id'], 2);
    await close(t);
  });

  testWidgets('Lagerorte kommen mit der nächsten Suche von selbst', (t) async {
    backend
      ..addProduct(milk, 'Milch', location: 2)
      ..failFor = '/storage-locations'
      ..offline = true;
    await open(t);
    backend
      ..failFor = null
      ..offline = false;
    ocr.nextBarcode = milk;
    await run(t);
    ocr.nextBarcode = null;
    await tap(t, 'Ohne MHD');
    expect(find.text('Kühlschrank'), findsOneWidget);
    await close(t);
  });

  testWidgets('im Keller ohne WLAN: bekannte und neue Artikel, danach alles senden', (t) async {
    backend
      ..addProduct(milk, 'Milch', location: 2, brand: 'Hof')
      ..stockUp(1, 2, '2031-05-01', location: 2);
    await OfflineCache.refresh();
    backend.offline = true;
    await open(t);
    ocr
      ..nextBarcode = milk
      ..nextText = 'MHD 12.05.2031';
    await run(t);
    ocr.nextBarcode = null;
    await tap(t, 'Übernehmen');
    expect(find.text('Hof Milch'), findsOneWidget);
    expect(find.text('Bekannt, aktuell 2 im Bestand'), findsOneWidget);
    expect(find.textContaining('Keine Verbindung. Stand von heute'), findsOneWidget);
    expect(find.text('Kühlschrank'), findsOneWidget, reason: 'üblicher Lagerort vom Handy');
    await tapStore(t);
    expect(find.textContaining('1 × Hof Milch eingelagert. Auf dem Handy gespeichert'), findsOneWidget);
    expect(find.text('1 Buchung wartet'), findsOneWidget);

    // Unbekannter Barcode: Marke und Name von Hand.
    ocr.nextBarcode = rice;
    await run(t);
    ocr.nextBarcode = null;
    await tap(t, 'Übernehmen');
    expect(find.textContaining('Weder der Server noch Open Food Facts ist erreichbar.'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'Marke'), 'Reishof');
    expect(find.textContaining('Es fehlt noch: Produktname'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'Produkt'), '卵'); // Ei: Auch ein Zeichen kann ein ganzer Name sein.
    await run(t, 2);
    expect(find.textContaining('Produktname'), findsNothing);
    await t.enterText(find.widgetWithText(TextField, 'Produkt'), 'Basmati');
    await run(t, 2);
    await tapStore(t);
    expect(find.text('2 Buchungen warten'), findsOneWidget);

    // Auslagern: Die wartenden Buchungen zählen schon mit, auch beim neuen Artikel.
    await tap(t, 'Auslagern');
    ocr.nextBarcode = milk;
    await run(t);
    ocr.nextBarcode = null;
    expect(find.text('3 Stück im Bestand'), findsOneWidget);
    expect(find.textContaining('Keine Verbindung. Stand von heute'), findsOneWidget);
    await tap(t, 'Geöffnet');
    await tap(t, 'OK');
    expect(find.textContaining('Hof Milch geöffnet, haltbar bis'), findsOneWidget);
    ocr.nextBarcode = rice;
    await run(t);
    ocr.nextBarcode = null;
    expect(find.text('Reishof Basmati'), findsOneWidget);
    expect(find.text('1 Stück im Bestand'), findsOneWidget);
    await tap(t, 'Auslagern');
    expect(find.text('4 Buchungen warten'), findsOneWidget);
    ocr.nextBarcode = rice;
    await run(t);
    ocr.nextBarcode = null;
    expect(find.text('Dieses Produkt ist aktuell nicht eingelagert.'), findsOneWidget);
    expect(backend.inventory, hasLength(1), reason: 'noch nichts angekommen');

    // Wieder oben: Der nächste Scan schickt alles los.
    backend.offline = false;
    await tap(t, 'Nächstes Produkt');
    ocr.nextBarcode = milk;
    await run(t);
    ocr.nextBarcode = null;
    expect(find.textContaining('warten'), findsNothing);
    expect(find.text('3 Stück im Bestand'), findsOneWidget);
    expect(find.textContaining('Keine Verbindung'), findsNothing);
    final stock = {for (final i in backend.inventory) (i['product_id'], i['expiration_date']): i['quantity']};
    final now = DateTime.now(), opened = DateTime(now.year, now.month, now.day + 3).toIso8601String().substring(0, 10);
    expect(stock, {(1, '2031-05-01'): 1, (1, '2031-05-12'): 1, (1, opened): 1, (2, '2031-05-12'): 0});
    expect(backend.products.last, allOf(containsPair('name', 'Basmati'), containsPair('manufacturer', 'Reishof')));
    await close(t);
  });

  testWidgets('abgelehnte Buchung steht mit Grund in der Liste, senden oder verwerfen', (t) async {
    backend
      ..addProduct(milk, 'Milch', location: 1)
      ..stockUp(1, 3, '2031-05-01');
    await OfflineCache.refresh();
    backend.offline = true;
    await open(t);
    await tap(t, 'Auslagern');
    for (var i = 0; i < 2; i++) {
      ocr.nextBarcode = milk;
      await run(t);
      ocr.nextBarcode = null;
      await tap(t, 'Auslagern');
    }
    backend
      ..offline = false
      ..answers['/products/1/consume'] = (422, {'detail': 'Menge ungültig'});
    await tap(t, '2 Buchungen warten');
    await t.pumpAndSettle();
    await tap(t, 'Jetzt senden');
    expect(find.text('Abgelehnt: Menge ungültig'), findsOneWidget);
    expect(find.text('Wartet auf die abgelehnte Buchung davor'), findsOneWidget);
    expect(find.text('Jetzt senden'), findsNothing, reason: 'es gibt nichts, was so gesendet würde');
    await tap(t, 'Verwerfen');
    await t.pumpAndSettle();
    await tap(t, 'Behalten');
    await t.pumpAndSettle();
    expect(Outbox().waiting, hasLength(2));
    await tap(t, 'Erneut senden');
    expect(find.text('Abgelehnt: Menge ungültig'), findsOneWidget);
    await tap(t, 'Verwerfen');
    await t.pumpAndSettle();
    await tap(t, 'Verwerfen');
    await t.pumpAndSettle();
    expect(Outbox().waiting, hasLength(1));
    backend.answers.clear();
    await tap(t, 'Jetzt senden');
    expect(find.textContaining('Alles gesendet'), findsOneWidget);
    expect(backend.inventory.single['quantity'], 2);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(find.textContaining('abgelehnt'), findsNothing);
    await close(t);
  });

  group('gespeicherte Buchung, während eine andere festhängt', () {
    /// Milch wartet, dann wird Reis ohne Verbindung ausgelagert.
    Future<PendingBooking> takeRice(WidgetTester t) async {
      backend
        ..addProduct(milk, 'Milch', location: 1)
        ..addProduct(rice, 'Reis', location: 1)
        ..stockUp(1, 1, null)
        ..stockUp(2, 4, null);
      await OfflineCache.refresh();
      backend.offline = true;
      final stuck = PendingBooking(
          server: ApiConfig.baseUrl, createdAt: DateTime.now(), takeId: 'a', productId: 1, barcode: milk, //
          name: 'Milch', quantity: 1);
      await Outbox().book(stuck);
      await open(t);
      await tap(t, 'Auslagern');
      ocr.nextBarcode = rice;
      await run(t);
      ocr.nextBarcode = null;
      await tap(t, 'Auslagern');
      expect(find.textContaining('1 × Reis ausgelagert. Auf dem Handy gespeichert, wird später'), findsOneWidget);
      backend.offline = false;
      return stuck;
    }

    for (final status in [422, 500]) {
      testWidgets('sie ist mit $status liegen geblieben: die neue ist trotzdem gebucht', (t) async {
        final stuck = await takeRice(t);
        backend.answers['/products/1/consume'] = (status, {'detail': 'geht nicht'});
        await Outbox().flush();
        await run(t, 2);
        expect(Outbox().waiting, [stuck]);
        expect(find.textContaining('wird später gesendet'), findsNothing);
        expect(find.text('1 × Reis ausgelagert. Inzwischen gesendet.'), findsOneWidget);
        expect(find.textContaining(status == 422 ? '1 abgelehnt' : 'Beim Senden gab es einen Fehler.'), findsOneWidget);
        await close(t);
      });
    }

    for (final discards in [false, true]) {
      testWidgets('${discards ? 'verworfen' : 'selbst abgelehnt'} gilt sie nicht als gesendet', (t) async {
        final stuck = await takeRice(t);
        if (discards) await Outbox().discard(Outbox().waiting.last);
        backend.answers['/products/2/consume'] = (422, {'detail': 'geht nicht'});
        await Outbox().flush();
        await run(t, 2);
        expect(find.textContaining('wird später gesendet'), findsNothing);
        expect(find.textContaining('1 abgelehnt'), discards ? findsNothing : findsOneWidget);
        expect(find.textContaining('nzwischen gesendet'), findsNothing);
        expect(find.textContaining('sind gesendet'), findsNothing);
        expect(stuck.sent, isTrue);
        await close(t);
      });
    }
  });

  testWidgets('sofort mit 500 beantwortet: gespeichert statt noch einmal tippen', (t) async {
    backend
      ..addProduct(milk, 'Milch', location: 1)
      ..failAfter = '/inventory';
    await open(t);
    ocr.nextBarcode = milk;
    await run(t);
    ocr.nextBarcode = null;
    await tap(t, 'Ohne MHD');
    await tapStore(t);
    expect(find.textContaining('1 × Milch eingelagert. Auf dem Handy gespeichert'), findsOneWidget);
    expect(find.textContaining('Grund: Interner Fehler'), findsOneWidget);
    expect(find.textContaining('entnommen'), findsNothing);
    await Outbox().flush();
    await run(t, 2);
    expect(backend.inventory.single['quantity'], 1);
    expect(find.text('Alle wartenden Buchungen sind gesendet.'), findsOneWidget);
    await close(t);
  });

  testWidgets('Server beim Scannen weg: bekanntes Produkt wird später nicht neu angelegt', (t) async {
    backend
      ..addProduct(milk, 'Milch', location: 1)
      ..offline = true;
    await open(t);
    ocr
      ..nextBarcode = milk
      ..nextText = 'MHD 12.05.2031';
    await run(t);
    await tap(t, 'Übernehmen');
    expect(find.textContaining('Weder der Server'), findsOneWidget);
    backend.offline = false;
    ocr.nextBarcode = null;
    await tap(t, 'Produkt erneut suchen');
    expect(find.textContaining('Weder der Server'), findsNothing);
    expect(find.text('Milch'), findsOneWidget);
    expect(backend.products, hasLength(1));
    await close(t);
  });

  group('Stück pro Packung', () {
    const eggs = milk;
    setUp(() => backend.version = '1.0.5');

    Future<void> scan(WidgetTester t) async {
      ocr.nextBarcode = eggs;
      await run(t);
      ocr.nextBarcode = null;
    }

    Future<void> press(WidgetTester t, Finder what, [int times = 1]) async {
      for (var i = 0; i < times; i++) {
        await t.ensureVisible(what);
        await t.tap(what);
        await t.pump();
      }
    }

    Future<void> tapChip(WidgetTester t, int size) async {
      await press(t, find.widgetWithText(ChoiceChip, '$size'));
      await run(t, 5);
    }

    Future<void> choose(WidgetTester t, int size) async {
      await tap(t, 'Ändern');
      await tapChip(t, size);
    }

    final question = find.byType(PackageQuestion);
    Future<void> answer(WidgetTester t, Object size) async {
      await press(t, find.descendant(of: question, matching: find.text('$size')));
      await run(t, 5);
    }

    Future<void> chooseLocation(WidgetTester t, String name) async {
      await press(t, find.byType(DropdownButton<int>));
      await run(t, 5);
      await tap(t, name);
    }

    /// „Einlagern“ ist gesperrt, und der Hinweis darüber nennt [what].
    void expectMissing(WidgetTester t, String what) {
      expect(find.text('Es fehlt noch: $what'), findsOneWidget);
      final button = find.ancestor(of: storeButton, matching: find.bySubtype<FilledButton>());
      expect(t.widget<FilledButton>(button).onPressed, isNull);
    }

    testWidgets('bei einem neuen Produkt wird danach gefragt, vorher geht „Einlagern“ nicht', (t) async {
      backend.suggestions[rice] = 'Hafermilch';
      await open(t);
      // Mit und ohne Vorschlag für den Namen. Für das Übliche genügt ein Tipp.
      for (final (code, name) in [(rice, 'Hafermilch'), (eggs, 'Eigener Name')]) {
        ocr.nextBarcode = code;
        await run(t);
        ocr.nextBarcode = null;
        await tap(t, 'Ohne MHD');
        expect(find.text('Wie viele Stück sind in einer Packung?'), findsOneWidget);
        expect(find.textContaining('Laut Open Food Facts'), findsNothing);
        expect(find.text('Menge'), findsNothing, reason: 'hängt von der Antwort ab');
        await t.enterText(find.widgetWithText(TextField, 'Produkt'), name);
        await run(t, 5); // Das Feld rückt sich erst selbst ins Bild.
        if (find.text('Bitte wählen').evaluate().isNotEmpty) {
          expectMissing(t, 'Stück pro Packung, Lagerort');
          await chooseLocation(t, 'Keller');
        }
        expectMissing(t, 'Stück pro Packung');
        await answer(t, 1);
        expect(question, findsNothing);
        expect(find.text('Stück pro Packung: 1'), findsOneWidget);
        await tapStore(t);
        expect(find.text('1 × $name eingelagert'), findsOneWidget);
        expect(backend.products.last['package_size'], 1);
      }
      await close(t);
    });

    testWidgets('„Andere“ fragt nach der Zahl, Abbrechen lässt die Frage stehen', (t) async {
      backend.suggestions[eggs] = 'Eier';
      await open(t);
      await scan(t);
      await tap(t, 'Ohne MHD');
      await answer(t, 'Andere');
      expect(t.widgetList<ChoiceChip>(find.byType(ChoiceChip)).any((c) => c.selected), isFalse, reason: 'noch nichts gewählt');
      await tap(t, 'Abbrechen');
      expect(question, findsOneWidget);
      await answer(t, 'Andere');
      await tapChip(t, 18);
      expect(find.text('Stück pro Packung: 18'), findsOneWidget);
      expect(find.text('18 Stück einlagern'), findsOneWidget);
      await choose(t, 1);
      expect(find.text('1 Stück einlagern'), findsOneWidget);
      expect(question, findsNothing, reason: 'beantwortet ist beantwortet');
      await close(t);
    });

    testWidgets('ohne Verbindung wird auch gefragt, die 1 ändert am doch bekannten Produkt nichts', (t) async {
      for (final byHand in [false, true]) {
        SharedPreferences.setMockInitialValues({});
        backend = FakeBackend()..version = '1.0.6';
        backend.addProduct(eggs, 'Eier', location: 2, packageSize: 10);
        await ServerVersion.refresh();
        backend.offline = true;
        await open(t);
        await scan(t);
        await run(t, 20);
        await tap(t, 'Ohne MHD');
        expectMissing(t, 'Produktname, Stück pro Packung, Lagerorte vom Server');
        await answer(t, 1);
        if (byHand) {
          await press(t, find.byTooltip('Mehr'), 2);
        }
        backend.offline = false;
        await tap(t, 'Produkt erneut suchen');
        await run(t, 20);
        expect(find.text('Stück pro Packung: 10'), findsOneWidget);
        expect(find.textContaining('Bisher gemerkt'), findsNothing);
        await tapStore(t);
        final body = bodyOf(backend.sent('POST', '/inventory').single);
        expect((body['quantity'], body.containsKey('package_size')), (byHand ? 3 : 10, false));
        expect(backend.products.single['package_size'], 10);
        await close(t);
      }
    });

    testWidgets('wird beim Einlagern vorgeschlagen, beim Auslagern bleibt es bei 1', (t) async {
      backend.addProduct(eggs, 'Eier', location: 2, packageSize: 10);
      await open(t);
      await scan(t);
      await tap(t, 'Ohne MHD');
      expect(find.text('Stück pro Packung: 10'), findsOneWidget);
      await press(t, find.text('+ Packung'));
      expect(find.text('2 Packungen = 20 Stück'), findsOneWidget);
      await press(t, find.byTooltip('Weniger'));
      expect(find.text('1 Packung und 9 Stück = 19 Stück'), findsOneWidget);
      await tapStore(t);
      expect(bodyOf(backend.sent('POST', '/inventory').single).containsKey('package_size'), isFalse);
      expect(find.text('19 × Eier eingelagert'), findsOneWidget);
      expect(backend.inventory.single['quantity'], 19);

      await tap(t, 'Auslagern');
      await scan(t);
      await run(t, 5);
      await tap(t, 'Auslagern');
      expect(find.text('1 × Eier ausgelagert'), findsOneWidget);
      expect(backend.inventory.single['quantity'], 18);
      await close(t);
    });

    testWidgets('mehr als 1000 Stück auf einmal gehen nicht', (t) async {
      backend.addProduct(eggs, 'Nägel', location: 2, packageSize: 600);
      await open(t);
      await scan(t);
      await tap(t, 'Ohne MHD');
      expect(find.text('600'), findsOneWidget);
      for (final label in ['+ Packung', '− Packung']) {
        expect(t.widget<TextButton>(find.widgetWithText(TextButton, label)).onPressed, isNull, reason: label);
      }
      await close(t);
    });

    testWidgets('zwei schnelle Tipps führen nicht aus den Grenzen', (t) async {
      backend.addProduct(eggs, 'Nägel', location: 2, packageSize: 400);
      await open(t);
      await scan(t);
      await tap(t, 'Ohne MHD');
      for (final (label, quantity) in [('+ Packung', 800), ('− Packung', 400)]) {
        final button = find.text(label);
        await t.ensureVisible(button);
        await t.pump();
        for (var i = 0; i < 3; i++) {
          await t.tap(button); // ohne dass dazwischen neu gezeichnet wird
        }
        await t.pump();
        expect(find.text('$quantity Stück einlagern'), findsOneWidget, reason: label);
      }
      await close(t);
    });

    testWidgets('lässt sich bei einem neuen Produkt gleich merken, auch ohne Verbindung', (t) async {
      backend.suggestions[eggs] = 'Eier';
      await open(t);
      await scan(t);
      await tap(t, 'Ohne MHD');
      await answer(t, 6);
      await chooseLocation(t, 'Kühlschrank');
      await press(t, find.text('+ Packung'));
      expect(find.text('12'), findsOneWidget);
      expect(find.text('Stück pro Packung: 6'), findsOneWidget, reason: 'mehr Packungen machen sie nicht größer');
      backend.offline = true;
      await tapStore(t);
      await run(t, 20);
      expect(backend.products, isEmpty);

      await scan(t);
      await run(t, 20);
      await tap(t, 'Ohne MHD');
      expect(find.text('6'), findsOneWidget, reason: 'Das wartende Produkt kennt die Packung schon');
      backend.offline = false;
      await Outbox().flush();
      await run(t, 5);
      expect(backend.products.single, containsPair('package_size', 6));
      expect(backend.inventory.single, containsPair('quantity', 12));
      await close(t);
    });

    testWidgets('eine von Hand gewählte Menge ändert der Server nicht mehr', (t) async {
      for (final byHand in [false, true]) {
        SharedPreferences.setMockInitialValues({});
        backend = FakeBackend()..version = '1.0.5';
        backend
          ..addProduct(eggs, 'Eier', location: 2, packageSize: 10)
          ..offline = true;
        await open(t);
        await scan(t);
        await run(t, 20);
        await tap(t, 'Ohne MHD');
        expect(question, findsNothing, reason: 'unbekannt, ob der Server sie sich merkt');
        if (byHand) {
          await press(t, find.byTooltip('Mehr'));
          await press(t, find.byTooltip('Weniger'));
        }
        expect(find.text('1'), findsOneWidget);
        backend.offline = false;
        await tap(t, 'Produkt erneut suchen');
        await run(t, 20);
        expect(find.text('Stück pro Packung: 10'), findsOneWidget);
        expect(find.text(byHand ? '1' : '10'), findsOneWidget);
        await close(t);
      }
    });

    /// Die App kennt die Eier noch ohne Packungsgröße, und der Server antwortet
    /// erst, wenn das Ergebnis fertig ist.
    Future<Completer<void>> slowServer(WidgetTester t, {int taken = 0}) async {
      final product = backend.addProduct(eggs, 'Eier', location: 2, packageSize: 10)..remove('package_size');
      if (taken > 0) {
        backend.stockUp(1, taken, null);
        backend.inventory.last['status'] = 'missing';
      }
      await OfflineCache.refresh();
      product['package_size'] = 10;
      final answer = backend.slowReads['/scan/$eggs'] = Completer();
      await open(t);
      FoodStockApiClient().reachable = false;
      await scan(t);
      await tap(t, 'Ohne MHD');
      expect(find.text('1'), findsOneWidget);
      return answer;
    }

    testWidgets('eine eingetippte Zahl gilt, auch wenn inzwischen der Server antwortet', (t) async {
      final answer = await slowServer(t);
      await tap(t, '1');
      answer.complete();
      await run(t, 10);
      await t.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)), '3');
      await t.pump();
      await tap(t, 'OK');
      expect(find.text('Stück pro Packung: 10'), findsOneWidget);
      await tapStore(t);
      expect(backend.inventory.single['quantity'], 3);
      await close(t);
    });

    testWidgets('gebucht wird die Menge, nach der gefragt wurde', (t) async {
      final answer = await slowServer(t, taken: 3);
      await tapStore(t);
      expect(find.text('Schon etwas entnommen?'), findsOneWidget);
      answer.complete();
      await run(t, 10);
      await tap(t, 'Nein, es ist 1');
      await run(t, 5);
      expect(bodyOf(backend.sent('POST', '/inventory').single), containsPair('quantity', 1));
      await close(t);
    });

    testWidgets('Auslagern: Sinkt der Bestand beim Eintippen, gilt höchstens der neue', (t) async {
      backend
        ..addProduct(eggs, 'Eier', packageSize: 10)
        ..stockUp(1, 20, null);
      await open(t);
      await tap(t, 'Auslagern');
      await scan(t);
      await run(t, 5);
      await tap(t, '1');
      backend.inventory.single['quantity'] = 5;
      t.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.paused)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await run(t, 10);
      await t.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)), '15');
      await t.pump();
      if (t.widget<FilledButton>(find.widgetWithText(FilledButton, 'OK')).onPressed == null) fail('15 war beim Öffnen erlaubt');
      await tap(t, 'OK');
      expect(find.text('5 Stück im Bestand'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      await close(t);
    });

    testWidgets('die Zahl lässt sich auch eintippen, mit großer Schrift in einer Zeile', (t) async {
      backend.addProduct(eggs, 'Eier', location: 2, packageSize: 10);
      await open(t);
      await scan(t);
      await tap(t, 'Ohne MHD');
      await tap(t, '10');
      final field = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField));
      for (final wrong in ['', '0', '1001']) {
        await t.enterText(field, wrong);
        await t.pump();
        expect(t.widget<FilledButton>(find.widgetWithText(FilledButton, 'OK')).onPressed, isNull, reason: wrong);
      }
      await t.enterText(field, '240');
      await t.pump();
      await tap(t, 'OK');
      expect(find.text('240'), findsOneWidget);
      final low = t.getSize(find.text('240')).height;
      t.platformDispatcher.textScaleFactorTestValue = 1.9;
      await t.pump();
      expect(t.getSize(find.text('240')).height, lessThan(low * 1.9), reason: 'eine Zeile');
      await tapStore(t);
      expect(backend.inventory.single['quantity'], 240);
      await close(t);
    });

    testWidgets('ändern lässt es sich nur, wenn der Server es sich merkt', (t) async {
      backend.version = '1.0.3';
      await OfflineCache.refresh();
      for (final (version, known, changeable) in [
        ('1.0.4', false, false), ('1.0.5', false, true), ('1.0.5', true, false), ('1.0.6', true, true), //
      ]) {
        // Der Server kann neuer geworden sein, während die App lief.
        backend
          ..version = version
          ..products.clear()
          ..suggestions[rice] = 'Neu';
        if (known) backend.addProduct(rice, 'Bekannt', location: 2);
        await open(t);
        ocr.nextBarcode = rice;
        await run(t);
        ocr.nextBarcode = null;
        await tap(t, 'Ohne MHD');
        final reason = '$version, ${known ? 'bekannt' : 'neu'}';
        expect(question, changeable && !known ? findsOneWidget : findsNothing, reason: reason);
        if (changeable && !known) await answer(t, 1);
        expect(find.text('Ändern'), changeable ? findsOneWidget : findsNothing, reason: reason);
        expect(find.text('Stück pro Packung: 1'), changeable ? findsOneWidget : findsNothing, reason: reason);
        expect(find.text('1 Stück einlagern'), findsOneWidget);
        await close(t);
      }
    });

    testWidgets('ist das Produkt doch bekannt, bleibt die gewählte Menge', (t) async {
      backend.addProduct(eggs, 'Eier', location: 2);
      await ServerVersion.refresh();
      await open(t);
      backend.offline = true;
      await scan(t);
      await run(t, 20);
      backend.offline = false;
      await tap(t, 'Ohne MHD');
      await answer(t, 10);
      await tap(t, 'Produkt erneut suchen');
      await run(t, 10);
      expect(find.text('Ändern'), findsNothing, reason: 'Server 1.0.5 merkt es sich bei bekannten nicht');
      expect(find.text('10 Stück einlagern'), findsOneWidget);
      await close(t);
    });

    group('ab Server 1.0.6 auch bei bekannten Produkten', () {
      setUp(() => backend
        ..version = '1.0.6'
        ..addProduct(eggs, 'Eier', location: 2));

      testWidgets('weicht die ohne Verbindung gewählte Zahl ab, steht die bisherige dabei', (t) async {
        backend.products.single['package_size'] = 6;
        await ServerVersion.refresh();
        await open(t);
        backend.offline = true;
        await scan(t);
        await run(t, 20);
        backend.offline = false;
        await tap(t, 'Ohne MHD');
        await answer(t, 10);
        final note = find.text('Bisher gemerkt: 6 Stück pro Packung.');
        expect(note, findsNothing);
        await tap(t, 'Produkt erneut suchen');
        await run(t, 10);
        expect(find.text('Stück pro Packung: 10'), findsOneWidget);
        expect(find.text('10 Stück einlagern'), findsOneWidget);
        expect(note, findsOneWidget);
        await choose(t, 6);
        expect(note, findsNothing);
        await close(t);
      });

      testWidgets('wer noch einmal dieselbe Zahl wählt, ändert am Produkt nichts', (t) async {
        backend.products.single['package_size'] = 10;
        await open(t);
        await scan(t);
        await tap(t, 'Ohne MHD');
        await press(t, find.text('+ Packung'));
        await choose(t, 10);
        await tapStore(t);
        final body = bodyOf(backend.sent('POST', '/inventory').single);
        expect((body['quantity'], body.containsKey('package_size')), (20, false));
        await close(t);
      });

      testWidgets('10 Eier einstellen, zwei Packungen buchen, auch ohne Administratorrechte', (t) async {
        FoodStockApiClient().setAccessToken('test');
        backend.admin = false;
        await AuthService().loadUser();
        await open(t);
        await scan(t);
        await tap(t, 'Ohne MHD');
        await choose(t, 10);
        expect(find.text('1 Packung = 10 Stück'), findsOneWidget);
        expect(find.text('10 Stück einlagern'), findsOneWidget);
        await press(t, find.text('+ Packung'), 2);
        await press(t, find.text('− Packung'));
        expect(find.text('2 Packungen = 20 Stück'), findsOneWidget);
        await tapStore(t);
        final first = bodyOf(backend.sent('POST', '/inventory').single);
        expect((first['quantity'], first['package_size']), (20, 10));
        expect(backend.sent('PATCH', '/products/1'), isEmpty);

        await scan(t);
        await tap(t, 'Ohne MHD');
        expect(find.text('1 Packung = 10 Stück'), findsOneWidget, reason: 'beim nächsten Mal steht es da');
        await tapStore(t);
        final second = bodyOf(backend.sent('POST', '/inventory').last);
        expect((second['quantity'], second.containsKey('package_size')), (10, false));
        await close(t);
      });

      testWidgets('eine eingetippte Menge bleibt, und abbrechen ändert nichts', (t) async {
        backend.products.single['package_size'] = 10;
        await open(t);
        await scan(t);
        await tap(t, 'Ohne MHD');
        await press(t, find.byTooltip('Weniger'), 3);
        await tap(t, 'Ändern');
        await tap(t, 'Abbrechen');
        expect(find.text('Stück pro Packung: 10'), findsOneWidget);
        await tap(t, 'Ändern');
        final field = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField));
        for (final wrong in ['', '0', '1001']) {
          await t.enterText(field, wrong);
          await t.pump();
          expect(t.widget<FilledButton>(find.widgetWithText(FilledButton, 'OK')).onPressed, isNull, reason: wrong);
        }
        await t.enterText(field, '15');
        await t.pump();
        await tap(t, 'OK');
        expect(find.text('Stück pro Packung: 15'), findsOneWidget);
        expect(find.text('7 Stück, keine ganze Packung'), findsOneWidget);
        await tapStore(t);
        expect((backend.inventory.single['quantity'], backend.products.single['package_size']), (7, 15));
        await close(t);
      });

      testWidgets('ohne Verbindung wartet die Packungsgröße mit und gilt auf dem Handy sofort', (t) async {
        await OfflineCache.refresh();
        backend.offline = true;
        await open(t);
        await scan(t);
        await run(t, 20);
        await tap(t, 'Ohne MHD');
        await choose(t, 10);
        await tapStore(t);
        await run(t, 20);
        expect(Outbox().waiting.single.packageSize, 10);
        Outbox.restart();
        await Outbox().load();
        await scan(t);
        await run(t, 20);
        await tap(t, 'Ohne MHD');
        expect(find.text('1 Packung = 10 Stück'), findsOneWidget, reason: 'aus der wartenden Buchung');

        backend.offline = false;
        await Outbox().flush();
        expect((backend.inventory.single['quantity'], backend.products.single['package_size']), (10, 10));
        final (product, _, _) = (await OfflineCache.find(eggs))!;
        expect((product.stock, product.packageSize), (10, 10), reason: 'auch ohne neu zu laden');
        await close(t);
      });

      testWidgets('ein Server, der sie sich nicht merkt, ändert auch auf dem Handy nichts', (t) async {
        await OfflineCache.refresh();
        backend.version = '1.0.5';
        await ServerVersion.refresh();
        await Outbox().book(PendingBooking(
            server: ApiConfig.baseUrl, createdAt: DateTime.now(), addId: 'a', productId: 1, barcode: eggs, //
            name: 'Eier', quantity: 10, packageSize: 10));
        expect((await OfflineCache.find(eggs))!.$1.packageSize, 1);
      });

      testWidgets('die Antwort des Servers ändert nichts, was hier gewählt ist', (t) async {
        final product = backend.products.single;
        await OfflineCache.refresh();
        product['package_size'] = 6;
        final answer = backend.slowReads['/scan/$eggs'] = Completer();
        await open(t);
        FoodStockApiClient().reachable = false;
        await scan(t);
        await tap(t, 'Ohne MHD');
        expect(find.text('Stück pro Packung: 1'), findsOneWidget);
        await tap(t, 'Ändern');
        answer.complete();
        await run(t, 10);
        await tapChip(t, 10);
        expect(find.text('1 Packung = 10 Stück'), findsOneWidget);
        await tapStore(t);
        expect((backend.inventory.single['quantity'], product['package_size']), (10, 10));
        await close(t);
      });

      testWidgets('bei einem Minus zählt die ganze Packung', (t) async {
        backend.stockUp(1, 3, null);
        backend.inventory.last['status'] = 'missing';
        await open(t);
        await scan(t);
        await tap(t, 'Ohne MHD');
        await choose(t, 10);
        await tapStore(t);
        expect(find.textContaining('Waren sie aus diesen 10?'), findsOneWidget);
        await tap(t, 'Ja, dann sind es noch 7');
        await run(t, 5);
        final body = bodyOf(backend.sent('POST', '/inventory').single);
        expect((body['quantity'], body['package_size'], body['settle_missing']), (10, 10, true));
        expect(find.text('10 × Eier eingelagert, jetzt 7 im Bestand'), findsOneWidget);
        await close(t);
      });

      testWidgets('steht im Namen eines bekannten Produkts eine Zahl, gilt sie erst nach dem Antippen', (t) async {
        backend.packages[eggs] = 10;
        const text = 'Im Namen stehen 10 Stück. Ist das der Inhalt einer Packung?';
        await open(t);
        for (final take in [false, true]) {
          await scan(t);
          await tap(t, 'Ohne MHD');
          expect(find.text(text), findsOneWidget);
          expect(question, findsNothing);
          expect(find.text('1 Stück einlagern'), findsOneWidget, reason: 'nichts still übernommen');
          take ? await tap(t, '10 übernehmen') : await choose(t, 1);
          expect(find.text(text), findsNothing);
          expect(find.text('${take ? 10 : 1} Stück einlagern'), findsOneWidget);
          if (!take) await tap(t, 'Neu beginnen');
        }
        await tapStore(t);
        expect((backend.inventory.single['quantity'], backend.products.single['package_size']), (10, 10));
        await close(t);
      });

      testWidgets('die Zahl von Open Food Facts ist hervorgehoben, gilt aber erst nach dem Antippen', (t) async {
        backend
          ..suggestions[rice] = 'Kaugummi'
          ..packages[rice] = 15;
        await open(t);
        for (final size in [6, 15]) {
          ocr.nextBarcode = rice;
          await run(t);
          ocr.nextBarcode = null;
          await tap(t, 'Ohne MHD');
          expect(find.text('Laut Open Food Facts sind es 15. Bitte antippen, was stimmt.'), findsOneWidget);
          final buttons = find.descendant(of: question, matching: find.bySubtype<ButtonStyleButton>());
          expect([for (final b in t.widgetList<ButtonStyleButton>(buttons)) (b.runtimeType, (b.child! as Text).data)], [
            (OutlinedButton, '1'), (OutlinedButton, '6'), (OutlinedButton, '10'), (FilledButton, '15'), //
            (OutlinedButton, 'Andere'),
          ]);
          expect(find.text('1 Stück einlagern'), findsOneWidget, reason: 'nichts still übernommen');
          await answer(t, size);
          expect(find.text('1 Packung = $size Stück'), findsOneWidget);
          if (size == 6) await tap(t, 'Neu beginnen');
        }
        await chooseLocation(t, 'Keller');
        await tapStore(t);
        expect((backend.inventory.single['quantity'], backend.products.last['package_size']), (15, 15));
        await close(t);
      });

      testWidgets('ohne Überlauf auf einem schmalen Handy mit doppelter Schrift', (t) async {
        backend.packages[eggs] = 10;
        await open(t);
        t.view.physicalSize = const Size(960, 1700);
        t.platformDispatcher.textScaleFactorTestValue = 2;
        await scan(t);
        await tap(t, 'Ohne MHD');
        expect(find.text('10 übernehmen'), findsOneWidget);
        await tap(t, 'Neu beginnen');
        backend
          ..products.clear()
          ..suggestions[eggs] = 'Eier';
        await scan(t);
        await tap(t, 'Ohne MHD');
        final missing = find.text('Es fehlt noch: Stück pro Packung');
        expect(missing, findsOneWidget);
        await answer(t, 'Andere');
        t.view.viewInsets = const FakeViewPadding(bottom: 750); // Tastatur
        await run(t, 5);
        expect(missing, findsNothing);
        t.view.viewInsets = FakeViewPadding.zero;
        await tapChip(t, 24);
        await press(t, find.text('+ Packung'), 3);
        await press(t, find.byTooltip('Mehr'));
        expect(find.text('4 Packungen und 1 Stück = 97 Stück'), findsOneWidget);
        await close(t);
      });
    });
  });

  group('Einlagern bei einem Bestand im Minus', () {
    const question = 'Schon etwas entnommen?';
    void missing(int quantity) {
      backend.stockUp(1, quantity, null);
      backend.inventory.last['status'] = 'missing';
    }

    List<Object?> packages() => [
          for (final i in backend.inventory)
            if (i['status'] == 'active' && i['quantity'] != 0) i['quantity'],
        ];
    setUp(() => backend
      ..version = '1.0.4'
      ..addProduct(milk, 'Milch', location: 2));

    /// Scannt die Milch, stellt die Menge ein und tippt auf „Einlagern“.
    Future<void> store(WidgetTester t, int quantity) async {
      ocr.nextBarcode = milk;
      await run(t);
      ocr.nextBarcode = null;
      await tap(t, 'Ohne MHD');
      for (var i = 1; i < quantity; i++) {
        await t.ensureVisible(find.byTooltip('Mehr'));
        await t.tap(find.byTooltip('Mehr'));
        await t.pump();
      }
      await tapStore(t);
    }

    testWidgets('das Minus gehört nicht zum nächsten Artikel', (t) async {
      missing(3);
      await open(t);
      ocr.nextBarcode = milk;
      await run(t);
      ocr.nextBarcode = null;
      await tap(t, 'Ohne MHD');
      await tap(t, 'Neu beginnen');
      backend.offline = true;
      ocr.nextBarcode = rice;
      await run(t, 20);
      ocr.nextBarcode = null;
      await tap(t, 'Ohne MHD');
      await t.enterText(find.widgetWithText(TextField, 'Produkt'), 'Reis');
      await tapStore(t);
      expect(find.text(question), findsNothing);
      expect(Outbox().waiting.single.alreadyTaken, isNull);
      await close(t);
    });

    for (final (what, left) in [('', 3), (', auch wenn zugleich weniger fehlt', 2)]) {
      testWidgets('verschwindet der Lagerort hinter der Frage, wird nicht woanders eingelagert$what', (t) async {
        missing(3);
        await open(t);
        ocr.nextBarcode = milk;
        await run(t);
        ocr.nextBarcode = null;
        await tap(t, 'Ohne MHD');
        await t.ensureVisible(find.byType(DropdownButton<int>));
        await t.tap(find.byType(DropdownButton<int>));
        await run(t, 5);
        await tap(t, 'Keller');
        await tapStore(t);
        expect(find.text(question), findsOneWidget);
        backend.locations.first['active'] = false;
        backend.inventory.last['quantity'] = left;
        for (final state in [
          AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused, //
          AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed,
        ]) {
          t.binding.handleAppLifecycleStateChanged(state);
        }
        await run(t, 10);
        await tap(t, 'Nein, es ist 1');
        await run(t, 5);
        expect(backend.sent('POST', '/inventory'), isEmpty);
        expect(find.textContaining('Den gewählten Lagerort gibt es nicht mehr'), findsOneWidget);
        await tapStore(t);
        expect(find.textContaining('$left Stück wurden schon vorher entnommen.'), findsOneWidget);
        await tap(t, 'Nein, es ist 1');
        expect(bodyOf(backend.sent('POST', '/inventory').single)['storage_location_id'], 2);
        await close(t);
      });
    }

    for (final (gap, quantity, text, answer, settle, left, stock, done) in [
      (2, 6, '2 Stück wurden schon vorher entnommen. Waren sie aus diesen 6?', 'Ja, dann sind es noch 4', true, [4], 4,
          '6 × Milch eingelagert, jetzt 4 im Bestand'),
      (2, 6, '2 Stück wurden schon vorher entnommen. Waren sie aus diesen 6?', 'Nein, es sind 6', false, [6], 6,
          '6 × Milch eingelagert, jetzt 6 im Bestand'),
      (1, 1, '1 Stück wurde schon vorher entnommen. War es aus dieser Packung?', 'Ja, es ist nichts mehr da', true,
          <int>[], 0, '1 × Milch eingelagert, jetzt 0 im Bestand'),
      (8, 6, 'es fehlen weiter 2 Stück', 'Ja, es ist nichts mehr da', true, <int>[], -2,
          '6 × Milch eingelagert, jetzt -2 im Bestand'),
      (8, 6, 'es fehlen weiter 2 Stück', 'Nein, es sind 6', false, [6], 6,
          '6 × Milch eingelagert, jetzt 6 im Bestand'),
    ]) {
      testWidgets('-$gap und $quantity dazu: $answer', (t) async {
        missing(gap);
        await open(t);
        await store(t, quantity);
        expect(find.text(question), findsOneWidget);
        expect(find.textContaining(text), findsOneWidget);
        expect(backend.sent('POST', '/inventory'), isEmpty);
        await tap(t, answer);
        expect(bodyOf(backend.sent('POST', '/inventory').single)['settle_missing'], settle);
        expect(packages(), left);
        expect(find.text(done), findsOneWidget);
        ocr.nextBarcode = milk;
        await run(t);
        ocr.nextBarcode = null;
        await tap(t, 'Ohne MHD');
        expect(find.text('Bekannt, aktuell $stock im Bestand'), findsOneWidget);
        await close(t);
      });
    }

    testWidgets('Abbrechen bucht nichts und behält die Eingaben', (t) async {
      missing(2);
      await open(t);
      await store(t, 3);
      await tap(t, 'Abbrechen');
      expect(find.text(question), findsNothing);
      expect(backend.sent('POST', '/inventory'), isEmpty);
      await tapStore(t);
      await tap(t, 'Ja, dann ist es noch 1');
      expect(packages(), [1]);
      await close(t);
    });

    testWidgets('ändert sich der Bestand während der Frage, wird neu gefragt', (t) async {
      missing(2);
      await open(t);
      await store(t, 6);
      missing(1);
      for (final s in [
        AppLifecycleState.inactive, AppLifecycleState.hidden, //
        AppLifecycleState.inactive, AppLifecycleState.resumed,
      ]) {
        t.binding.handleAppLifecycleStateChanged(s);
      }
      await run(t);
      await tap(t, 'Ja, dann sind es noch 4');
      expect(backend.sent('POST', '/inventory'), isEmpty);
      await tap(t, 'Ja, dann sind es noch 3');
      expect(packages(), [3]);
      await close(t);
    });

    testWidgets('bucht inzwischen jemand anders, zählt die Antwort des Servers', (t) async {
      missing(2);
      await open(t);
      await store(t, 6);
      missing(1);
      await tap(t, 'Ja, dann sind es noch 4');
      expect(find.text('6 × Milch eingelagert, jetzt 3 im Bestand'), findsOneWidget);
      await close(t);
    });

    for (final (name, prepare) in <(String, void Function())>[
      ('ohne Minus', () {}),
      ('mit Packungen', () => backend.stockUp(1, 2, '2031-05-01')),
      ('neben Packungen aus der Zeit vor 1.0.4', () {
        backend.stockUp(1, 1, '2031-05-01');
        missing(3);
      }),
      ('Server 1.0.3', () {
        backend.version = '1.0.3';
        missing(2);
      }),
    ]) {
      testWidgets('keine Frage: $name', (t) async {
        prepare();
        await open(t);
        await store(t, 2);
        expect(find.text(question), findsNothing);
        expect(bodyOf(backend.sent('POST', '/inventory').single).containsKey('settle_missing'), isFalse);
        expect(find.text('2 × Milch eingelagert'), findsOneWidget);
        await close(t);
      });
    }

    testWidgets('ohne Verbindung zählt Wartendes mit, die Antwort geht später raus', (t) async {
      backend.stockUp(1, 1, '2031-05-01');
      await OfflineCache.refresh();
      // Online entnimmt jemand mehr, als eingelagert war. Das Handy merkt sich das Minus.
      await Outbox().book(PendingBooking(
          server: ApiConfig.baseUrl, createdAt: DateTime.now(), takeId: 'a', productId: 1, barcode: milk, //
          name: 'Milch', quantity: 3));
      ServerVersion.restart();
      backend.offline = true;
      await open(t);
      await store(t, 6);
      expect(find.textContaining('2 Stück wurden schon vorher entnommen.'), findsOneWidget);
      await tap(t, 'Ja, dann sind es noch 4');
      expect(find.textContaining('6 × Milch eingelagert, 2 davon schon entnommen. Auf dem Handy'), findsOneWidget);

      // Beim nächsten Mal ist das Minus schon verrechnet.
      await store(t, 1);
      expect(find.text(question), findsNothing);
      await tap(t, '2 Buchungen warten');
      await t.pumpAndSettle();
      expect(find.textContaining('2 davon schon entnommen'), findsOneWidget);
      await t.pageBack();
      await run(t);
      await tap(t, 'Auslagern');
      ocr.nextBarcode = milk;
      await run(t);
      ocr.nextBarcode = null;
      expect(find.text('5 Stück im Bestand'), findsOneWidget);

      backend.offline = false;
      await Outbox().flush();
      final answers = [for (final r in backend.sent('POST', '/inventory')) bodyOf(r)['settle_missing']];
      expect(answers, containsAll([true, null]));
      expect(packages(), [4, 1]);
      await close(t);
    });

    testWidgets('ist der Server inzwischen zu alt, wird nichts gebucht und danach ohne Frage', (t) async {
      missing(2);
      await open(t);
      await store(t, 6);
      backend.version = '1.0.3';
      await tap(t, 'Ja, dann sind es noch 4');
      expect(find.text('Zum Verrechnen mit schon Entnommenem braucht der Server FoodStock 1.0.4 oder neuer.'),
          findsOneWidget);
      expect(backend.sent('POST', '/inventory'), isEmpty);
      await tapStore(t);
      expect(find.text(question), findsNothing);
      expect(bodyOf(backend.sent('POST', '/inventory').single).containsKey('settle_missing'), isFalse);
      await close(t);
    });
  });

  group('entferntes Produkt', () {
    setUp(() {
      backend
        ..addProduct(milk, 'Milch', location: 1, brand: 'Hof')['active'] = false
        ..stockUp(1, 2, '2031-05-01', location: 1);
      FoodStockApiClient().setAccessToken('angemeldet');
      addTearDown(() => AuthService.user.value = null);
    });

    Future<void> scan(WidgetTester t) async {
      ocr
        ..nextBarcode = milk
        ..nextText = 'MHD 12.05.2031';
      await run(t);
      ocr.nextBarcode = null;
    }

    bool canStore(WidgetTester t) =>
        t.widget<FilledButton>(find.ancestor(of: storeButton, matching: find.byType(FilledButton))).onPressed != null;

    testWidgets('Administrator holt es beim Einlagern zurück', (t) async {
      await AuthService().loadUser();
      await OfflineCache.refresh();
      await open(t);
      ocr
        ..nextBarcode = milk
        ..nextText = '';
      await run(t);
      ocr.nextBarcode = null;
      expect(find.textContaining('„Hof Milch“ wurde aus der Produktliste entfernt'), findsOneWidget,
          reason: 'fällt schon vor der Aufnahme des MHD auf');
      ocr.nextText = 'MHD 12.05.2031';
      await run(t);
      await tap(t, 'Übernehmen');
      expect(find.text('Entfernt, aktuell 2 im Bestand'), findsOneWidget);
      expect(find.text('Es fehlt noch: Zurückholen des Produkts'), findsOneWidget);
      expect(canStore(t), isFalse);

      backend.failFor = '/products/1';
      await tap(t, 'Zurückholen');
      expect(find.textContaining('nicht erreichbar'), findsOneWidget);
      expect(canStore(t), isFalse);
      await tap(t, 'Zurückholen');
      expect(bodyOf(backend.sent('PATCH', '/products/1').last), {'name': 'Milch', 'active': true});
      expect(find.text('Hof Milch ist wieder da'), findsOneWidget);
      expect(find.textContaining('entfernt'), findsNothing);
      expect(find.text('MHD 12.05.2031'), findsOneWidget, reason: 'Eingaben bleiben');
      await tapStore(t);
      expect(backend.inventory.last, containsPair('expiration_date', '2031-05-12'));

      // Auch ohne Verbindung gilt es jetzt wieder als vorhanden.
      backend.offline = true;
      await scan(t);
      expect(find.textContaining('entfernt'), findsNothing);
      await close(t);
    });

    testWidgets('andere Benutzer sehen, warum Einlagern nicht geht', (t) async {
      backend.admin = false;
      await AuthService().loadUser();
      await open(t);
      await scan(t);
      await tap(t, 'Übernehmen');
      expect(find.textContaining('wenn ein Administrator es zurückholt'), findsOneWidget);
      expect(find.text('Zurückholen'), findsNothing);
      expect(canStore(t), isFalse);
      // Inzwischen hat es ein Administrator zurückgeholt.
      backend.products.first['active'] = true;
      for (final s in [
        AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed, //
      ]) {
        t.binding.handleAppLifecycleStateChanged(s);
      }
      await run(t);
      expect(find.textContaining('entfernt'), findsNothing);
      expect(canStore(t), isTrue);
      await close(t);
    });

    for (final offline in [false, true]) {
      testWidgets('Restbestand auslagern ${offline ? 'ohne' : 'mit'} Verbindung', (t) async {
        await OfflineCache.refresh();
        backend.offline = offline;
        await open(t);
        await tap(t, 'Auslagern');
        await scan(t);
        expect(find.textContaining('Was noch da ist, kannst du auslagern.'), findsOneWidget);
        expect(find.text('2 Stück im Bestand'), findsOneWidget);
        await tap(t, 'Auslagern');
        backend.offline = false;
        await Outbox().flush();
        expect(backend.inventory.single['quantity'], 1);
        await close(t);
      });
    }
  });

  group('Auslagern', () {
    setUp(() {
      backend
        ..addProduct(milk, 'Milch', location: 1)
        ..stockUp(1, 2, '2031-08-01', location: 1)
        ..stockUp(1, 1, '2031-05-01', location: 2);
    });

    Future<void> scanOut(WidgetTester t) async {
      await open(t);
      await tap(t, 'Auslagern');
      ocr.nextBarcode = milk;
      await run(t);
      ocr.nextBarcode = null;
    }

    testWidgets('zeigt das früheste MHD zuerst und begrenzt die Menge', (t) async {
      await scanOut(t);
      expect(find.text('3 Stück im Bestand'), findsOneWidget);
      expect(find.textContaining('1 × 01.05.2031'), findsOneWidget);
      expect(find.textContaining('01.08.2031'), findsNothing);
      for (var i = 0; i < 5; i++) {
        await t.tap(find.byTooltip('Mehr'), warnIfMissed: false);
        await t.pump();
      }
      expect(find.textContaining('2 × 01.08.2031'), findsOneWidget);
      await t.tap(find.byTooltip('Weniger'));
      await t.pump();
      await tap(t, 'Auslagern');
      expect(bodyOf(backend.sent('POST', '/products/1/consume').single)['quantity'], 2);
      await close(t);
    });

    testWidgets('Rückkehr in die App: neuer Bestand, gewählte Menge bleibt', (t) async {
      await scanOut(t);
      await t.tap(find.byTooltip('Mehr'));
      await t.pump();
      Future<void> comeBack() async {
        for (final s in [
          AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused, //
          AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed,
        ]) {
          t.binding.handleAppLifecycleStateChanged(s);
        }
        await run(t, 5);
      }

      backend.stockUp(1, 4, '2031-04-01');
      await comeBack();
      expect(find.text('7 Stück im Bestand'), findsOneWidget);
      expect(find.textContaining('2 × 01.04.2031'), findsOneWidget);

      // Ohne Verbindung bleibt das Formular stehen, gekennzeichnet als älterer Stand.
      backend.offline = true;
      await comeBack();
      expect(find.text('7 Stück im Bestand'), findsOneWidget);
      expect(find.textContaining('Keine Verbindung. Stand von heute'), findsOneWidget);
      expect(find.textContaining('2 × 01.04.2031'), findsOneWidget);
      await close(t);
    });

    testWidgets('Geöffnet: scheitert das Zurückbuchen, geht es aus der Warteschlange weiter', (t) async {
      await scanOut(t);
      await tap(t, 'Geöffnet');
      backend.answers['/inventory'] = (422, {'detail': 'Lagerort fehlt'});
      await tap(t, 'OK');
      expect(find.textContaining('noch nicht mit neuem MHD zurückgebucht: Lagerort fehlt'), findsOneWidget);
      expect(find.text('1 abgelehnt, bitte ansehen'), findsOneWidget);
      backend.answers.clear();
      await tap(t, '1 Buchung wartet');
      await t.pumpAndSettle();
      await tap(t, 'Erneut senden');
      expect(find.textContaining('Alles gesendet'), findsOneWidget);
      final now = DateTime.now(), until = DateTime(now.year, now.month, now.day + 3);
      final active = backend.inventory.where((i) => (i['quantity'] as int) > 0).toList();
      expect(active.fold<int>(0, (s, i) => s + (i['quantity'] as int)), 3);
      expect(active.last['expiration_date'], until.toIso8601String().substring(0, 10));
      expect(active.last['storage_location_id'], 2);

      // Auf der Scan-Seite steht danach nicht mehr, dass etwas fehlt.
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.textContaining('noch nicht mit neuem MHD zurückgebucht'), findsNothing);
      expect(find.textContaining('Inzwischen gesendet.'), findsOneWidget);
      await close(t);
    });

    testWidgets('Geöffnet: nach einem Serverfehler verschwindet die Meldung, sobald alles gebucht ist', (t) async {
      await scanOut(t);
      await tap(t, 'Geöffnet');
      backend.answers['/inventory'] = (500, {'detail': 'Interner Fehler'});
      await tap(t, 'OK');
      expect(find.textContaining('noch nicht mit neuem MHD zurückgebucht'), findsOneWidget);
      await Outbox().flush();
      await run(t, 5);
      expect(find.textContaining('noch nicht mit neuem MHD zurückgebucht'), findsOneWidget, reason: 'es fehlt noch');
      backend.answers.clear();
      await Outbox().flush();
      await run(t, 5);
      expect(find.textContaining('noch nicht mit neuem MHD zurückgebucht'), findsNothing);
      expect(find.textContaining('Inzwischen gesendet.'), findsOneWidget);
      await close(t);
    });

    group('Packung wählen', () {
      const choose = 'Andere Packung wählen', consume = '/products/1/consume';
      List<Object?> quantities() => [for (final i in backend.inventory) i['quantity']];
      setUp(() => backend.version = '1.0.4');

      Future<void> comeBack(WidgetTester t) async {
        for (final s in [
          AppLifecycleState.inactive, AppLifecycleState.hidden, //
          AppLifecycleState.inactive, AppLifecycleState.resumed,
        ]) {
          t.binding.handleAppLifecycleStateChanged(s);
        }
        await run(t, 5);
      }

      testWidgets('ohne Wahl bleibt es bei der zuerst ablaufenden', (t) async {
        await scanOut(t);
        expect(find.text(choose), findsOneWidget);
        await tap(t, 'Auslagern');
        expect(bodyOf(backend.sent('POST', consume).single), isNot(contains('inventory_id')));
        expect(quantities(), [2, 0]);
        await close(t);
      });

      testWidgets('die gewählte begrenzt die Menge und wird gebucht', (t) async {
        await scanOut(t);
        for (var i = 0; i < 2; i++) {
          await t.tap(find.byTooltip('Mehr'));
          await t.pump();
        }
        await tap(t, choose);
        expect(find.text('Zuerst ablaufende'), findsOneWidget);
        expect(find.text('Kühlschrank, 1 Stück'), findsOneWidget);
        expect(find.textContaining('01.05.2031'), findsWidgets);
        await tap(t, 'Keller, 2 Stück');
        expect(find.text('Aus dieser Packung entnehmen'), findsOneWidget);
        expect(find.textContaining('2 × 01.08.2031'), findsOneWidget, reason: 'drei sind in dieser Packung nicht');
        expect(find.textContaining('01.05.2031'), findsNothing);
        expect(find.text('3 Stück im Bestand'), findsOneWidget);
        await t.tap(find.byTooltip('Mehr'), warnIfMissed: false);
        await t.pump();
        await tap(t, 'Auslagern');
        expect(bodyOf(backend.sent('POST', consume).single),
            allOf(containsPair('inventory_id', 1), containsPair('quantity', 2)));
        expect(quantities(), [0, 1]);

        // Beim nächsten Artikel gilt wieder die Vorgabe.
        ocr.nextBarcode = milk;
        await run(t);
        ocr.nextBarcode = null;
        expect(find.text('Zuerst entnehmen'), findsOneWidget);
        await close(t);
      });

      testWidgets('zurück zur Vorgabe, Abbrechen ändert nichts', (t) async {
        await scanOut(t);
        await tap(t, choose);
        await tap(t, 'Keller, 2 Stück');
        await tap(t, choose);
        await tap(t, 'Abbrechen');
        expect(find.text('Aus dieser Packung entnehmen'), findsOneWidget);
        await tap(t, choose);
        await tap(t, 'Zuerst ablaufende');
        expect(find.text('Zuerst entnehmen'), findsOneWidget);
        await tap(t, 'Auslagern');
        expect(bodyOf(backend.sent('POST', consume).single), isNot(contains('inventory_id')));
        await close(t);
      });

      testWidgets('Geöffnet entnimmt aus der gewählten und lagert am selben Ort ein', (t) async {
        await scanOut(t);
        await tap(t, choose);
        await tap(t, 'Keller, 2 Stück');
        await tap(t, 'Geöffnet');
        await tap(t, 'OK');
        expect(quantities(), [1, 1, 1]);
        expect(backend.inventory.last['storage_location_id'], 1);
        await close(t);
      });

      testWidgets('nur wenn Packungen sich unterscheiden', (t) async {
        backend.inventory.last
          ..['expiration_date'] = '2031-08-01'
          ..['storage_location_id'] = 1;
        await scanOut(t);
        expect(find.text('3 Stück im Bestand'), findsOneWidget);
        expect(find.text(choose), findsNothing);
        await close(t);
      });

      testWidgets('nicht auf einem Server, der sie übersehen würde', (t) async {
        backend.version = '1.0.3';
        await scanOut(t);
        expect(find.text('3 Stück im Bestand'), findsOneWidget);
        expect(find.text(choose), findsNothing);
        // Der Server ist inzwischen aktualisiert.
        backend.version = '1.0.4';
        await comeBack(t);
        expect(find.text(choose), findsOneWidget);
        await tap(t, choose);
        await tap(t, 'Keller, 2 Stück');
        // Und wieder zurück, während das Formular offen ist.
        backend.version = '1.0.3';
        await tap(t, 'Auslagern');
        expect(find.textContaining('braucht der Server FoodStock 1.0.4 oder neuer'), findsOneWidget);
        expect(find.textContaining('Jetzt gilt wieder die zuerst ablaufende.'), findsOneWidget);
        expect(find.text(choose), findsNothing);
        expect(backend.sent('POST', consume), isEmpty);
        expect(quantities(), [2, 1]);
        await close(t);
      });

      testWidgets('ohne Verbindung, die Liste nennt die Packung', (t) async {
        await OfflineCache.refresh();
        ServerVersion.restart();
        backend.offline = true;
        await scanOut(t);
        await tap(t, choose);
        await tap(t, 'Keller, 2 Stück');
        await tap(t, 'Auslagern');
        await tap(t, '1 Buchung wartet');
        await t.pumpAndSettle();
        expect(find.textContaining('aus der Packung MHD 01.08.2031, Keller'), findsOneWidget);
        await t.pageBack();
        await run(t);

        // Dieselbe Packung noch einmal: Es fehlt schon ein Stück.
        ocr.nextBarcode = milk;
        await run(t);
        ocr.nextBarcode = null;
        expect(find.text('2 Stück im Bestand'), findsOneWidget);
        await tap(t, choose);
        expect(find.text('Keller, 1 Stück'), findsOneWidget);
        await tap(t, 'Abbrechen');

        backend.offline = false;
        await Outbox().flush();
        expect(quantities(), [1, 1]);
        await close(t);
      });

      testWidgets('was noch auf den Server wartet, ist nicht wählbar', (t) async {
        await OfflineCache.refresh();
        backend.offline = true;
        await Outbox().book(PendingBooking(
            server: ApiConfig.baseUrl, createdAt: DateTime.now(), addId: 'a', productId: 1, barcode: milk, //
            name: 'Milch', quantity: 4, expirationDate: DateTime(2031, 9, 1), locationId: 1));
        await scanOut(t);
        expect(find.text('7 Stück im Bestand'), findsOneWidget);
        await tap(t, choose);
        await tap(t, 'Keller, 4 Stück, wartet noch auf den Server');
        expect(find.text('Aus welcher Packung?'), findsOneWidget, reason: 'der Dialog bleibt offen');
        await tap(t, 'Abbrechen');
        await close(t);
      });

      testWidgets('ist sie inzwischen weg, wird das gesagt und nichts anderes gebucht', (t) async {
        await scanOut(t);
        await tap(t, choose);
        await tap(t, 'Keller, 2 Stück');
        backend.inventory.first['quantity'] = 0;
        await tap(t, 'Auslagern');
        expect(find.textContaining('Diese Packung ist nicht mehr im Bestand'), findsOneWidget);
        expect(find.textContaining('Jetzt gilt wieder die zuerst ablaufende.'), findsOneWidget);
        expect(find.text('1 Stück im Bestand'), findsOneWidget);
        expect(quantities(), [0, 1]);
        expect(Outbox().waiting, isEmpty);

        // Dasselbe, wenn es schon bei der Rückkehr in die App auffällt.
        backend.stockUp(1, 2, '2031-08-01', location: 1);
        await comeBack(t);
        await tap(t, choose);
        await tap(t, 'Keller, 2 Stück');
        backend.inventory.last['quantity'] = 0;
        await comeBack(t);
        expect(find.textContaining('Die gewählte Packung steht nicht mehr zur Wahl.'), findsOneWidget);
        await close(t);
      });

      testWidgets('fällt sie weg, während „Geöffnet“ fragt, wird keine andere geöffnet', (t) async {
        await scanOut(t);
        await tap(t, choose);
        await tap(t, 'Keller, 2 Stück');
        await tap(t, 'Geöffnet');
        backend.inventory.first['quantity'] = 0;
        await comeBack(t);
        await tap(t, 'OK');
        expect(quantities(), [0, 1]);
        expect(find.textContaining('Die gewählte Packung steht nicht mehr zur Wahl.'), findsOneWidget);
        await close(t);
      });
    });
  });

  testWidgets('Kamera ist aus, wenn der Tab oder die App nicht sichtbar ist', (t) async {
    await open(t);
    expect(hw.openNow, 1);
    active.value = false;
    await run(t, 5);
    expect(hw.openNow, 0);
    active.value = true;
    await run(t, 5);
    expect(hw.openNow, 1);
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await run(t, 5);
    expect(hw.openNow, 0);
    for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await run(t, 5);
    expect(hw.openNow, 1);
    expect(hw.maxOpen, 1);
    await close(t);
  });

  testWidgets('Kamera abgelehnt: der Hinweis bleibt stehen, nach dem Erlauben startet sie von selbst', (t) async {
    void lifecycle(List<AppLifecycleState> states) => states.forEach(t.binding.handleAppLifecycleStateChanged);
    // Android legt für die Frage ein Fenster über die App und meldet danach
    // „resumed“, auch wenn es wegen „nicht mehr fragen“ gar nichts anzeigt.
    hw
      ..denied = true
      ..permissionDelay = const Duration(milliseconds: 50)
      ..afterRequest = () => lifecycle([AppLifecycleState.inactive, AppLifecycleState.resumed]);
    await open(t);
    for (var i = 0; i < 50; i++) {
      await run(t, 1);
      expect(find.text('Einstellungen öffnen'), findsOneWidget);
    }
    expect(hw.requests, 1);

    lifecycle([AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]);
    await run(t, 5);
    hw.denied = false;
    lifecycle([AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]);
    await run(t, 5);
    expect(find.text('Einstellungen öffnen'), findsNothing);
    expect(camera.status, CameraStatus.running);
    expect(hw.requests, 1);
    await close(t);
  });

  group('neues Produkt, der Server ist nicht erreichbar, das Internet schon', () {
    const tea = '4002221050136';
    final suggested = find.textContaining('Der Vorschlag kommt direkt von Open Food Facts.');
    setUp(() {
      backend
        ..version = '1.0.8'
        ..world[tea] = {
          'product_name': 'Ostfriesentee', 'brands': 'Nordwind,Teehaus', 'categories': 'Tees,Getränke', //
          'quantity': '20 Stück',
        };
    });

    /// Scannt [code] und geht ohne MHD weiter zum Formular.
    Future<void> scan(WidgetTester t, String code) async {
      ocr.nextBarcode = code;
      await run(t);
      ocr.nextBarcode = null;
      await tap(t, 'Ohne MHD');
    }

    /// Der Server war schon da, jetzt ist die Verbindung nach Hause weg.
    Future<void> leave(WidgetTester t) async {
      await ServerVersion.refresh();
      await open(t);
      backend
        ..offline = true
        ..internet = true
        ..requests.clear();
    }

    /// Beantwortet, wie viele Stück in einer Packung sind.
    Future<void> choose(WidgetTester t, int size) async {
      final button = find.descendant(of: find.byType(PackageQuestion), matching: find.text('$size'));
      await t.ensureVisible(button);
      await t.tap(button);
      await run(t, 5);
    }

    /// Ein neues Produkt hat noch keinen Lagerort.
    Future<void> store(WidgetTester t) async {
      await t.ensureVisible(find.byType(DropdownButton<int>));
      await t.tap(find.byType(DropdownButton<int>));
      await run(t, 5);
      await tap(t, 'Keller');
      await tapStore(t);
    }

    String text(WidgetTester t, String label) =>
        t.widget<TextField>(find.widgetWithText(TextField, label)).controller!.text;

    testWidgets('der Vorschlag steht da, wird eingelagert und kommt später vollständig an', (t) async {
      await leave(t);
      await scan(t, tea);
      expect(suggested, findsOneWidget);
      expect((text(t, 'Marke'), text(t, 'Produkt')), ('Nordwind', 'Ostfriesentee'));
      expect(find.textContaining('Bitte prüfen. Kennt der Server den Barcode schon'), findsOneWidget);
      expect(find.textContaining('nicht erreichbar'), findsNothing, reason: 'ein Hinweis genügt');
      expect(find.textContaining('Laut Open Food Facts sind es 20'), findsOneWidget);
      await choose(t, 20);
      await store(t);
      expect(Outbox().waiting.single.title, 'Nordwind Ostfriesentee');
      backend.offline = false;
      await Outbox().flush();
      final product = backend.products.single;
      expect((product['name'], product['manufacturer'], product['package_size']), ('Ostfriesentee', 'Nordwind', 20));
      expect(jsonDecode(backend.sent('POST', '/products').last.body), containsPair('category', 'Tees'));
      expect(backend.inventory.single['quantity'], 20);
      await close(t);
    });

    testWidgets('gibt es das Produkt beim Server inzwischen, gelten dessen Angaben', (t) async {
      await leave(t);
      await scan(t, tea);
      await choose(t, 20);
      await store(t);
      backend
        ..addProduct(tea, 'Mein Tee', packageSize: 25)
        ..offline = false;
      await Outbox().flush();
      final product = backend.products.single;
      expect((product['name'], product['manufacturer'], product['package_size']), ('Mein Tee', null, 25));
      expect(backend.inventory.single['quantity'], 20);
      await close(t);
    });

    testWidgets('dort unbekannt ist etwas anderes als keine Verbindung, eintippen geht immer', (t) async {
      await leave(t);
      await scan(t, rice);
      expect(find.textContaining('Open Food Facts kennt diesen Barcode nicht.'), findsOneWidget);
      expect(find.textContaining('erreichbar'), findsNothing);
      await t.enterText(find.widgetWithText(TextField, 'Produkt'), 'Basmati');
      await choose(t, 1);
      await store(t);
      expect(Outbox().waiting.single.title, 'Basmati');

      backend.internet = false;
      await scan(t, tea);
      expect(find.textContaining('Weder der Server noch Open Food Facts ist erreichbar.'), findsOneWidget);
      // Der nächste Versuch fragt beide noch einmal.
      backend.internet = true;
      await tap(t, 'Produkt erneut suchen');
      expect(suggested, findsOneWidget);
      await close(t);
    });

    testWidgets('ist der Server da, fragt nur er, auch wenn er nichts weiß', (t) async {
      await ServerVersion.refresh();
      await open(t);
      await scan(t, tea);
      expect(find.text('Neues Produkt, bitte Namen eingeben'), findsOneWidget);
      await run(t, 30);
      backend.answers['/scan/$rice'] = (500, {'detail': 'Interner Fehler'});
      await tap(t, 'Neu beginnen');
      await scan(t, rice);
      await run(t, 30);
      expect(backend.askedWorld, isEmpty);
      await close(t);
    });

    testWidgets('kennt das Handy das Produkt oder wird ausgelagert, fragt die App nicht', (t) async {
      backend.addProduct(milk, 'Milch', location: 1);
      await OfflineCache.refresh();
      await leave(t);
      await scan(t, milk);
      await run(t, 30);
      await tap(t, 'Auslagern');
      ocr.nextBarcode = tea;
      await run(t, 30);
      expect(backend.askedWorld, isEmpty);
      await close(t);
    });

    testWidgets('eine Nummer, die kein Barcode ist, geht nicht an Open Food Facts', (t) async {
      await leave(t);
      await t.enterText(find.widgetWithText(TextField, 'EAN von Hand eingeben'), '12345678');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await run(t, 5);
      await tap(t, 'Ohne MHD');
      expect(find.text('Server nicht erreichbar. WLAN oder VPN prüfen.'), findsOneWidget);
      await run(t, 30);
      expect(backend.askedWorld, isEmpty);
      await close(t);
    });

    group('war der Server weg und ist vielleicht wieder da,', () {
      late Completer<void> server;
      Future<void> scanSlow(WidgetTester t) async {
        await ServerVersion.refresh();
        await open(t);
        FoodStockApiClient().reachable = false;
        server = backend.slowReads['/scan/$tea'] = Completer();
        await scan(t, tea);
      }

      testWidgets('hat er zwei Sekunden Vorsprung', (t) async {
        await scanSlow(t);
        expect(backend.askedWorld, isEmpty);
        server.complete();
        await run(t, 30);
        expect(backend.askedWorld, isEmpty);
        await close(t);
      });

      testWidgets('ersetzt seine späte Antwort den Vorschlag', (t) async {
        backend.addProduct(tea, 'Mein Tee', brand: 'Eigen');
        await scanSlow(t);
        await run(t, 20);
        expect(suggested, findsOneWidget);
        server.complete();
        await run(t, 5);
        expect(text(t, 'Produkt'), 'Eigen Mein Tee');
        expect(find.textContaining('Bekannt'), findsOneWidget);
        expect(suggested, findsNothing);
        await close(t);
      });

      testWidgets('und weiß er nichts, bleibt der Vorschlag', (t) async {
        await scanSlow(t);
        await run(t, 20);
        server.complete();
        await run(t, 5);
        expect((text(t, 'Marke'), text(t, 'Produkt')), ('Nordwind', 'Ostfriesentee'));
        expect(find.textContaining('Vorschlag von Open Food Facts, bitte prüfen'), findsOneWidget);
        expect(find.textContaining('Keine Verbindung'), findsNothing);
        await close(t);
      });
    });

    testWidgets('was schon eingetippt ist, bleibt stehen', (t) async {
      await leave(t);
      final world = backend.slowReads['/api/v2/product/$tea.json'] = Completer();
      await scan(t, tea);
      expect(find.textContaining('Die App sucht bei Open Food Facts'), findsOneWidget);
      await t.enterText(find.widgetWithText(TextField, 'Produkt'), 'Omas Tee');
      world.complete();
      await run(t, 5);
      expect((text(t, 'Marke'), text(t, 'Produkt')), ('Nordwind', 'Omas Tee'));
      await close(t);
    });

    testWidgets('eine Antwort zum vorigen Artikel landet nicht beim nächsten', (t) async {
      await leave(t);
      final world = backend.slowReads['/api/v2/product/$tea.json'] = Completer();
      await scan(t, tea);
      await tap(t, 'Neu beginnen');
      await scan(t, rice);
      world.complete();
      await run(t, 5);
      expect((text(t, 'Marke'), text(t, 'Produkt')), ('', ''));
      expect(suggested, findsNothing);
      await close(t);
    });

    testWidgets('eingelagert, bevor die Antwort da ist: die Buchung bleibt, wie sie war', (t) async {
      await leave(t);
      final world = backend.slowReads['/api/v2/product/$tea.json'] = Completer();
      await scan(t, tea);
      await t.enterText(find.widgetWithText(TextField, 'Produkt'), 'Omas Tee');
      await choose(t, 1);
      await store(t);
      world.complete();
      await run(t, 5);
      expect((Outbox().waiting.single.name, Outbox().waiting.single.brand), ('Omas Tee', ''));
      await close(t);
    });
  });
}
