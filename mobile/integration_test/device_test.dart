import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/main.dart';
import 'package:foodstockmobile/models/maintenance_task.dart';
import 'package:foodstockmobile/models/product.dart';
import 'package:foodstockmobile/scan/barcode_vote.dart';
import 'package:foodstockmobile/scan/camera_frame.dart';
import 'package:foodstockmobile/scan/date_parser.dart';
import 'package:foodstockmobile/scan/dot_print.dart';
import 'package:foodstockmobile/scan/frame_recognizer.dart';
import 'package:foodstockmobile/scan/plugin_camera_driver.dart';
import 'package:foodstockmobile/scan/scan_camera.dart';
import 'package:foodstockmobile/scan/still_watch.dart';
import 'package:foodstockmobile/scan/scan_engine.dart';
import 'package:foodstockmobile/services/api_config.dart';
import 'package:foodstockmobile/services/auth_service.dart';
import 'package:foodstockmobile/services/foodstock_api_client.dart';
import 'package:foodstockmobile/services/image_preload.dart';
import 'package:foodstockmobile/services/inventory_service.dart';
import 'package:foodstockmobile/services/maintenance_service.dart';
import 'package:foodstockmobile/services/maintenance_setting.dart';
import 'package:foodstockmobile/services/network.dart';
import 'package:foodstockmobile/services/offline_cache.dart';
import 'package:foodstockmobile/services/outbox.dart';
import 'package:foodstockmobile/services/product_images.dart';
import 'package:foodstockmobile/services/product_service.dart';
import 'package:foodstockmobile/services/server_version.dart';
import 'package:foodstockmobile/services/storage_location_service.dart';
import 'package:foodstockmobile/services/transaction_service.dart';
import 'package:foodstockmobile/ui/crop_photo_page.dart';
import 'package:foodstockmobile/ui/read_barcode_page.dart';
import 'package:foodstockmobile/ui/scan_page.dart';
import 'package:foodstockmobile/ui/shopping_list.dart';
import 'package:foodstockmobile/ui/widgets/package_question.dart';
import 'package:foodstockmobile/ui/widgets/product_barcodes.dart';
import 'package:foodstockmobile/ui/widgets/product_image.dart';
import 'package:foodstockmobile/ui/widgets/tab_loader.dart' show formatDate;
import 'package:http/http.dart' as http;
// ignore: depend_on_referenced_packages
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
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

  /// Wie oft eine Kamera geöffnet werden sollte und wie viele Bilder seitdem kamen.
  static int opens = 0, frames = 0;

  @override
  Future<void> open({required void Function(CameraFrame) onFrame, required void Function(String) onError}) {
    opens++;
    frames = 0;
    return super.open(
        onFrame: (f) {
          frames++;
          onFrame(scene ?? f);
        },
        onError: onError);
  }
}

/// Die Kamera-App lässt sich nicht fernsteuern. Hier kommt das Foto fertig zurück.
class _FinishedPhoto extends ImagePickerPlatform {
  final String path;
  _FinishedPhoto(this.path);
  @override
  Future<XFile?> getImageFromSource(
          {required ImageSource source, ImagePickerOptions options = const ImagePickerOptions()}) async =>
      XFile(path);
}

enum _Link { up, down, losesAnswers }

/// Steht zwischen App und Backend und stört die Verbindung. Die Adresse bleibt
/// dabei gleich, denn Anmeldung und Buchungen gelten nur für ihren Server.
class _Relay {
  final ServerSocket _door;
  final _open = <Socket>{};
  _Link _link = _Link.up;

  /// Was sich beim Server ändern sollte, in der Reihenfolge der Ankunft: „PATCH /shopping-list/5“.
  final changes = <String>[];
  _Relay._(this._door) {
    _door.listen(_accept);
  }

  static Future<_Relay> start() async => _Relay._(await ServerSocket.bind(InternetAddress.loopbackIPv4, 0));

  String get url => 'http://127.0.0.1:${_door.port}';

  set link(_Link link) {
    _link = link;
    if (link == _Link.down) _hangUp();
  }

  Future<void> close() async {
    await _door.close();
    _hangUp();
  }

  void _hangUp() {
    for (final socket in [..._open]) {
      socket.destroy();
    }
    _open.clear();
  }

  Future<void> _accept(Socket app) async {
    app.done.ignore();
    if (_link == _Link.down) return app.destroy();
    final target = Uri.parse(_url);
    final backend = await Socket.connect(target.host, target.port);
    backend.done.ignore();
    _open.addAll([app, backend]);
    void end([Object? _]) {
      for (final socket in [app, backend]) {
        socket.destroy();
        _open.remove(socket);
      }
    }

    app.listen((data) {
      final request = RegExp(r'^(POST|PATCH) (\S+)').firstMatch(latin1.decode(data.take(200).toList()));
      if (request != null) changes.add(request[0]!);
      backend.add(data);
    }, onError: end, onDone: end);
    // Die Anfrage ist angekommen, die Antwort geht verloren.
    backend.listen((data) => _link == _Link.losesAnswers ? end() : app.add(data), onError: end, onDone: end);
  }
}

/// Steht für Open Food Facts. Alles andere geht weiter wie sonst, echte Anfragen dorthin gibt es nicht.
class _FakeWorld extends http.BaseClient {
  final http.Client inner;

  /// Name zum Barcode.
  final Map<String, String> names;
  final asked = <Uri>[];
  _FakeWorld(this.inner, this.names);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (!request.url.host.endsWith('openfoodfacts.org')) return inner.send(request);
    asked.add(request.url);
    final name = names[request.url.pathSegments.last.split('.').first];
    final answer = {
      'status': name == null ? 0 : 1,
      if (name != null) 'product': {'product_name': name, 'brands': 'Nordwind', 'quantity': '6 x 20 g'},
    };
    return http.StreamedResponse(Stream.value(utf8.encode(jsonEncode(answer))), name == null ? 404 : 200);
  }
}

/// Gültiger EAN-13 aus dem Bereich 20 für hausinterne Codes, [i] ist einstellig.
String _ean(int run, int i) {
  final base = '20${(run % 100000000 * 10 + i).toString().padLeft(10, '0')}';
  var sum = 0;
  for (var k = 0; k < 12; k++) {
    sum += int.parse(base[k]) * (k.isEven ? 1 : 3);
  }
  return '$base${(10 - sum % 10) % 10}';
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

  bool sees(String text) => find.text(text).evaluate().isNotEmpty;
  bool seesPart(String text) => find.textContaining(text).evaluate().isNotEmpty;

  Future<void> tapOn(WidgetTester t, Finder what) async {
    await t.ensureVisible(what);
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(what);
    await t.pump(const Duration(milliseconds: 100));
  }

  /// Erst weitertippen, wenn die Bildschirmtastatur wieder zu ist.
  Future<void> closeKeyboard(WidgetTester t) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pump(const Duration(milliseconds: 1500));
  }

  /// Startet die ganze App, angemeldet bei [server]. Die Kamera läuft, sieht aber
  /// nichts: Eine Packung vor dem Handy würde sonst mitten im Test erkannt.
  Future<void> startApp(WidgetTester t, String server) async {
    _SceneDriver.scene = await t.runAsync(() => syntheticFrame((_) {}));
    ScanPage.createEngine = () => ScanEngine(camera: ScanCamera(_SceneDriver.new));
    addTearDown(() => ScanPage.createEngine = ScanEngine.new);
    // Ohne Anmeldung der Testeingabe verwirft ein Release-Build den Text.
    t.testTextInput.register();
    addTearDown(t.testTextInput.unregister);
    await ApiConfig.setBaseUrl(server);
    await AuthService().login(_user, _password);
    await t.pumpWidget(const FoodStockApp());
    await wait(t, () => find.byType(NavigationBar).evaluate().isNotEmpty, 'angemeldet bei $server');
  }

  Future<void> openTab(WidgetTester t, String name) async {
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(name)));
    await t.pump(const Duration(milliseconds: 700));
  }

  /// Gibt den Barcode auf der Scan-Seite von Hand ein.
  Future<void> typeEan(WidgetTester t, String code, {required String mode}) async {
    await tapOn(t, find.text(mode).first);
    await t.enterText(find.widgetWithText(TextField, 'EAN von Hand eingeben'), code);
    await closeKeyboard(t);
    await tapOn(t, find.byTooltip('EAN suchen'));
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

      var filteredWrong = 0;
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
          // Auch gefiltert gilt kein Teil als ganzes Datum.
          for (final filter in dotFilters) {
            final raw = (await kit.text(applyDotFilter(shifted, filter))).text;
            final reading = parseBestBefore(raw);
            if (reading == null || reading.date == wanted) continue;
            _log('Schwenk gefiltert $text, $angle Grad, bei $shift: "$raw" ergibt $reading');
            filteredWrong++;
          }
        }
        _log('Schwenk über $text in Größe ${size.round()}, ${angle.round()} Grad: $seen');
        // Gedreht darf die Erkennung aufgeben, aber nie etwas Falsches liefern.
        if (angle == 0) {
          expect(seen['${wanted.day}.2.'] ?? 0, greaterThan(5), reason: 'in der Mitte muss $text lesbar bleiben');
        }
        // „Nur Monat“ in einem einzelnen Bild fängt die Wartezeit von DateVote ab.
        expect(seen.entries.where((e) => e.key.contains('nur')).fold(0, (n, e) => n + e.value), lessThanOrEqualTo(2));
      }
      _log('Schwenk gefiltert: $filteredWrong einzelne Bilder falsch');
      expect(filteredWrong, lessThanOrEqualTo(4), reason: 'das fängt sonst auch die Abstimmung nicht ab');

      // Gewöhnlicher kleiner Druck: Weichzeichnen darf aus einer 3 keine 8 machen.
      final small = <String, int>{};
      for (final size in [14.0, 18.0, 24.0]) {
        for (final (text, wanted) in [
          ('MHD 08.06.2028', DateTime(2028, 6, 8)), ('03.08.2028', DateTime(2028, 8, 3)), //
          ('MHD 13.06.28', DateTime(2028, 6, 13)), ('EXP 06/2028', DateTime(2028, 6, 30)), //
          ('16.09.2027', DateTime(2027, 9, 16)), ('L6385\n30.03.2028', DateTime(2028, 3, 30)), //
        ]) {
          final cut = (await textFrame(text, PrintStyle(size: size))).crop(area);
          for (final (i, filter) in [null, ...dotFilters].indexed) {
            final raw = (await kit.text(filter == null ? cut : applyDotFilter(cut, filter))).text;
            final date = parseBestBefore(raw)?.date;
            final key = '${i == 0 ? 'ohne' : 'Filter $i'} ${date == null ? 'nichts' : date == wanted ? 'richtig' : 'FALSCH'}';
            small[key] = (small[key] ?? 0) + 1;
            if (date != null && date != wanted) _log('Kleiner Druck "$text", Größe $size, $key: "$raw" ergibt $date');
          }
        }
      }
      _log('Kleiner Druck, 18 Bilder: $small');
      expect(small.keys.where((k) => k.contains('FALSCH')), isEmpty);

      // Punktschrift: Mindestens ein Filter muss lesen, was ohne kaum lesbar ist.
      var dotsRead = 0, dotsRaw = 0;
      final filterTimes = <int>[];
      const prints = [
        ('12.05.2027\nL231 14:35', Offset(5, 7)), ('LK 016 19:23\nR1 05/2027', Offset(4, 5.5)), //
        ('05.2027\nL27 04:31', Offset(4.5, 8)), ('12.05.27', Offset(6, 8)), ('05/2027', Offset(5, 9)), //
      ];
      for (final (text, pitch) in prints) {
        final cut = (await dotFrame(text, pitch: pitch)).crop(area);
        final wanted = text.contains('12.05') ? day : DateTime(2027, 5, 31);
        final found = <DateReading?>[parseBestBefore((await kit.text(cut)).text)];
        for (final filter in dotFilters) {
          final watch = Stopwatch()..start();
          final filtered = applyDotFilter(cut, filter);
          filterTimes.add(watch.elapsedMilliseconds);
          found.add(parseBestBefore((await kit.text(filtered)).text));
        }
        _log('Punktschrift "${text.replaceAll('\n', ' | ')}": ohne Filter ${found.first}, mit ${found.skip(1).toList()}');
        for (final reading in found.nonNulls) {
          expect(reading.date, wanted, reason: text);
        }
        if (found.first != null) dotsRaw++;
        if (found.any((r) => r != null)) dotsRead++;
      }

      // Ein ruhig gehaltenes Bild gilt auch im Wechsel der Filter als ruhig.
      final watch = StillWatch(), start = DateTime(2027);
      var still = Duration.zero;
      for (var i = 0; i < 16; i++) {
        final cut = (await textFrame('mindestens\nhaltbar bis:\n13.01\nDE-140003', const PrintStyle(size: 34), i % 3 * 6))
            .crop(area);
        final filter = [null, ...dotFilters][i % (dotFilters.length + 1)];
        final (text: _, :spots) = await kit.text(filter == null ? cut : applyDotFilter(cut, filter));
        withClock(Clock.fixed(start.add(Duration(milliseconds: 100 * i))), () => still = watch.add(spots));
      }
      _log('Ruhig seit $still');
      expect(still, const Duration(milliseconds: 1500));
      filterTimes.sort();
      _log('Punktschrift gelesen: $dotsRead von ${prints.length}, ohne Filter $dotsRaw. '
          'Filter brauchen ${filterTimes.first} bis ${filterTimes.last} ms');
      expect(dotsRead, greaterThanOrEqualTo(prints.length - 1));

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

    expect(camera.driver!.hasLight, await const MethodChannel('foodstock/camera').invokeMethod<bool>('hasLight'));
    _log('Licht: ${camera.driver!.hasLight}');
    if (camera.driver!.hasLight) camera.toggleTorch();
    for (final zoom in [1.0, 3.0, 2.0]) {
      camera.setZoom(zoom);
      await t.pump(const Duration(milliseconds: 300));
    }
    frames = 0;
    if (camera.torch) camera.toggleTorch();
    await wait(t, () => frames >= 3, 'Bilder nach Licht und Zoom');
    expect(camera.status, CameraStatus.running);
    camera.stop();
    await wait(t, () => camera.status == CameraStatus.off, 'Schließen am Ende');
    camera.dispose();
  });

  testWidgets('3 Anmelden, Verbindung prüfen und alle Seiten', (t) async {
    t.testTextInput.register();
    addTearDown(t.testTextInput.unregister);
    await AuthService().logout();
    await ApiConfig.setBaseUrl('http://127.0.0.1:9');
    await t.pumpWidget(const FoodStockApp());
    await wait(t, () => find.text('Anmelden').evaluate().isNotEmpty, 'Anmeldeseite');
    await t.tap(find.text('Verbindung prüfen'));
    await wait(t, () => find.textContaining('nicht erreichbar').evaluate().isNotEmpty, 'Meldung ohne Server');
    await t.enterText(find.widgetWithText(TextFormField, 'FoodStock-Adresse'), _url);
    await closeKeyboard(t);
    await t.tap(find.text('Verbindung prüfen'));
    await wait(t, () => find.textContaining('Verbunden').evaluate().isNotEmpty, 'Meldung mit Server');
    await t.enterText(find.widgetWithText(TextFormField, 'Benutzername'), _user);
    await t.enterText(find.widgetWithText(TextFormField, 'Passwort'), _password);
    await closeKeyboard(t);
    await t.ensureVisible(find.text('Anmelden'));
    await t.tap(find.text('Anmelden'));
    await wait(t, () => find.byType(NavigationBar).evaluate().isNotEmpty, 'Startseite');
    for (final (tab, title) in [
      ('Scannen', 'EAN von Hand eingeben'), ('Bestand', 'Suchen'), //
      ('Optionen', 'Rezeptvorschläge'), ('Start', 'Lebensmittel gesamt'),
    ]) {
      await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(tab)));
      await wait(t, () => find.text(title).evaluate().isNotEmpty, tab);
      await t.pump(const Duration(milliseconds: 700));
    }
    for (final (field, title) in [
      ('Abgelaufen', 'Ablauf'), ('Einkaufsliste', 'Einkaufsliste'), ('Lagerorte', 'Lagerorte'), //
    ]) {
      await t.ensureVisible(find.textContaining(field));
      await t.pump();
      await t.tap(find.textContaining(field));
      final page = find.descendant(of: find.byType(AppBar), matching: find.text(title));
      await wait(t, () => page.evaluate().isNotEmpty, field);
      await t.pump(const Duration(milliseconds: 700));
      await t.tap(find.byType(BackButton));
      await wait(t, () => page.evaluate().isEmpty, 'zurück von $field');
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

    final codes = [for (var i = 0; i < 5; i++) _ean(run, i)];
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
    Future<void> tap(String text) => tapOn(t, find.text(text).last);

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
      await tap('1 Stück einlagern');
      await wait(t, () => sees('1 × Testartikel ${i + 1} eingelagert'), 'Buchung ${i + 1}');
      _log('Artikel ${i + 1}: Barcode nach $barcodeMs ms, eingelagert nach ${watch.elapsedMilliseconds} ms');
    }
    for (final (i, id) in ids.indexed) {
      final entry = (await inventory.getInventoryForProduct(id)).single;
      expect((entry.quantity, entry.expirationDate, entry.storageLocationId), (1, DateTime(2031, 5, 10 + i), place.id));
    }

    // Zwei Packungen nebeneinander: nachfragen statt raten
    final pair =
        await t.runAsync(() => barcodesFrame({const Offset(-170, 0): codes[2], const Offset(190, 0): codes[3]}, module: 2.5));
    _SceneDriver.scene = pair;
    await wait(t, () => sees('2 Barcodes im Bild') && sees('Testartikel 3') && sees('Testartikel 4'), 'Auswahl');
    _SceneDriver.scene = empty;
    await tap('Testartikel 4');
    await wait(t, () => sees('Foto auswerten') && sees('Testartikel 4'), 'gewählter Artikel');
    await tap('Neu beginnen');

    // Schneller geht es mit einem Tipp auf die Markierung im Kamerabild.
    final mark = find.byKey(ValueKey(codes[3]));
    _SceneDriver.scene = pair;
    await wait(t, () => mark.evaluate().isNotEmpty, 'Markierungen');
    await t.tap(mark);
    _SceneDriver.scene = empty;
    await wait(t, () => sees('Foto auswerten') && sees('Testartikel 4'), 'angetippter Artikel');
    await tap('Neu beginnen');

    // Oder man hält einen in der Mitte.
    _SceneDriver.scene =
        await t.runAsync(() => barcodesFrame({Offset.zero: codes[2], const Offset(0, 200): codes[3]}, module: 2.5));
    await wait(t, () => sees('Kurz halten oder einen anderen antippen'), 'Hinweis zum Halten');
    await wait(t, () => sees('Foto auswerten') && sees('Testartikel 3'), 'Artikel in der Mitte');
    _SceneDriver.scene = empty;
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

  testWidgets('5 Ohne Verbindung buchen, dann senden. Eine verlorene Antwort bucht nicht doppelt', (t) async {
    final relay = await _Relay.start();
    addTearDown(relay.close);
    await startApp(t, relay.url);
    final run = DateTime.now().millisecondsSinceEpoch ~/ 1000, code = _ean(run, 5), name = 'Funkloch $run';
    final place = await StorageLocationService().create('Fach $run');
    final id = (await ProductService().createProduct(barcode: code, name: name, defaultStorageLocationId: place.id)).id;
    await InventoryService()
        .add(productId: id, quantity: 3, expirationDate: DateTime(2031, 5, 10), operationId: const Uuid().v4());
    await OfflineCache.refresh();

    /// Fragt das Backend an App und Zwischenserver vorbei.
    Future<List<(int, String?)>> onServer() async {
      final answer = await http.get(Uri.parse('$_url/inventory'),
          headers: {'Authorization': 'Bearer ${FoodStockApiClient().accessToken}'});
      expect(answer.statusCode, 200);
      return [
        for (final e in jsonDecode(answer.body) as List)
          if (e['product_id'] == id) (e['quantity'] as int, e['expiration_date'] as String?),
      ];
    }

    expect(await onServer(), [(3, '2031-05-10')]);

    relay.link = _Link.down;
    await openTab(t, 'Scannen');
    await typeEan(t, code, mode: 'Auslagern');
    await wait(t, () => sees('3 Stück im Bestand') && seesPart('Keine Verbindung. Stand von'), 'gemerkter Bestand', 30);
    await tapOn(t, find.text('Auslagern').last);
    await wait(t, () => sees('1 Buchung wartet') && seesPart('Auf dem Handy gespeichert'), 'Auslagern wartet', 30);
    await typeEan(t, code, mode: 'Einlagern');
    await wait(t, () => sees('Ohne MHD'), 'MHD-Schritt');
    await tapOn(t, find.text('Ohne MHD'));
    await wait(t, () => seesPart('aktuell 2 im Bestand'), 'wartende Entnahme ist eingerechnet', 30);
    await tapOn(t, find.text('1 Stück einlagern'));
    await wait(t, () => sees('2 Buchungen warten'), 'Einlagern wartet', 30);
    expect(await onServer(), [(3, '2031-05-10')], reason: 'noch ist nichts angekommen');

    await tapOn(t, find.text('2 Buchungen warten'));
    await wait(t, () => sees('Jetzt senden'), 'Liste der wartenden Buchungen', 30);
    relay.link = _Link.up;
    await tapOn(t, find.text('Jetzt senden'));
    await wait(t, () => sees('Alles gesendet, nichts wartet mehr.'), 'gesendet', 30);
    expect(await onServer(), [(2, '2031-05-10'), (1, null)]);
    _log('Ohne Verbindung gebucht und danach gesendet');
    await t.tap(find.byType(BackButton));
    await t.pump(const Duration(seconds: 1));

    // Der Server bucht, aber die App erfährt es nicht.
    await typeEan(t, code, mode: 'Auslagern');
    await wait(t, () => sees('3 Stück im Bestand') && !seesPart('Keine Verbindung.'), 'Bestand vom Server', 30);
    relay.link = _Link.losesAnswers;
    await tapOn(t, find.text('Auslagern').last);
    await wait(t, () => sees('1 Buchung wartet'), 'Buchung ohne Antwort wartet', 30);
    expect(await onServer(), [(1, '2031-05-10'), (1, null)], reason: 'angekommen ist sie');
    await tapOn(t, find.text('1 Buchung wartet'));
    await wait(t, () => sees('Jetzt senden'), 'Liste der wartenden Buchungen', 30);
    relay.link = _Link.up;
    await tapOn(t, find.text('Jetzt senden'));
    await wait(t, () => sees('Alles gesendet, nichts wartet mehr.'), 'noch einmal gesendet', 30);
    expect(await onServer(), [(1, '2031-05-10'), (1, null)], reason: 'nicht doppelt gebucht');
    _log('Verlorene Antwort: nur einmal gebucht');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('6 Packung wählen, Bestand verringern, Bild hochladen und anzeigen', (t) async {
    await startApp(t, _url);
    await ServerVersion.refresh();
    if (!ServerVersion.isRecent) {
      _log('Test 6 übersprungen, das Backend ist älter als ${ServerVersion.needed}');
      return markTestSkipped('braucht Backend ${ServerVersion.needed}');
    }
    final inventory = InventoryService();
    final run = DateTime.now().millisecondsSinceEpoch ~/ 1000, code = _ean(run, 6), name = 'Packungswahl $run';
    final place = await StorageLocationService().create('Schrank $run');
    final id = (await ProductService().createProduct(barcode: code, name: name, defaultStorageLocationId: place.id)).id;
    for (final until in [DateTime(2031, 5, 10), DateTime(2032, 1, 20)]) {
      await inventory.add(productId: id, quantity: 2, expirationDate: until, operationId: const Uuid().v4());
    }
    Future<List<(int, DateTime?)>> packages() async =>
        [for (final e in await inventory.getInventoryForProduct(id)) (e.quantity, e.expirationDate)];

    await openTab(t, 'Scannen');
    await typeEan(t, code, mode: 'Auslagern');
    await wait(t, () => sees('Andere Packung wählen'), 'Packungswahl');
    await tapOn(t, find.text('Andere Packung wählen'));
    await wait(t, () => sees('Aus welcher Packung?'), 'Liste der Packungen');
    await tapOn(t, find.descendant(of: find.byType(SimpleDialog), matching: find.textContaining('20.01.2032')));
    await wait(t, () => sees('Aus dieser Packung entnehmen'), 'gewählte Packung');
    await tapOn(t, find.text('Auslagern').last);
    await wait(t, () => sees('1 × $name ausgelagert'), 'Auslagern gebucht');
    expect(await packages(), [(2, DateTime(2031, 5, 10)), (1, DateTime(2032, 1, 20))]);

    // Eine weniger gezählt: Vorgeschlagen ist das früheste MHD, gefehlt hat die andere.
    await openTab(t, 'Optionen');
    await tapOn(t, find.text('Produkte'));
    await wait(t, () => find.widgetWithText(TextField, 'Suchen').evaluate().isNotEmpty, 'Produktliste');
    await t.enterText(find.widgetWithText(TextField, 'Suchen'), name);
    await closeKeyboard(t);
    await wait(t, () => find.widgetWithText(ListTile, name).evaluate().isNotEmpty, 'Produkt in der Liste');
    await tapOn(t, find.widgetWithText(ListTile, name));
    await wait(t, () => sees('Produkt bearbeiten'), 'Produktseite');
    await tapOn(t, find.text('Korrigieren'));
    await wait(t, () => sees('Bestand korrigieren'), 'Korrektur');
    // Die oberen Knöpfe zählen den Bestand, darunter hat jede Packung eigene.
    Finder button(String label, int row) =>
        find.descendant(of: find.byType(AlertDialog), matching: find.byTooltip(label)).at(row);
    await tapOn(t, button('Weniger', 0));
    await wait(t, () => sees('Welche fehlt?') && sees('Ausgewählt: 1 von 1'), 'Frage nach der Packung');
    await tapOn(t, button('Weniger', 1));
    expect(find.text('Ausgewählt: 0 von 1'), findsOneWidget);
    await tapOn(t, button('Mehr', 2));
    await tapOn(t, find.text('Nachgezählt'));
    await tapOn(t, find.text('Korrigieren').last);
    await wait(t, () => sees('Bestand korrigiert: von 3 auf 2 Stück.'), 'Korrektur gebucht');
    expect(await packages(), [(2, DateTime(2031, 5, 10))]);

    final drawing = ui.PictureRecorder();
    Canvas(drawing).drawColor(Colors.teal, BlendMode.src);
    final picture = await drawing.endRecording().toImage(1200, 300);
    final png = (await picture.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    final camera = ImagePickerPlatform.instance;
    addTearDown(() => ImagePickerPlatform.instance = camera);
    final photo = File('${Directory.systemTemp.path}/geraetetest.png')..writeAsBytesSync(png);
    ImagePickerPlatform.instance = _FinishedPhoto(photo.path);

    /// Zeigt [where] das Bild im Seitenverhältnis 4 zu 1 und keinen Platzhalter?
    bool shows(Finder where) => find
        .descendant(of: where, matching: find.byType(RawImage))
        .evaluate()
        .map((e) => (e.widget as RawImage).image)
        .any((image) => image != null && (image.width / image.height - 4).abs() < 0.1);
    expect(shows(find.byType(ProductImage)), isFalse);
    await tapOn(t, find.text('Foto aufnehmen'));
    await wait(t, () => sees('Foto gespeichert.'), 'Foto hochgeladen', 40);
    await wait(t, () => shows(find.byType(ProductImage)), 'Bild auf der Produktseite', 30);
    await t.tap(find.byType(BackButton));
    await t.pump(const Duration(seconds: 1));
    await wait(t, () => shows(find.widgetWithText(ListTile, name)), 'Bild in der Produktliste', 30);
    _log('Packung gewählt, Bestand verringert, Bild angezeigt');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('7 Auslagerung im Verlauf rückgängig machen', (t) async {
    await startApp(t, _url);
    final inventory = InventoryService();
    final run = DateTime.now().millisecondsSinceEpoch ~/ 1000, name = 'Rückgängig $run';
    final id = (await ProductService().createProduct(barcode: _ean(run, 7), name: name)).id;
    for (final until in [DateTime(2031, 5, 10), DateTime(2032, 1, 20)]) {
      await inventory.add(productId: id, quantity: 2, expirationDate: until, operationId: const Uuid().v4());
    }
    Future<List<(int, DateTime?)>> packages() async =>
        [for (final e in await inventory.getInventoryForProduct(id)) (e.quantity, e.expirationDate)];
    final before = await packages();
    await inventory.consume(productId: id, quantity: 3, operationId: const Uuid().v4());
    if ((await TransactionService().getTransactions()).every((b) => b.undone == null)) {
      _log('Test 7 übersprungen, das Backend ist älter als 1.0.5');
      return markTestSkipped('braucht Backend 1.0.5');
    }

    await openTab(t, 'Optionen');
    await tapOn(t, find.text('Änderungsverlauf'));
    await wait(t, () => find.widgetWithText(TextField, 'Suchen').evaluate().isNotEmpty, 'Verlauf');
    await t.enterText(find.widgetWithText(TextField, 'Suchen'), name);
    await closeKeyboard(t);
    await wait(t, () => find.text('Rückgängig').evaluate().length == 1, 'ein Knopf für beide Packungen');
    await tapOn(t, find.text('Rückgängig'));
    await wait(t, () => find.textContaining('von 1 auf 4 Stück').evaluate().isNotEmpty, 'Rückfrage');
    await tapOn(t, find.text('Zurücklegen'));
    await wait(t, () => sees('$name zurückgelegt. Bestand: 4 Stück'), 'zurückgelegt');
    await wait(t, () => find.text('Rückgängig').evaluate().isEmpty, 'kein Knopf mehr');
    expect(await packages(), before);
    _log('Auslagerung aus zwei Packungen zurückgenommen');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('8 Stück pro Packung: die Menge steht schon da', (t) async {
    await startApp(t, _url);
    final run = DateTime.now().millisecondsSinceEpoch ~/ 1000, code = _ean(run, 8), name = 'Eier $run';
    final place = await StorageLocationService().create('Tür $run');
    final product = await ProductService()
        .createProduct(barcode: code, name: name, defaultStorageLocationId: place.id, packageSize: 10);
    if (product.packageSize == null) {
      _log('Test 8 übersprungen, das Backend ist älter als 1.0.5');
      return markTestSkipped('braucht Backend 1.0.5');
    }

    await openTab(t, 'Scannen');
    await typeEan(t, code, mode: 'Einlagern');
    await wait(t, () => sees('Ohne MHD'), 'Datum-Schritt');
    await tapOn(t, find.text('Ohne MHD'));
    await wait(t, () => sees('Stück pro Packung: 10'), 'Packungsgröße');
    await tapOn(t, find.text('+ Packung'));
    await tapOn(t, find.text('20 Stück einlagern'));
    await wait(t, () => sees('20 × $name eingelagert'), 'zwei Packungen eingelagert');
    expect([for (final e in await InventoryService().getInventoryForProduct(product.id)) e.quantity], [20]);
    _log('Zwei Packungen zu 10 Stück eingelagert');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('9 Bestand nach Ort und Datum filtern', (t) async {
    await startApp(t, _url);
    final run = DateTime.now().millisecondsSinceEpoch ~/ 1000, name = 'Filter $run';
    final inventory = InventoryService(), locations = StorageLocationService();
    final cold = await locations.create('Kalt $run'), dry = await locations.create('Trocken $run');
    final id = (await ProductService().createProduct(barcode: _ean(run, 9), name: name)).id;
    final soon = DateUtils.dateOnly(DateTime.now()).add(const Duration(days: 5, hours: 12));
    for (final (place, until, quantity) in [(cold, soon, 2), (dry, DateTime(2033, 1, 20), 3)]) {
      await inventory.add(
          productId: id, quantity: quantity, expirationDate: until, storageLocationId: place.id, operationId: const Uuid().v4());
    }

    await openTab(t, 'Bestand');
    await t.enterText(find.widgetWithText(TextField, 'Suchen'), name);
    await closeKeyboard(t);
    await wait(t, () => find.textContaining('5 Stück').evaluate().length == 1, 'beide Packungen');
    final open = find.byTooltip('Filtern und sortieren'), show = find.text('1 Produkt anzeigen');
    await tapOn(t, open);
    await wait(t, () => sees('Lagerort'), 'Filter offen');
    await t.pump(const Duration(milliseconds: 500));
    await tapOn(t, find.text('Trocken $run'));
    await tapOn(t, show);
    await wait(t, () => show.evaluate().isEmpty, 'Filter geschlossen');
    await wait(t, () => find.textContaining('3 von 5 Stück').evaluate().length == 1, 'nur ein Ort');
    await tapOn(t, find.byTooltip('Filter aufheben'));
    await wait(t, () => find.textContaining('von 5').evaluate().isEmpty, 'Filter aufgehoben');
    await tapOn(t, open);
    await wait(t, () => sees('Ablaufdatum'), 'Filter wieder offen');
    await t.pump(const Duration(milliseconds: 500));
    await tapOn(t, find.text('Nächste 7 Tage'));
    final dated = (await inventory.getInventoryForProduct(id)).first.added != null;
    if (dated) await tapOn(t, find.text('Heute'));
    await tapOn(t, show);
    await wait(t, () => show.evaluate().isEmpty, 'Filter geschlossen');
    await wait(t, () => find.textContaining('2 von 5 Stück').evaluate().length == 1, 'nach Datum');
    _log('Nach Ort und Ablauf gefiltert${dated ? ', dazu nach dem Tag des Einlagerns' : ''}');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('10 Wartungsaufgabe einschalten, anlegen, erledigen und zurücknehmen', (t) async {
    await MaintenanceSetting.save(false);
    addTearDown(() => MaintenanceSetting.save(false));
    await startApp(t, _url);
    await ServerVersion.refresh();
    if (!ServerVersion.hasMaintenance) {
      _log('Test 10 übersprungen, das Backend ist älter als 1.0.6');
      return markTestSkipped('braucht Backend 1.0.6');
    }
    final name = 'Filter ${DateTime.now().millisecondsSinceEpoch ~/ 1000}';
    final field = find.widgetWithText(ListTile, 'Wartung'), toggle = find.widgetWithText(SwitchListTile, 'Wartungsaufgaben');
    await wait(t, () => sees('Lebensmittel gesamt'), 'Start geladen');
    expect(field, findsNothing, reason: 'anfangs aus');
    await openTab(t, 'Optionen');
    await wait(t, () => toggle.evaluate().isNotEmpty && t.widget<SwitchListTile>(toggle).onChanged != null, 'Schalter');
    await tapOn(t, toggle);
    await openTab(t, 'Start');
    await wait(t, () => field.evaluate().isNotEmpty, 'Feld auf „Start“');
    await tapOn(t, field);
    await wait(t, () => sees('Neue Aufgabe'), 'Wartungsseite');
    await tapOn(t, find.text('Neue Aufgabe'));
    await wait(t, () => sees('Anlegen'), 'Formular');
    await t.enterText(find.widgetWithText(TextField, 'Name'), name);
    await t.enterText(find.widgetWithText(TextField, 'Alle'), '4');
    await closeKeyboard(t);
    await tapOn(t, find.byType(DropdownButtonFormField<IntervalUnit>));
    await t.pump(const Duration(milliseconds: 700));
    await tapOn(t, find.text('Wochen').last);
    await t.pump(const Duration(milliseconds: 700));
    await tapOn(t, find.text('Anlegen'));
    // Der Name steht auch im Formular, das sich gerade erst schließt.
    final done = find.descendant(
        of: find.ancestor(of: find.text(name), matching: find.byType(Column)),
        matching: find.widgetWithText(FilledButton, 'Erledigt'));
    await wait(t, () => done.evaluate().isNotEmpty && !sees('Anlegen'), 'in der Liste');

    final now = DateTime.now(), today = DateTime(now.year, now.month, now.day);
    Future<MaintenanceTask> onServer() async => (await MaintenanceService().getTasks()).firstWhere((t) => t.name == name);
    final next = const MaintenanceInterval(4, IntervalUnit.week).after(today);
    var task = await onServer();
    expect((task.interval?.text, task.dueDate, task.lastDoneOn), ('alle 4 Wochen', next, null));
    await tapOn(t, done.first);
    await wait(t, () => sees('„$name“ erledigt. Nächstes Mal am ${formatDate(next)}.'), 'erledigt');
    task = await onServer();
    expect((task.dueDate, task.lastDoneOn, task.lastDoneBy), (next, today, _user));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.text('Rückgängig'));
    await wait(t, () => seesPart('„$name“ ist wieder offen'), 'zurückgenommen');
    expect((await onServer()).lastDoneOn, isNull);
    expect([for (final e in await MaintenanceService().getHistory(task.id)) e.undone], [true]);
    _log('Aufgabe angelegt, erledigt und zurückgenommen');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('11 Multipack: Packungsgröße beim Einlagern einstellen', (t) async {
    await startApp(t, _url);
    final run = DateTime.now().millisecondsSinceEpoch ~/ 1000, code = _ean(run, 1), name = 'Landeier $run';
    final place = await StorageLocationService().create('Regal $run');
    final product =
        await ProductService().createProduct(barcode: code, name: name, defaultStorageLocationId: place.id);
    await ServerVersion.refresh();
    if (!ServerVersion.canChangePackageSize) {
      _log('Test 11 übersprungen, das Backend ist älter als 1.0.6');
      return markTestSkipped('braucht Backend 1.0.6');
    }

    await openTab(t, 'Scannen');
    await typeEan(t, code, mode: 'Einlagern');
    await wait(t, () => sees('Ohne MHD'), 'Datum-Schritt');
    await tapOn(t, find.text('Ohne MHD'));
    await wait(t, () => sees('Stück pro Packung: 1') && sees('1 Stück einlagern'), 'noch keine Packungsgröße');
    await tapOn(t, find.text('Ändern'));
    await wait(t, () => sees('Wie viele Stück sind in einer Packung?'), 'Frage nach der Packungsgröße');
    await t.pump(const Duration(milliseconds: 500));
    await tapOn(t, find.widgetWithText(ChoiceChip, '10'));
    await wait(t, () => sees('1 Packung = 10 Stück') && sees('10 Stück einlagern'), 'eine ganze Packung');
    await t.pump(const Duration(milliseconds: 500));
    await tapOn(t, find.text('+ Packung'));
    await wait(t, () => sees('2 Packungen = 20 Stück'), 'zwei Packungen');
    await tapOn(t, find.text('20 Stück einlagern'));
    await wait(t, () => sees('20 × $name eingelagert'), 'eingelagert');
    expect([for (final e in await InventoryService().getInventoryForProduct(product.id)) e.quantity], [20]);
    expect((await ProductService().getProduct(product.id)).packageSize, 10);

    await typeEan(t, code, mode: 'Einlagern');
    await wait(t, () => sees('1 Packung = 10 Stück'), 'beim zweiten Scannen steht 10 da');
    _log('Packungsgröße beim Einlagern gemerkt, zwei Packungen zu 10 Stück gebucht');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('12 Neues Produkt mit Bild von Open Food Facts und mit eigenem Foto', (t) async {
    await startApp(t, _url);
    await ServerVersion.refresh();
    final run = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    await StorageLocationService().create('Fach $run');
    final drawing = ui.PictureRecorder();
    Canvas(drawing).drawColor(Colors.indigo, BlendMode.src);
    final png = (await (await drawing.endRecording().toImage(1200, 900)).toByteData(format: ui.ImageByteFormat.png))!;
    final photo = File('${Directory.systemTemp.path}/neues_produkt.png')..writeAsBytesSync(png.buffer.asUint8List());
    final camera = ImagePickerPlatform.instance;
    addTearDown(() => ImagePickerPlatform.instance = camera);
    ImagePickerPlatform.instance = _FinishedPhoto(photo.path);

    // Nutella gibt es bei Open Food Facts mit Bild, den hausinternen Code dort nicht.
    for (final (code, own) in [('3017620422003', false), (_ean(run, 2), true)]) {
      await openTab(t, 'Scannen');
      await typeEan(t, code, mode: 'Einlagern');
      await wait(t, () => sees('Ohne MHD'), 'Datum-Schritt', 25);
      await tapOn(t, find.text('Ohne MHD'));
      await wait(t, () => sees('Produktbild'), 'Bildauswahl');
      expect(sees('Bild von Open Food Facts'), !own);
      final name = own ? 'Eigenes Foto $run' : 'Nutella $run';
      await t.enterText(find.widgetWithText(TextField, 'Produkt'), name);
      await closeKeyboard(t);
      if (ServerVersion.hasPackageSize) {
        expect(sees('Wie viele Stück sind in einer Packung?'), isTrue, reason: 'bei jedem neuen Produkt');
        await tapOn(t, find.descendant(of: find.byType(PackageQuestion), matching: find.text('1')));
        await wait(t, () => sees('Stück pro Packung: 1'), 'Packungsgröße beantwortet');
      }
      if (own) {
        await tapOn(t, find.text('Foto aufnehmen'));
        await wait(t, () => sees('Eigenes Foto'), 'Vorschau', 20);
        // Die linke Hälfte weg: Aus 1200 Punkten Breite werden 600.
        await tapOn(t, find.text('Zuschneiden'));
        final whole = find.descendant(of: find.byType(CropPhotoPage), matching: find.byType(RawImage));
        await wait(t, () => whole.evaluate().isNotEmpty, 'Foto zum Zuschneiden', 20);
        await t.pump(const Duration(milliseconds: 500));
        final box = t.getRect(whole);
        await t.dragFrom(box.centerLeft, Offset(box.width / 2, 0));
        await t.pump(const Duration(milliseconds: 100));
        await tapOn(t, find.descendant(of: find.byType(CropPhotoPage), matching: find.text('Zuschneiden')));
        await wait(t, () => find.byType(CropPhotoPage).evaluate().isEmpty, 'zugeschnitten', 20);
      }
      await tapOn(t, find.byType(DropdownButton<int>)); // Ein neues Produkt hat noch keinen Lagerort.
      await t.pump(const Duration(milliseconds: 700));
      await tapOn(t, find.text('Fach $run').last);
      await t.pump(const Duration(milliseconds: 700));
      await tapOn(t, find.text('1 Stück einlagern'));
      await wait(t, () => seesPart('$name eingelagert'), 'eingelagert');
      if (seesPart('Auf dem Handy gespeichert')) _log('$name wartet: Die Verbindung war kurz weg');
      Product? product;
      for (var i = 0; i < 30 && product?.imageVersion == null; i++) {
        await t.pump(const Duration(seconds: 1));
        product = (await ProductService().getProducts()).where((p) => p.name == name).singleOrNull;
      }
      expect(product?.imageVersion, isNotNull, reason: 'Bild zu $name');
      if (own) {
        final (bytes, _) = await ProductImages.load(ApiConfig.baseUrl, product!.id, product.imageVersion!);
        final shown = await decodeImageFromList(bytes);
        expect([shown.width, shown.height], [closeTo(600, 4), closeTo(900, 1)], reason: 'zugeschnitten');
      }
      _log('$name eingelagert, Bild ist gesetzt');
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  // Jede Seite hat ihre eigene Kamera, das Handy aber nur eine. Hier öffnet sich immer
  // schon die nächste, während die vorige noch schließt.
  testWidgets('13 „Barcode hinzufügen“ gleich nach der Scan-Seite und zweimal kurz nacheinander', (t) async {
    ReadBarcodePage.createEngine = () => ScanEngine(camera: ScanCamera(_SceneDriver.new));
    addTearDown(() => ReadBarcodePage.createEngine = ScanEngine.new);
    await startApp(t, _url);
    await ServerVersion.refresh();
    if (!ServerVersion.hasSeveralBarcodes) {
      _log('Test 13 übersprungen, das Backend ist älter als 1.0.7');
      return markTestSkipped('braucht Backend 1.0.7');
    }
    final run = DateTime.now().millisecondsSinceEpoch ~/ 1000, name = 'Limo $run';
    final id = (await ProductService().createProduct(barcode: _ean(run, 3), name: name)).id;
    final more = [(_ean(run, 4), 6), (_ean(run, 5), 10)];
    final empty = _SceneDriver.scene;
    final scenes = [for (final (code, _) in more) await t.runAsync(() => barcodeFrame(code))];
    final watch = Stopwatch();
    void start() {
      _SceneDriver.opens = 0;
      watch
        ..reset()
        ..start();
    }

    void done(String what) =>
        _log('$what: Barcode nach ${watch.elapsedMilliseconds} ms, ${_SceneDriver.opens} Mal geöffnet');

    _SceneDriver.frames = 0;
    await openTab(t, 'Scannen');
    await wait(t, () => _SceneDriver.frames >= 3, 'Bilder auf der Scan-Seite');
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Optionen')));
    await t.pump();
    start();
    _SceneDriver.scene = scenes.first;
    String? read;
    Navigator.of(t.element(find.byType(NavigationBar)))
        .push(MaterialPageRoute<String>(builder: (_) => const ReadBarcodePage()))
        .then((code) => read = code);
    await wait(t, () => read != null, 'Barcode gleich nach der Scan-Seite', 20);
    expect(read, more.first.$1);
    done('Gleich nach der Scan-Seite');
    _SceneDriver.scene = empty;
    await t.pump(const Duration(seconds: 1));

    await tapOn(t, find.text('Produkte'));
    await wait(t, () => find.widgetWithText(TextField, 'Suchen').evaluate().isNotEmpty, 'Produktliste');
    await t.enterText(find.widgetWithText(TextField, 'Suchen'), name);
    await closeKeyboard(t);
    await wait(t, () => find.widgetWithText(ListTile, name).evaluate().isNotEmpty, 'Produkt in der Liste');
    await tapOn(t, find.widgetWithText(ListTile, name));
    await wait(t, () => sees('Barcodes'), 'Produktseite');
    await tapOn(t, find.text('Barcodes'));
    await t.pump(const Duration(milliseconds: 700));
    final add = find.descendant(of: find.byType(ProductBarcodes), matching: find.text('Barcode hinzufügen'));
    final page = find.byType(ReadBarcodePage);
    Future<void> open() async {
      await tapOn(t, add);
      await wait(t, () => page.evaluate().isNotEmpty, 'Seite zum Lesen');
    }

    // Einmal zurück, während die Kamera noch startet, einmal, während sie läuft.
    for (final running in [false, true]) {
      _SceneDriver.frames = 0;
      await open();
      running
          ? await wait(t, () => _SceneDriver.frames >= 3, 'Bilder auf der Seite zum Lesen')
          : await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.byType(BackButton).last); // Die Seite darunter kann noch zu sehen sein.
      await wait(t, () => page.evaluate().isEmpty, 'zurück auf der Produktseite');
    }
    for (final (i, (code, size)) in more.indexed) {
      start();
      await open();
      _SceneDriver.scene = scenes[i];
      await wait(t, () => sees('Wie viele Stück sind in einer Packung?'), 'Barcode ${i + 1}', 20);
      done('Barcode hinzufügen ${i + 1}');
      _SceneDriver.scene = empty;
      await t.pump(const Duration(milliseconds: 500));
      await tapOn(t, find.descendant(of: find.byType(PackageQuestion), matching: find.text('$size')));
      await wait(t, () => sees('Barcode $code hinzugefügt, $size Stück pro Packung.'), 'Barcode ${i + 1} eingetragen');
    }
    final product = await ProductService().getProduct(id);
    expect([for (final code in product.barcodes) product.sizeOf(code)], [1, 6, 10]);

    for (var i = 0; i < 2; i++) {
      await t.tap(find.byType(BackButton));
      await t.pump(const Duration(seconds: 1));
    }
    _SceneDriver.frames = 0;
    await openTab(t, 'Scannen');
    await wait(t, () => _SceneDriver.frames >= 3, 'danach wieder Bilder auf der Scan-Seite');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  /// Die Zahl im Feld [label] auf „Start“.
  int count(WidgetTester t, String label) => [
        for (final e in find.descendant(of: find.widgetWithText(ListTile, label), matching: find.byType(Text)).evaluate())
          ?int.tryParse((e.widget as Text).data ?? ''),
      ].single;

  /// Beendet die App und öffnet sie ohne Verbindung wieder. Im Speicher bleibt nichts.
  Future<void> restartOffline(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
    SharedPreferences.resetStatic();
    Outbox.restart();
    await t.pumpWidget(const FoodStockApp());
    await wait(t, () => sees('Ohne Verbindung weiter'), 'Start ohne Verbindung', 30);
    await tapOn(t, find.text('Ohne Verbindung weiter'));
    await wait(t, () => seesPart('Keine Verbindung. Stand von'), 'gemerkter Stand auf „Start“', 30);
  }

  testWidgets('14 Ohne Verbindung: „Start“, Ablauf und Einkaufsliste, abhaken, neu starten, senden', (t) async {
    final relay = await _Relay.start();
    addTearDown(relay.close);
    await startApp(t, relay.url);
    final run = DateTime.now().millisecondsSinceEpoch ~/ 1000, code = _ean(run, 7), name = 'Einkauf $run';
    final now = DateTime.now(), yesterday = DateTime(now.year, now.month, now.day - 1);
    final place = await StorageLocationService().create('Korb $run');
    final id = (await ProductService().createProduct(barcode: code, name: name, defaultStorageLocationId: place.id)).id;
    // Mindestbestand 5: So bleibt es auch nach dem Einlagern von einem Stück auf der Liste.
    await ProductService().updateProduct(id, name: name, manufacturer: '', category: '', barcode: code, //
        unit: 'Stück', defaultStorageLocationId: place.id, minimumStock: 5, idealStock: null);
    await InventoryService().add(productId: id, quantity: 1, expirationDate: yesterday, operationId: const Uuid().v4());
    await openTab(t, 'Optionen');
    await openTab(t, 'Start');
    const labels = ['Lebensmittel gesamt', 'Abgelaufen', 'Dringend (bis 3 Tage)', 'Bald (4 bis 7 Tage)', 'Einkaufsliste'];
    await t.pump(const Duration(seconds: 2));
    final online = {for (final l in labels) l: count(t, l)};
    await OfflineCache.refresh();

    /// Der Stand beim Server, an App und Zwischenserver vorbei. null, wenn es nicht auf der Liste steht.
    Future<String?> onServer() async {
      final answer = await http.get(Uri.parse('$_url/shopping-list'),
          headers: {'Authorization': 'Bearer ${FoodStockApiClient().accessToken}'});
      expect(answer.statusCode, 200);
      return (jsonDecode(answer.body) as List).where((e) => e['product_id'] == id).singleOrNull?['status'] as String?;
    }

    expect(await onServer(), isNot(anyOf(isNull, 'purchased')));
    relay.link = _Link.down;
    await restartOffline(t);
    expect({for (final l in labels) l: count(t, l)}, online, reason: 'dieselben Zahlen wie mit Verbindung');
    await tapOn(t, find.text('Abgelaufen'));
    await wait(t, () => sees(name), 'Ablaufliste ohne Verbindung', 30);
    await t.tap(find.byType(BackButton));
    await t.pump(const Duration(seconds: 1));

    Finder line() => find.widgetWithText(CheckboxListTile, name);
    bool? ticked() => t.widget<CheckboxListTile>(line()).value;
    Future<void> openList() async {
      await tapOn(t, find.text('Einkaufsliste'));
      await wait(t, () => seesPart('Keine Verbindung. Stand von'), 'Einkaufsliste ohne Verbindung', 30);
      await t.scrollUntilVisible(line(), 200,
          scrollable: find.descendant(of: find.byType(ShoppingListPage), matching: find.byType(Scrollable)).first);
    }

    await openList();
    await tapOn(t, line());
    await wait(t, () => seesPart('wartet noch'), 'Haken wartet');
    expect(ticked(), isTrue);
    await restartOffline(t);
    expect(count(t, 'Einkaufsliste'), online['Einkaufsliste']! - 1);
    await openList();
    expect(ticked(), isTrue, reason: 'der Haken übersteht einen Neustart');
    _log('Ohne Verbindung abgehakt, auch nach einem Neustart zu sehen');
    await t.tap(find.byType(BackButton));
    await t.pump(const Duration(seconds: 1));

    await openTab(t, 'Scannen');
    await typeEan(t, code, mode: 'Einlagern');
    await wait(t, () => sees('Ohne MHD'), 'MHD-Schritt', 30);
    await tapOn(t, find.text('Ohne MHD'));
    await wait(t, () => seesPart('aktuell 1 im Bestand'), 'bekannt', 30);
    await tapOn(t, find.text('1 Stück einlagern'));
    await wait(t, () => sees('2 Buchungen warten'), 'Einlagern wartet', 30);
    await tapOn(t, find.text('2 Buchungen warten'));
    await wait(t, () => sees('$name abgehakt') && sees('Jetzt senden'), 'Liste der wartenden Buchungen', 30);
    relay.changes.clear();
    relay.link = _Link.up;
    await tapOn(t, find.text('Jetzt senden'));
    await wait(t, () => sees('Alles gesendet, nichts wartet mehr.'), 'gesendet', 30);
    expect(relay.changes, ['PATCH /shopping-list/$id', 'POST /inventory'], reason: 'der Haken vor dem Einlagern');
    expect(await onServer(), 'on_list', reason: 'eins reicht nicht, deshalb setzt der Server es wieder auf die Liste');
    _log('Haken und Einlagern in der richtigen Reihenfolge gesendet');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('15 Neues Produkt ohne den Server: Die App fragt selbst, hier eine Attrappe', (t) async {
    final relay = await _Relay.start();
    addTearDown(relay.close);
    final run = DateTime.now().millisecondsSinceEpoch ~/ 1000, code = _ean(run, 8), other = _ean(run, 9);
    final api = FoodStockApiClient(), real = api.httpClient, world = _FakeWorld(real, {code: 'Riegel $run'});
    api.httpClient = world;
    addTearDown(() => api.httpClient = real);
    await startApp(t, relay.url);
    await ServerVersion.refresh();
    await StorageLocationService().create('Regal $run');
    await OfflineCache.refresh();
    relay.link = _Link.down;
    await openTab(t, 'Scannen');
    await typeEan(t, other, mode: 'Einlagern');
    await wait(t, () => sees('Ohne MHD'), 'MHD-Schritt', 30);
    await tapOn(t, find.text('Ohne MHD'));
    await wait(t, () => seesPart('Open Food Facts kennt diesen Barcode nicht.'), 'dort unbekannt', 30);
    await typeEan(t, code, mode: 'Einlagern');
    await wait(t, () => sees('Ohne MHD'), 'MHD-Schritt', 30);
    await tapOn(t, find.text('Ohne MHD'));
    await wait(t, () => seesPart('Der Vorschlag kommt direkt von Open Food Facts.'), 'Vorschlag', 30);
    expect(t.widget<TextField>(find.widgetWithText(TextField, 'Produkt')).controller!.text, 'Riegel $run');
    expect(world.asked.map((u) => '${u.scheme}://${u.host}').toSet(), {'https://world.openfoodfacts.org'});
    if (ServerVersion.hasPackageSize) {
      expect(seesPart('Laut Open Food Facts sind es 6'), isTrue);
      await tapOn(t, find.descendant(of: find.byType(PackageQuestion), matching: find.text('6')));
      await t.pump(const Duration(milliseconds: 700));
    }
    await tapOn(t, find.byType(DropdownButton<int>));
    await t.pump(const Duration(milliseconds: 700));
    await tapOn(t, find.text('Regal $run').last);
    await t.pump(const Duration(milliseconds: 700));
    await tapOn(t, find.textContaining(RegExp(r'^\d+ Stück einlagern$')));
    await wait(t, () => sees('1 Buchung wartet'), 'wartet', 30);
    final quantity = Outbox().waiting.single.quantity;
    relay.link = _Link.up;
    await tapOn(t, find.text('1 Buchung wartet'));
    await wait(t, () => sees('Jetzt senden') || seesPart('Alles gesendet'), 'Liste der wartenden Buchungen', 30);
    if (sees('Jetzt senden')) await tapOn(t, find.text('Jetzt senden'));
    await wait(t, () => seesPart('Alles gesendet'), 'gesendet', 30);
    final product = (await ProductService().getProducts()).singleWhere((p) => p.barcode == code);
    expect((product.name, product.manufacturer), ('Riegel $run', 'Nordwind'));
    expect((await InventoryService().getInventoryForProduct(product.id)).single.quantity, quantity);
    _log('Neues Produkt ohne Server vorgeschlagen und danach angelegt');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('16 Produktbilder vorab laden, wenn das Netz kein Datenlimit hat', (t) async {
    await startApp(t, _url);
    await ServerVersion.refresh();
    if (!ServerVersion.isRecent) return markTestSkipped('braucht Backend ${ServerVersion.needed}');
    final metered = await const MethodChannel('foodstock/network').invokeMethod<bool>('isMetered');
    expect(metered, isNotNull, reason: 'Android gibt Auskunft über das Netz');
    _log('Netz mit Datenlimit: $metered');
    final run = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final id = (await ProductService().createProduct(barcode: _ean(run, 1), name: 'Vorab $run')).id;
    final drawing = ui.PictureRecorder();
    Canvas(drawing).drawColor(Colors.orange, BlendMode.src);
    final png = (await (await drawing.endRecording().toImage(600, 400)).toByteData(format: ui.ImageByteFormat.png))!;
    await ProductService().uploadImage(id, png.buffer.asUint8List());
    final file = File('${ProductImages.root.path}/${Uri.encodeComponent(ApiConfig.baseUrl)}/$id');
    for (final free in [false, true]) {
      Network.ask = () async => free;
      await OfflineCache.refresh();
      await ImagePreload.run();
      expect(file.existsSync(), free, reason: 'nur ohne Datenlimit');
    }
    Network.ask = Network.askAndroid;
    _log('Bild vorab geladen, ohne es anzusehen');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  tearDownAll(() => _log('FERTIG'));
}
