import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/main.dart';
import 'package:foodstockmobile/scan/barcode_vote.dart';
import 'package:foodstockmobile/scan/camera_frame.dart';
import 'package:foodstockmobile/scan/date_parser.dart';
import 'package:foodstockmobile/scan/frame_recognizer.dart';
import 'package:foodstockmobile/scan/plugin_camera_driver.dart';
import 'package:foodstockmobile/scan/scan_camera.dart';
import 'package:foodstockmobile/scan/scan_engine.dart';
import 'package:foodstockmobile/services/api_config.dart';
import 'package:foodstockmobile/services/auth_service.dart';
import 'package:foodstockmobile/services/inventory_service.dart';
import 'package:foodstockmobile/services/product_service.dart';
import 'package:foodstockmobile/services/storage_location_service.dart';
import 'package:foodstockmobile/ui/scan_page.dart';
import 'package:integration_test/integration_test.dart';
import 'package:uuid/uuid.dart';

import 'synthetic_frames.dart';

// Gerätetest mit echter Kamera, echter Erkennung und lokalem Test-Backend.
// Ablauf siehe README. Nie gegen ein Backend mit echten Daten starten.
const _url = String.fromEnvironment('FOODSTOCK_TEST_URL');
const _user = String.fromEnvironment('FOODSTOCK_TEST_USER');
const _password = String.fromEnvironment('FOODSTOCK_TEST_PASSWORD');

void _log(String text) => debugPrintSynchronously('GERAET $text');

/// Echte Kamera. Ist [scene] gesetzt, wird statt des Kamerabildes das
/// künstliche Bild ausgewertet, im Takt der echten Bilder.
class _SceneDriver extends PluginCameraDriver {
  static CameraFrame? scene;

  @override
  Future<void> open({required void Function(CameraFrame) onFrame, required void Function(String) onError}) =>
      super.open(onFrame: (f) => onFrame(scene ?? f), onError: onError);
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  setUpAll(() => expect(Uri.parse(_url).host, '127.0.0.1', reason: 'nur gegen ein lokales Test-Backend'));

  Future<void> wait(WidgetTester t, bool Function() done, String what, [int seconds = 12]) async {
    final watch = Stopwatch()..start();
    while (!done()) {
      if (watch.elapsed.inSeconds > seconds) {
        final texts = find.byType(RichText).evaluate().map((e) => (e.widget as RichText).text.toPlainText());
        fail('Zeit abgelaufen: $what. Zu sehen: ${texts.join(' / ')}');
      }
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('1 Erkennung: Barcodes und MHD-Aufdrucke mit ML Kit', (t) async {
    await t.runAsync(() async {
      final kit = MlKitRecognizer();
      const area = Rect.fromLTRB(0.02, 0.42, 0.98, 0.58);
      const barcodeArea = Rect.fromLTRB(0.02, 0.2, 0.98, 0.8); // fast das ganze sichtbare Bild
      final missed = <String>[];
      final times = <int>[];

      for (final (name, code, module, style) in [
        ('EAN-13', '4006381333931', 4.0, const PrintStyle()),
        ('EAN-13 klein', '4006381333931', 2.0, const PrintStyle()),
        ('EAN-13 schräg', '4006381333931', 4.0, const PrintStyle(angle: 12)),
        ('EAN-13 unscharf', '4006381333931', 4.0, const PrintStyle(blur: 2)),
        ('EAN-13 dunkel', '4006381333931', 4.0, const PrintStyle(ink: Color(0xFF202020), paper: Color(0xFF606060), noise: 12)),
        ('EAN-8', '96385074', 4.0, const PrintStyle()),
      ]) {
        final cut = (await barcodeFrame(code, module: module, style: style)).crop(barcodeArea);
        final watch = Stopwatch()..start();
        final hits = await kit.barcodes(cut);
        final read = hits.map((h) => h.value).firstOrNull;
        times.add(watch.elapsedMilliseconds);
        _log('Barcode $name: ${read ?? '-'} ${read == code ? 'OK' : 'FEHLT'} (${watch.elapsedMilliseconds} ms)');
        if (read != code) missed.add(name);
      }

      // Zwei Artikel im Bild: beide lesen und ihre Lage richtig herum melden.
      const left = '4006381333931', right = '96385074';
      for (final (name, codes, expected) in [
        ('nebeneinander', {const Offset(-170, 0): left, const Offset(190, 0): right}, ['links', 'rechts']),
        ('übereinander', {const Offset(0, -200): left, const Offset(0, 200): right}, ['oben', 'unten']),
      ]) {
        final hits = await kit.barcodes((await barcodesFrame(codes, module: 2.5)).crop(barcodeArea));
        final named = nameByPosition(hits);
        _log('Zwei Barcodes $name: ${[for (final (p, h) in named) '$p ${h.value}']}');
        expect([for (final (p, h) in named) (p, h.value)], [(expected[0], left), (expected[1], right)]);
      }

      final day = DateTime(2027, 5, 12), month = DateTime(2027, 5, 31);
      for (final (name, text, expected, style) in [
        ('einfach', 'MHD 12.05.2027', day, const PrintStyle()),
        ('kurz', '12.05.27', day, const PrintStyle()),
        ('klein', 'MHD 12.05.2027', day, const PrintStyle(size: 22)),
        ('sehr klein', 'MHD 12.05.2027', day, const PrintStyle(size: 16)),
        ('Schreibmaschine', '12.05.2027', day, const PrintStyle(font: 'monospace')),
        ('Leerzeichen', '12 05 2027', day, const PrintStyle()),
        ('Schrägstrich', '12/05/27', day, const PrintStyle()),
        ('ISO', '2027-05-12', day, const PrintStyle()),
        ('Monat/Jahr', '05/2027', month, const PrintStyle()),
        ('Monat kurz', 'BBE 05.27', month, const PrintStyle()),
        ('Monatsname', '12 MAI 2027', day, const PrintStyle()),
        ('zwei Zeilen', 'mindestens haltbar bis\n12.05.2027', day, const PrintStyle(size: 34)),
        ('mit Charge', 'L6123 14:32\n12.05.27', day, const PrintStyle()),
        ('mit Herstellung', 'PROD 01.11.2026\nEXP 12.05.2027', day, const PrintStyle()),
        ('weiß auf schwarz', '12.05.2027', day, const PrintStyle(ink: Colors.white, paper: Colors.black)),
        ('blass', '12.05.2027', day, const PrintStyle(ink: Color(0xFF909090), paper: Color(0xFFD0D0D0))),
        ('schräg 8°', '12.05.2027', day, const PrintStyle(angle: 8)),
        ('unscharf', '12.05.2027', day, const PrintStyle(blur: 2.5)),
        ('verrauscht', '12.05.2027', day, const PrintStyle(noise: 45)),
      ]) {
        final cut = (await textFrame(text, style)).crop(area);
        final watch = Stopwatch()..start();
        final read = (await kit.text(cut)).text;
        times.add(watch.elapsedMilliseconds);
        final date = parseBestBefore(read)?.date;
        final verdict = date == expected ? 'OK' : (date == null ? 'FEHLT' : 'FALSCH $date');
        _log('MHD $name: "${read.replaceAll('\n', ' | ')}" $verdict (${watch.elapsedMilliseconds} ms)');
        if (date != null && date != expected) fail('Falsches Datum bei $name: $date aus "$read"');
        if (date == null) missed.add(name);
      }

      // Schwenk über ein Datum: Teile davon dürfen nie als anderes Datum gelten.
      // Der Winkel dreht die Packung, geschoben wird immer in Schriftrichtung.
      for (final (text, size, angle) in [
        ('04.02.2027', 40.0, 0.0), ('14.02.2027', 40.0, 0.0), ('14.02.2027', 24.0, 0.0), ('14.02.2027', 64.0, 0.0), //
        ('04. 02. 2027', 40.0, 0.0), //
        ('14.02.2027', 40.0, 180.0), ('14.02.2027', 24.0, 90.0), ('14.02.2027', 24.0, 270.0), ('14.02.2027', 40.0, 90.0), //
      ]) {
        final wanted = DateTime(2027, 2, text.startsWith('1') ? 14 : 4);
        final seen = <String, int>{};
        for (var shift = -460.0; shift <= 460; shift += 20) {
          final shifted = (await textFrame(text, PrintStyle(size: size, angle: angle), shift)).crop(area);
          final raw = (await kit.text(shifted)).text;
          final reading = parseBestBefore(raw);
          final key = reading == null ? 'nichts' : '${reading.date.day}.${reading.date.month}.${reading.monthOnly ? ' (nur Monat)' : ''}';
          seen[key] = (seen[key] ?? 0) + 1;
          if (reading != null && reading.date != wanted) _log('Schwenk $text, $angle Grad, bei $shift: "$raw" ergibt $key');
          if (reading != null && !reading.monthOnly) expect(reading.date, wanted, reason: '"$raw" bei $shift');
        }
        _log('Schwenk über $text in Größe ${size.round()}, ${angle.round()} Grad: $seen');
        // Gedreht darf die Erkennung aufgeben, aber nie etwas Falsches liefern.
        if (angle == 0) {
          expect(seen['${wanted.day}.2.'] ?? 0, greaterThan(5), reason: 'in der Mitte muss $text lesbar bleiben');
        }
        // „Nur Monat“ in einem einzelnen Bild fängt die Wartezeit von DateVote ab.
        expect(seen.entries.where((e) => e.key.contains('nur')).fold(0, (n, e) => n + e.value), lessThanOrEqualTo(2));
      }
      times.sort();
      _log('Erkennungszeit Median ${times[times.length ~/ 2]} ms, längste ${times.last} ms. Nicht gelesen: $missed');
      expect(missed.length, lessThanOrEqualTo(4), reason: 'zu viel nicht erkannt: $missed');
      await kit.close();
    });
  });

  testWidgets('2 Kamera: 25-mal öffnen und schließen, hektisch umschalten, Licht und Zoom', (t) async {
    final camera = ScanCamera(PluginCameraDriver.new);
    var frames = 0;
    CameraFrame? last;
    camera.onFrame = (f) {
      frames++;
      last = f;
    };
    final opening = <int>[];
    for (var i = 0; i < 25; i++) {
      final watch = Stopwatch()..start();
      frames = 0;
      camera.start();
      await wait(t, () => frames >= 3, 'Bilder nach Öffnen ${i + 1}, Zustand ${camera.status} ${camera.error}');
      opening.add(watch.elapsedMilliseconds);
      camera.stop();
      await wait(t, () => camera.status == CameraStatus.off, 'Schließen ${i + 1}');
    }
    final sorted = [...opening]..sort();
    _log('25 x Öffnen bis zum dritten Bild: Median ${sorted[12]} ms, längste ${sorted.last} ms');

    for (var i = 0; i < 40; i++) {
      i.isEven ? camera.start() : camera.stop();
      await t.pump(Duration(milliseconds: (i * 37) % 260));
    }
    camera.start();
    frames = 0;
    await wait(t, () => frames >= 3, 'Bilder nach hektischem Umschalten, ${camera.status} ${camera.error}');

    frames = 0;
    await t.pump(const Duration(seconds: 3));
    _log('Bildstrom ${last!.width}x${last!.height}, Drehung ${last!.rotation}, ${(frames / 3).toStringAsFixed(1)} Bilder/s');
    expect(last!.nv21.length, last!.width * last!.height * 3 ~/ 2, reason: 'NV21 ohne Füllbytes');
    expect(frames, greaterThan(20));

    camera.toggleTorch();
    for (final zoom in [1.0, 3.0, 2.0]) {
      camera.setZoom(zoom);
      await t.pump(const Duration(milliseconds: 300));
    }
    frames = 0;
    camera.toggleTorch();
    await wait(t, () => frames >= 3, 'Bilder nach Licht und Zoom');
    expect(camera.status, CameraStatus.running);
    camera.stop();
    await wait(t, () => camera.status == CameraStatus.off, 'Schließen am Ende');
    camera.dispose();
  });

  testWidgets('3 Anmelden, Verbindung prüfen und alle Seiten', (t) async {
    // Ohne Anmeldung der Testeingabe verwirft ein Release-Build den Text.
    t.testTextInput.register();
    addTearDown(t.testTextInput.unregister);
    await AuthService().logout();
    await ApiConfig.setBaseUrl('http://127.0.0.1:9');
    await t.pumpWidget(const FoodStockApp());
    await wait(t, () => find.text('Anmelden').evaluate().isNotEmpty, 'Anmeldeseite');
    await t.tap(find.text('Verbindung prüfen'));
    await wait(t, () => find.textContaining('nicht erreichbar').evaluate().isNotEmpty, 'Meldung ohne Server');
    // Erst weitertippen, wenn die Bildschirmtastatur wieder zu ist.
    Future<void> closeKeyboard() async {
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pump(const Duration(milliseconds: 1500));
    }

    await t.enterText(find.widgetWithText(TextFormField, 'FoodStock-Adresse'), _url);
    await closeKeyboard();
    await t.tap(find.text('Verbindung prüfen'));
    await wait(t, () => find.textContaining('Verbunden').evaluate().isNotEmpty, 'Meldung mit Server');
    await t.enterText(find.widgetWithText(TextFormField, 'Benutzername'), _user);
    await t.enterText(find.widgetWithText(TextFormField, 'Passwort'), _password);
    await closeKeyboard();
    await t.ensureVisible(find.text('Anmelden'));
    await t.tap(find.text('Anmelden'));
    await wait(t, () => find.byType(NavigationBar).evaluate().isNotEmpty, 'Startseite');
    for (final (tab, title) in [
      ('Scannen', 'EAN von Hand eingeben'), ('Bestand', 'Suchen'), ('Ablauf', 'Bald ablaufend'), //
      ('Einkauf', 'Einkaufsliste'), ('Produkte', 'Suchen'), ('Optionen', 'Lagerorte'), ('Start', 'Lebensmittel gesamt'),
    ]) {
      await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(tab)));
      await wait(t, () => find.text(title).evaluate().isNotEmpty, tab);
      await t.pump(const Duration(milliseconds: 700));
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));

    // Neustart: Adresse und Anmeldung kommen aus dem sicheren Speicher.
    await ApiConfig.load();
    expect(ApiConfig.baseUrl, _url);
    await t.pumpWidget(const FoodStockApp());
    await wait(t, () => find.byType(NavigationBar).evaluate().isNotEmpty, 'angemeldet nach Neustart');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('4 Ablauf: fünf Artikel einlagern, MHD neu aufnehmen, auslagern, öffnen', (t) async {
    await ApiConfig.setBaseUrl(_url);
    await AuthService().login(_user, _password);
    final products = ProductService();
    final inventory = InventoryService();
    final run = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final place = await StorageLocationService().create('Regal $run');

    // Fünf verschiedene gültige EAN-13, Bereich 20 ist für hausinterne Codes.
    String ean(int i) {
      final base = '20${(run % 100000000 * 10 + i).toString().padLeft(10, '0')}';
      var sum = 0;
      for (var k = 0; k < 12; k++) {
        sum += int.parse(base[k]) * (k.isEven ? 1 : 3);
      }
      return '$base${(10 - sum % 10) % 10}';
    }

    final codes = [for (var i = 0; i < 5; i++) ean(i)];
    final ids = [
      for (final (i, c) in codes.indexed)
        (await products.createProduct(barcode: c, name: 'Testartikel ${i + 1}', defaultStorageLocationId: place.id)).id,
    ];
    final barcodeScenes = [for (final c in codes) await t.runAsync(() => barcodeFrame(c))];
    final dateScenes = [
      for (var i = 0; i < 5; i++) await t.runAsync(() => textFrame('MHD 1$i.05.2031')),
    ];
    final empty = await t.runAsync(() => syntheticFrame((_) {}));

    _SceneDriver.scene = empty;
    await t.pumpWidget(MaterialApp(
      home: ScanPage(
        active: true,
        onNavigateToHome: () {},
        engine: ScanEngine(camera: ScanCamera(_SceneDriver.new)),
      ),
    ));
    bool sees(String text) => find.text(text).evaluate().isNotEmpty;
    Future<void> tap(String text) async {
      await t.ensureVisible(find.text(text).last);
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(find.text(text).last);
      await t.pump(const Duration(milliseconds: 100));
    }

    for (var i = 0; i < 5; i++) {
      final watch = Stopwatch()..start();
      await wait(t, () => sees('EAN von Hand eingeben'), 'Barcode-Schritt ${i + 1}');
      _SceneDriver.scene = barcodeScenes[i];
      await wait(t, () => sees('Foto auswerten'), 'Barcode ${i + 1}');
      final barcodeMs = watch.elapsedMilliseconds;
      _SceneDriver.scene = dateScenes[i];
      await wait(t, () => sees('Übernehmen'), 'MHD ${i + 1}');
      expect(find.text('1$i.05.2031'), findsOneWidget);
      if (i == 0) {
        for (final next in [3, 4, 0]) {
          _SceneDriver.scene = empty;
          await tap('Neu aufnehmen');
          _SceneDriver.scene = dateScenes[next];
          await wait(t, () => sees('1$next.05.2031'), 'MHD neu aufgenommen $next');
        }
      }
      _SceneDriver.scene = empty;
      await tap('Übernehmen');
      await wait(t, () => sees('Testartikel ${i + 1}'), 'Produktname');
      await tap('Einlagern');
      await wait(t, () => sees('1 × Testartikel ${i + 1} eingelagert'), 'Buchung ${i + 1}');
      _log('Artikel ${i + 1}: Barcode nach $barcodeMs ms, eingelagert nach ${watch.elapsedMilliseconds} ms');
    }
    for (final (i, id) in ids.indexed) {
      final entry = (await inventory.getInventoryForProduct(id)).single;
      expect((entry.quantity, entry.expirationDate, entry.storageLocationId), (1, DateTime(2031, 5, 10 + i), place.id));
    }

    // Zwei Packungen nebeneinander: nachfragen statt raten
    _SceneDriver.scene =
        await t.runAsync(() => barcodesFrame({const Offset(-170, 0): codes[2], const Offset(190, 0): codes[3]}, module: 2.5));
    await wait(t, () => sees('2 Barcodes im Bild') && sees('Testartikel 3') && sees('Testartikel 4'), 'Auswahl');
    _SceneDriver.scene = empty;
    await tap('Testartikel 4');
    await wait(t, () => sees('Foto auswerten') && sees('Testartikel 4'), 'gewählter Artikel');
    await tap('Neu beginnen');

    // Auslöser, wenn nichts zu lesen ist
    _SceneDriver.scene = barcodeScenes[0];
    await wait(t, () => sees('Foto auswerten'), 'Barcode für Auslöser');
    _SceneDriver.scene = empty;
    await tap('Foto auswerten');
    await wait(t, () => sees('Kein Datum erkannt.'), 'Auslöser ohne Datum');
    await tap('Neu beginnen');

    // Auslagern: erst öffnen, dann das geöffnete Stück entnehmen
    await inventory.add(
        productId: ids[1], quantity: 2, expirationDate: DateTime(2032), operationId: const Uuid().v4());
    await tap('Auslagern');
    _SceneDriver.scene = barcodeScenes[1];
    await wait(t, () => sees('3 Stück im Bestand'), 'Bestand beim Auslagern');
    _SceneDriver.scene = empty;
    await tap('Geöffnet');
    await wait(t, () => sees('OK'), 'Dialog');
    await tap('OK');
    await wait(t, () => find.textContaining('geöffnet, haltbar bis').evaluate().isNotEmpty, 'Öffnen gebucht');
    final now = DateTime.now();
    var stock = await inventory.getInventoryForProduct(ids[1]);
    expect(stock.map((e) => (e.quantity, e.expirationDate)),
        [(1, DateTime(now.year, now.month, now.day + 3)), (2, DateTime(2032))]);
    _SceneDriver.scene = barcodeScenes[1];
    await wait(t, () => sees('3 Stück im Bestand'), 'zweites Auslagern');
    _SceneDriver.scene = empty;
    await tap('Auslagern');
    await wait(t, () => sees('1 × Testartikel 2 ausgelagert'), 'Auslagern gebucht');
    stock = await inventory.getInventoryForProduct(ids[1]);
    expect(stock.map((e) => (e.quantity, e.expirationDate)), [(2, DateTime(2032))]);

    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  tearDownAll(() => _log('FERTIG'));
}
