import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/scan/camera_frame.dart';
import 'package:foodstockmobile/scan/date_parser.dart';
import 'package:foodstockmobile/scan/scan_camera.dart';
import 'package:foodstockmobile/scan/scan_engine.dart';
import 'package:foodstockmobile/scan/text_layout.dart' show unclearMark;

import 'fakes.dart';

void main() {
  late FakeHardware hw;
  late ScanCamera camera;

  setUp(() {
    hw = FakeHardware();
    camera = ScanCamera(hw.create);
  });

  /// Lässt Zeit vergehen, auf Wunsch mit 10 Bildern pro Sekunde.
  Future<void> pass(WidgetTester t, Duration d, {bool frames = false}) async {
    for (var i = 0; i < d.inMilliseconds ~/ 100; i++) {
      await t.pump(const Duration(milliseconds: 100));
      if (frames && camera.status == CameraStatus.running) hw.frame();
    }
  }

  testWidgets('hektisches Umschalten öffnet nie zwei Kameras', (t) async {
    for (var i = 0; i < 20; i++) {
      i.isEven ? camera.start() : camera.stop();
      await t.pump(Duration(milliseconds: 30 * (i % 5)));
    }
    camera.start();
    await pass(t, const Duration(seconds: 1), frames: true);
    expect(camera.status, CameraStatus.running);
    expect(hw.maxOpen, 1);
    camera.stop();
    await pass(t, const Duration(seconds: 1));
    expect(camera.status, CameraStatus.off);
    expect(hw.openNow, 0);
  });

  testWidgets('eingefrorene Kamera startet von selbst neu', (t) async {
    camera.start();
    await pass(t, const Duration(seconds: 3), frames: true);
    expect(hw.opened, 1);
    await pass(t, const Duration(seconds: 6)); // keine Bilder
    await pass(t, const Duration(seconds: 1), frames: true);
    expect(hw.opened, 2);
    expect(hw.openNow, 1);
    expect(camera.status, CameraStatus.running);
    camera.stop();
    await pass(t, const Duration(seconds: 1));
  });

  testWidgets('gibt nach mehreren Versuchen mit Meldung auf und lässt sich neu starten', (t) async {
    camera.start();
    await pass(t, const Duration(seconds: 40));
    expect(camera.status, CameraStatus.error);
    expect(camera.error, contains('keine Bilder'));
    expect(hw.openNow, 0);

    camera.start();
    await pass(t, const Duration(seconds: 2), frames: true);
    expect(camera.status, CameraStatus.running);
    camera.stop();
    await pass(t, const Duration(seconds: 1));
  });

  testWidgets('hängendes Öffnen blockiert nicht für immer', (t) async {
    hw.hangOpen = true;
    camera.start();
    await pass(t, const Duration(milliseconds: 8200));
    hw.hangOpen = false;
    await pass(t, const Duration(seconds: 2), frames: true);
    expect(camera.status, CameraStatus.running);
    camera.stop();
    await pass(t, const Duration(seconds: 1));
  });

  testWidgets('belegte Kamera meldet Fehler, verweigerte Berechtigung eigenen Zustand', (t) async {
    hw.failOpen = true;
    camera.start();
    await pass(t, const Duration(seconds: 5));
    expect(camera.status, CameraStatus.error);
    hw
      ..failOpen = false
      ..denied = true;
    camera.start();
    await pass(t, const Duration(seconds: 1));
    expect(camera.status, CameraStatus.denied);
  });

  testWidgets('nach einer Ablehnung wird nur noch nachgesehen, bis die Berechtigung da ist', (t) async {
    hw.denied = true;
    camera.start();
    await pass(t, const Duration(seconds: 1));
    final seen = <CameraStatus>[];
    camera.addListener(() => seen.add(camera.status));
    for (var i = 0; i < 3; i++) {
      camera.stop();
      camera.start();
      await pass(t, const Duration(seconds: 1));
    }
    expect(hw.requests, 1);
    expect(camera.status, CameraStatus.denied);
    expect(seen, isEmpty, reason: 'der Hinweis bleibt ohne Flackern stehen');

    hw.denied = false; // in den Android-Einstellungen erlaubt
    camera.stop();
    camera.start();
    await pass(t, const Duration(seconds: 1), frames: true);
    expect(camera.status, CameraStatus.running);
    expect(hw.requests, 1);
    camera.stop();
    await pass(t, const Duration(seconds: 1));
    expect(camera.status, CameraStatus.off);
  });

  testWidgets('langes Zögern bei der Berechtigung ist kein Kamerafehler', (t) async {
    hw.permissionDelay = const Duration(seconds: 20);
    camera.start();
    await pass(t, const Duration(seconds: 19));
    expect(camera.status, CameraStatus.starting);
    await pass(t, const Duration(seconds: 2), frames: true);
    expect(camera.status, CameraStatus.running);
    expect(hw.opened, 1);
    camera.stop();
    await pass(t, const Duration(seconds: 1));
  });

  group('ScanEngine', () {
    late FakeRecognizer ocr;
    late ScanEngine engine;
    setUp(() {
      ocr = FakeRecognizer();
      engine = ScanEngine(camera: camera, recognizer: ocr);
    });

    Future<void> finish(WidgetTester t) async {
      engine.dispose();
      await pass(t, const Duration(seconds: 5));
    }

    testWidgets('meldet einen Barcode genau einmal und erst nach zwei gleichen Lesungen', (t) async {
      camera.start();
      final seen = <String>[];
      engine
        ..onBarcode = seen.add
        ..target = ScanTarget.barcode;
      await pass(t, const Duration(milliseconds: 300));
      ocr.nextBarcode = '96385074';
      hw.frame();
      await t.pump();
      expect(seen, isEmpty);
      ocr.nextBarcode = '4006381333931';
      hw.frame();
      await t.pump();
      expect(seen, isEmpty);
      await pass(t, const Duration(seconds: 1), frames: true);
      expect(seen, ['4006381333931']);
      await finish(t);
    });

    testWidgets('Barcode und MHD laufen über dieselbe Kamera', (t) async {
      camera.start();
      DateCapture? result;
      engine
        ..onBarcode = ((_) => engine.target = ScanTarget.date)
        ..onDate = ((c) => result = c)
        ..target = ScanTarget.barcode;
      ocr
        ..nextBarcode = '4006381333931'
        ..nextText = 'MHD 12.05.2031';
      await pass(t, const Duration(seconds: 2), frames: true);
      expect(result!.reading!.date, DateTime(2031, 5, 12));
      expect(result!.preview, isNotEmpty);
      expect(hw.opened, 1);
      await finish(t);
    });

    testWidgets('eine hängende Erkennung legt den Scanner nicht lahm', (t) async {
      camera.start();
      String? seen;
      engine
        ..onBarcode = ((b) => seen = b)
        ..target = ScanTarget.barcode;
      ocr
        ..nextBarcode = '4006381333931'
        ..hang = true;
      await pass(t, const Duration(seconds: 1), frames: true);
      expect(ocr.calls, 1); // immer nur ein Bild in Arbeit
      ocr.hang = false;
      await pass(t, const Duration(seconds: 5), frames: true);
      expect(seen, '4006381333931');
      await finish(t);
    });

    testWidgets('Punktschrift, die nur gefiltert lesbar ist, wird erkannt und lässt keinen Hinweis flackern', (t) async {
      camera.start();
      DateCapture? result;
      engine
        ..onDate = ((c) => result = c)
        ..target = ScanTarget.date;
      final hints = <DateHint>[];
      engine.dateHint.addListener(() => hints.add(engine.dateHint.value));
      ocr
        ..nextText = '12:31 L1'
        ..filteredText = 'LK 016 … …';
      await pass(t, const Duration(seconds: 1), frames: true);
      expect(hints, isEmpty);
      ocr.filteredText = 'LK 016 19:23\nR1 12/2031';
      await pass(t, const Duration(seconds: 2), frames: true);
      expect(result!.reading!.date, DateTime(2031, 12, 31));
      await finish(t);
    });

    testWidgets('Auslöser nimmt das vollständigste Datum aus allen Filtern', (t) async {
      camera.start();
      await pass(t, const Duration(milliseconds: 300));
      ocr
        ..nextText = 'MHD 05/2031'
        ..filteredText = 'MHD 12.05.2031';
      DateCapture? shot;
      engine.captureDate().then((c) => shot = c);
      await pass(t, const Duration(seconds: 1), frames: true);
      expect(shot!.reading, DateReading(DateTime(2031, 5, 12), confidence: 2));
      await finish(t);
    });

    group('Bilder, die während der Erkennung kommen', () {
      testWidgets('nach einem Bild geht es gleich mit dem neuesten weiter', (t) async {
        camera.start();
        await pass(t, const Duration(milliseconds: 300));
        ocr.slow = const Duration(milliseconds: 250);
        engine.target = ScanTarget.date;
        for (var i = 0; i < 3; i++) {
          hw.picture = CameraFrame(nv21: blankFrame.nv21, width: 160, height: 80, rotation: i * 90);
          hw.frame();
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(ocr.frames.map((f) => f.rotation), [0, 180], reason: 'das mittlere Bild ist überholt');
        hw.frame();
        await finish(t);
        expect(ocr.frames, hasLength(2), reason: 'nach dem Schließen keines mehr');
      });

      testWidgets('beim Barcode zählt erst das nächste', (t) async {
        camera.start();
        await pass(t, const Duration(milliseconds: 300));
        ocr.slow = const Duration(milliseconds: 250);
        engine.target = ScanTarget.barcode;
        for (var i = 0; i < 3; i++) {
          hw.frame();
        }
        await pass(t, const Duration(milliseconds: 600));
        expect(ocr.calls, 1);
        hw.frame();
        await pass(t, const Duration(milliseconds: 300));
        expect(ocr.calls, 2);
        await finish(t);
      });

      testWidgets('ein Bild von vor dem Umschalten zählt nicht mehr', (t) async {
        camera.start();
        await pass(t, const Duration(milliseconds: 300));
        ocr.slow = const Duration(milliseconds: 250);
        engine.target = ScanTarget.date;
        hw
          ..frame()
          ..frame();
        engine.target = ScanTarget.barcode;
        engine.target = ScanTarget.date;
        await t.pump(const Duration(milliseconds: 300));
        expect(ocr.frames, hasLength(1));
        await finish(t);
      });
    });

    testWidgets('ist die Zuordnung der Zeilen unklar, kommt auch später kein falsches Datum', (t) async {
      camera.start();
      await pass(t, const Duration(milliseconds: 300));
      DateCapture? found;
      engine
        ..onDate = ((d) => found = d)
        ..target = ScanTarget.date;
      for (var i = 0; i < 40; i++) {
        ocr.nextText = i % 5 == 4 ? 'haltbar bis\n12.30' : '$unclearMark\nhaltbar bis\n20.06.2031\n12.30';
        await pass(t, const Duration(milliseconds: 100), frames: true);
      }
      expect(found, isNull);
      expect(ocr.frames.length, greaterThan(30));

      DateCapture? shot;
      ocr.nextText = '$unclearMark\nhaltbar bis\n20.06.2031\n12.30';
      engine.captureDate().then((c) => shot = c);
      await pass(t, const Duration(milliseconds: 200), frames: true);
      ocr.nextText = 'haltbar bis\n12.30';
      await pass(t, const Duration(seconds: 2), frames: true);
      expect(shot!.reading, isNull);
      expect(shot!.text, startsWith(unclearMark));
      await finish(t);
    });

    testWidgets('nach einem unklaren Bild liefert auch der Auslöser kein Datum, erst der Neubeginn', (t) async {
      camera.start();
      await pass(t, const Duration(milliseconds: 300));
      engine
        ..onDate = ((_) {})
        ..target = ScanTarget.date;
      ocr.nextText = '$unclearMark\nhaltbar bis\n20.06.2031\n12.30';
      await pass(t, const Duration(milliseconds: 300), frames: true);

      DateCapture? shot;
      Future<void> shoot() async {
        shot = null;
        engine.captureDate().then((c) => shot = c);
        await pass(t, const Duration(seconds: 2), frames: true);
      }

      ocr.nextText = 'haltbar bis\n12.30';
      await shoot();
      expect(shot!.reading, isNull);
      engine.target = ScanTarget.date;
      ocr.nextText = 'haltbar bis\n20.06.2031';
      await shoot();
      expect(shot!.reading?.date, DateTime(2031, 6, 20));
      await finish(t);
    });

    testWidgets('auch bei einem Foto zählt dann kein Datum', (t) async {
      await t.runAsync(() async {
        final folder = await Directory.systemTemp.createTemp('foto');
        final photo = await File('${folder.path}/mhd.png').writeAsBytes(blankFrame.toPng());
        const wrong = 'haltbar bis\n12.30', unclear = '$unclearMark\nhaltbar bis\n20.06.2031\n12.30';
        for (final at in [0, 1, 3]) {
          ocr.nextTexts
            ..clear()
            ..addAll([for (var i = 0; i < 4; i++) i == at ? unclear : wrong]);
          expect((await engine.readDateFromPhoto(photo.path)).reading, isNull, reason: 'unklar in Lesung $at');
        }
        ocr.nextTexts
          ..clear()
          ..addAll(['', 'haltbar bis\n20.06.2031', '', '']);
        expect((await engine.readDateFromPhoto(photo.path)).reading?.date, DateTime(2031, 6, 20));
        await folder.delete(recursive: true);
      });
    });

    testWidgets('Auslöser liefert auch ohne Datum ein Ergebnis', (t) async {
      camera.start();
      await pass(t, const Duration(milliseconds: 300));
      ocr.nextText = 'unleserlich';
      DateCapture? shot;
      engine.captureDate().then((c) => shot = c);
      await pass(t, const Duration(milliseconds: 1200), frames: true); // zwei Bilder je Filter
      expect(shot!.reading, isNull);
      expect(shot!.text, 'unleserlich');
      await finish(t);
    });
  });
}
