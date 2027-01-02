import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/scan/barcode_vote.dart';
import 'package:foodstockmobile/scan/camera_frame.dart';
import 'package:foodstockmobile/scan/scan_camera.dart';
import 'package:foodstockmobile/scan/scan_engine.dart';
import 'package:foodstockmobile/ui/widgets/barcode_marks.dart';
import 'package:foodstockmobile/ui/widgets/camera_pane.dart';
import 'package:image/image.dart' as img;

import 'fakes.dart';

/// Vor der Kamera liegen zwei helle Felder. Vorschau und Bildstrom zeigen sie an
/// derselben Stelle, auch beim Zoomen.
class _Scene extends FakeDriver {
  _Scene(super.hardware, this.imageSize);
  @override
  final Size imageSize;

  static const places = {'A': Rect.fromLTRB(0.36, 0.42, 0.44, 0.47), 'B': Rect.fromLTRB(0.56, 0.52, 0.64, 0.58)};
  static const grays = {'A': 250, 'B': 150};

  Rect _shown(Rect r) {
    Offset move(Offset o) => (o - const Offset(0.5, 0.5)) * zoom + const Offset(0.5, 0.5);
    final area = Rect.fromPoints(move(r.topLeft), move(r.bottomRight));
    return Rect.fromLTRB(area.left * imageSize.width, area.top * imageSize.height, area.right * imageSize.width,
        area.bottom * imageSize.height);
  }

  @override
  Widget buildPreview() => Stack(children: [
        for (final MapEntry(:key, :value) in places.entries)
          Positioned.fromRect(rect: _shown(value), child: SizedBox(key: ValueKey('Vorschau $key'))),
      ]);

  /// Der Sensor liefert das Bild um 90 Grad gedreht.
  CameraFrame picture() {
    final w = imageSize.width.toInt(), h = imageSize.height.toInt();
    final nv21 = Uint8List(w * h * 3 ~/ 2)..fillRange(w * h, w * h * 3 ~/ 2, 128);
    for (final MapEntry(:key, :value) in places.entries) {
      final r = _shown(value);
      for (var y = r.top.round(); y < r.bottom.round(); y++) {
        for (var x = r.left.round(); x < r.right.round(); x++) {
          nv21[(w - 1 - x) * h + y] = grays[key]!;
        }
      }
    }
    return CameraFrame(nv21: nv21, width: h, height: w, rotation: 90);
  }
}

/// Findet die Felder im ausgewerteten Ausschnitt.
class _FindsFields extends FakeRecognizer {
  @override
  Future<List<BarcodeHit>> barcodes(CameraFrame frame) async {
    final cut = img.decodePng(frame.toPng())!, found = <String, Rect>{};
    for (final p in cut) {
      for (final MapEntry(:key, :value) in _Scene.grays.entries) {
        if (p.r != value) continue;
        final pixel = Rect.fromLTWH(p.x / cut.width, p.y / cut.height, 1 / cut.width, 1 / cut.height);
        found[key] = found[key]?.expandToInclude(pixel) ?? pixel;
      }
    }
    return [for (final MapEntry(:key, :value) in found.entries) BarcodeHit(key, value)];
  }
}

void main() {
  for (final (name, pane, image) in [
    ('Bild höher als die Vorschau', const Size(360, 300), const Size(360, 640)),
    ('Bild breiter als die Vorschau', const Size(300, 620), const Size(360, 480)),
    ('beide gleich geformt', const Size(360, 640), const Size(360, 640)),
    ('quadratische Vorschau', const Size(340, 340), const Size(300, 400)),
  ]) {
    testWidgets('die Markierungen sitzen auf den Barcodes, auch nach dem Zoomen: $name', (t) async {
      final hw = FakeHardware();
      final camera = ScanCamera(() => hw.current = _Scene(hw, image));
      final engine = ScanEngine(camera: camera, recognizer: _FindsFields());
      await t.pumpWidget(MaterialApp(
        home: Center(child: SizedBox.fromSize(size: pane, child: CameraPane(engine: engine, label: 'Barcode ins Bild halten'))),
      ));
      camera.start();
      await t.pump(const Duration(milliseconds: 200));
      engine.target = ScanTarget.barcode;
      Future<void> look(int images) async {
        for (var i = 0; i < images; i++) {
          hw.frame((hw.current! as _Scene).picture());
          await t.pump(const Duration(milliseconds: 100));
        }
      }

      for (final zoom in [1.0, 2.0]) {
        await camera.setZoom(zoom);
        await t.pump();
        await look(1);
        expect(engine.choice.value.hits, isEmpty, reason: 'nach dem Zoomen gilt die alte Lage nicht mehr');
        await look(6);
        for (final code in _Scene.places.keys) {
          final there = t.getRect(find.byKey(ValueKey('Vorschau $code'))).inflate(6);
          final mark = t.getRect(find.byKey(ValueKey(code)));
          final expected = Rect.fromCenter(
              center: there.center, width: math.max(there.width, 48), height: math.max(there.height, 48));
          for (final (a, b) in [
            (mark.left, expected.left), (mark.top, expected.top), (mark.right, expected.right), (mark.bottom, expected.bottom), //
          ]) {
            // So ungenau ist schon der Ausschnitt: Er beginnt und endet an geraden Bildpunkten.
            expect(a, closeTo(b, 4), reason: '$code bei $zoom: $mark statt $expected');
          }
        }
      }
      await t.pumpWidget(const SizedBox());
      engine.dispose();
      await t.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('wandert ein Barcode, folgt die Markierung ohne Sprung und ohne Rückstand', (t) async {
    final hw = FakeHardware(), ocr = FakeRecognizer();
    final engine = ScanEngine(camera: ScanCamera(hw.create), recognizer: ocr);
    await t.pumpWidget(MaterialApp(home: CameraPane(engine: engine, label: '')));
    engine.camera.start();
    await t.pump(const Duration(milliseconds: 200));
    engine.target = ScanTarget.barcode;
    double left() => t.getRect(find.byKey(const ValueKey('A'))).left;
    Future<void> at(double x) async {
      ocr.nextHits = [
        BarcodeHit('A', Rect.fromLTWH(x, 0.1, 0.2, 0.1)),
        const BarcodeHit('B', Rect.fromLTWH(0.1, 0.8, 0.2, 0.1)),
      ];
      hw.frame();
      await t.pump();
      await t.pump();
    }

    await at(0.2);
    await at(0.2);
    final start = left();
    await at(0.4);
    await t.pump(const Duration(milliseconds: 50));
    final half = left();
    await t.pump(const Duration(milliseconds: 50));
    final end = left();
    expect((end - start) / (800 - 16), closeTo(0.2, 0.001));
    expect(half, inExclusiveRange(start, end));
    expect(find.byType(BarcodeMarks), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    engine.dispose();
    await t.pump(const Duration(seconds: 1));
  });
}
