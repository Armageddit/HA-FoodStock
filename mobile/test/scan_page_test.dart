import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/scan/barcode_vote.dart';
import 'package:foodstockmobile/scan/scan_camera.dart';
import 'package:foodstockmobile/scan/scan_engine.dart';
import 'package:foodstockmobile/ui/scan_page.dart';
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
    await tap(t, 'Einlagern');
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
    await tap(t, 'Einlagern');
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
    await run(t, 1);
    expect(find.text('Ruhig halten'), findsOneWidget, reason: 'Der Hinweis flackert nicht.');
    expect(find.text('Datum weiter in die Mitte halten'), findsNothing);
    expect(find.text('Erkanntes Datum'), findsNothing);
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

  testWidgets('zwei Barcodes im Bild: die Mitte zählt, sonst wird gefragt', (t) async {
    backend
      ..addProduct(milk, 'Milch', location: 1)
      ..addProduct(rice, 'Reis', location: 1);
    await open(t);
    expect(hw.current!.zoom, 1, reason: 'Barcodes brauchen Überblick');
    const left = Rect.fromLTRB(0.05, 0.4, 0.4, 0.6), right = Rect.fromLTRB(0.6, 0.4, 0.95, 0.6);
    ocr.nextHits = const [BarcodeHit(rice, right), BarcodeHit(milk, left)];
    await run(t);
    ocr.nextHits = const [];
    expect(find.text('2 Barcodes im Bild'), findsOneWidget);
    expect(find.text('Milch'), findsOneWidget);
    expect(find.text('links, $milk'), findsOneWidget);
    expect(find.text('rechts, $rice'), findsOneWidget);
    await tap(t, 'Neu scannen');
    expect(find.text('EAN von Hand eingeben'), findsOneWidget);

    ocr.nextHits = const [BarcodeHit(rice, right), BarcodeHit(milk, left)];
    await run(t);
    ocr.nextHits = const [];
    await tap(t, 'Reis');
    expect(find.text('Foto auswerten'), findsOneWidget);
    expect(find.text(rice), findsOneWidget);
    expect(hw.current!.zoom, 2, reason: 'Das MHD ist klein');
    await tap(t, 'Neu beginnen');
    expect(hw.current!.zoom, 1);

    ocr.nextHits = const [BarcodeHit(rice, right), BarcodeHit(milk, Rect.fromLTRB(0.2, 0.4, 0.55, 0.6))];
    await run(t);
    expect(find.text('2 Barcodes im Bild'), findsNothing);
    expect(find.text('Milch'), findsOneWidget);
    await close(t);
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
    await tap(t, 'Einlagern');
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

  testWidgets('Hilfe erscheint, wenn kein Datum erkannt wird, und „Ohne MHD“ geht', (t) async {
    backend.addProduct(milk, 'Milch', location: 1);
    await open(t);
    ocr.nextBarcode = milk;
    await run(t, 80);
    expect(find.textContaining('Noch kein Datum erkannt'), findsOneWidget);
    await tap(t, 'Ohne MHD');
    await tap(t, 'Einlagern');
    expect(backend.inventory.single['expiration_date'], isNull);
    await close(t);
  });

  testWidgets('fehlgeschlagenes Speichern behält alles und bucht beim zweiten Mal nicht doppelt', (t) async {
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
    await tap(t, 'Einlagern');
    expect(find.textContaining('Eingaben sind noch da'), findsOneWidget);
    expect(find.text('Hafermilch'), findsOneWidget);
    expect(find.text('MHD 12.05.2031'), findsOneWidget);

    ocr.nextBarcode = null;
    await tap(t, 'Einlagern');
    expect(backend.sent('POST', '/products'), hasLength(1));
    final sent = backend.sent('POST', '/inventory').map(bodyOf).toList();
    expect(sent, hasLength(2));
    expect(sent[0]['client_operation_id'], sent[1]['client_operation_id']);
    expect(backend.inventory, hasLength(1));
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
    expect(find.textContaining('nicht erreichbar'), findsOneWidget);
    backend.offline = false;
    ocr.nextBarcode = null;
    await tap(t, 'Produkt erneut suchen');
    expect(find.text('Milch'), findsOneWidget);
    expect(backend.products, hasLength(1));
    await close(t);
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

    testWidgets('Geöffnet: Abbruch zwischen den Buchungen wird sauber fortgesetzt', (t) async {
      await scanOut(t);
      await tap(t, 'Geöffnet');
      backend.failFor = '/inventory';
      await tap(t, 'OK');
      expect(find.textContaining('noch nicht mit neuem MHD zurückgebucht'), findsOneWidget);
      await tap(t, 'Abschließen');
      final now = DateTime.now(), until = DateTime(now.year, now.month, now.day + 3);
      final active = backend.inventory.where((i) => (i['quantity'] as int) > 0).toList();
      expect(active.fold<int>(0, (s, i) => s + (i['quantity'] as int)), 3);
      expect(active.last['expiration_date'], until.toIso8601String().substring(0, 10));
      expect(active.last['storage_location_id'], 2);
      await close(t);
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
}
