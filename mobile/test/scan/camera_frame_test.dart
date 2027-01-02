import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/scan/camera_frame.dart';
import 'package:foodstockmobile/scan/ean.dart';
import 'package:image/image.dart' as img;

/// Baut ein Sensorbild, dessen aufrechte Ansicht im Feld [mark] weiß ist.
CameraFrame frameWith(Rect mark, int rotation) {
  final upright = img.Image(width: 80, height: 160, numChannels: 1);
  for (var y = 0; y < 160; y++) {
    for (var x = 0; x < 80; x++) {
      upright.setPixelR(x, y, mark.contains(Offset((x + .5) / 80, (y + .5) / 160)) ? 255 : 10);
    }
  }
  final sensor = rotation == 0 ? upright : img.copyRotate(upright, angle: 360 - rotation);
  final bytes = Uint8List(sensor.width * sensor.height * 3 ~/ 2)
    ..fillRange(sensor.width * sensor.height, sensor.width * sensor.height * 3 ~/ 2, 128);
  for (final p in sensor) {
    bytes[p.y * sensor.width + p.x] = p.r.toInt();
  }
  return CameraFrame(nv21: bytes, width: sensor.width, height: sensor.height, rotation: rotation);
}

void main() {
  for (final rotation in [0, 90, 180, 270]) {
    test('Ausschnitt trifft bei Drehung $rotation die markierte Stelle', () {
      const mark = Rect.fromLTRB(0.1, 0.6, 0.7, 0.85); // absichtlich nicht mittig
      final cut = frameWith(mark, rotation).crop(mark);
      expect(cut.nv21.length, cut.width * cut.height * 3 ~/ 2);
      final png = img.decodePng(cut.toPng())!;
      expect(png.width, closeTo(48, 2));
      expect(png.height, closeTo(40, 2));
      expect(png.where((p) => p.r > 200).length / (png.width * png.height), greaterThan(0.95));
    });
  }

  test('Rahmen auf dem Bildschirm entspricht dem Ausschnitt im Bild', () {
    // Breite passt, das Bild ragt oben und unten je 200 Punkte über.
    final area = frameAreaFor(
      window: const Rect.fromLTRB(36, 100, 324, 140),
      view: const Size(360, 240),
      image: const Size(720, 1280),
    );
    expect(area.left, closeTo(0.1, 1e-9));
    expect(area.right, closeTo(0.9, 1e-9));
    expect(area.top, closeTo(300 / 640, 1e-9));
    expect(area.bottom, closeTo(340 / 640, 1e-9));
  });

  test('was im Ausschnitt liegt, findet sich auf dem Bildschirm wieder', () {
    // Wie oben. Ein Barcode von Bildpunkt (360, 640) bis (432, 680) liegt ab der Mitte der Vorschau.
    const view = Size(360, 240), image = Size(720, 1280);
    for (final window in [const Rect.fromLTRB(36, 100, 324, 140), const Rect.fromLTRB(8, 8, 352, 232)]) {
      final area = frameAreaFor(window: window, view: view, image: image);
      final box = Rect.fromLTRB(
        (360 / 720 - area.left) / area.width,
        (640 / 1280 - area.top) / area.height,
        (432 / 720 - area.left) / area.width,
        (680 / 1280 - area.top) / area.height,
      );
      final shown = viewRectFor(box: box, area: area, view: view, image: image);
      for (final (a, b) in [(shown.left, 180), (shown.top, 120), (shown.right, 216), (shown.bottom, 140)]) {
        expect(a, closeTo(b, 1e-9));
      }
    }
  });

  test('EAN-Prüfziffer', () {
    expect(hasValidEanChecksum('4006381333931'), isTrue);
    expect(hasValidEanChecksum('96385074'), isTrue);
    expect(hasValidEanChecksum('036000291452'), isTrue);
    expect(hasValidEanChecksum('4006381333932'), isFalse);
    expect(hasValidEanChecksum('4006381333'), isFalse);
    expect(hasValidEanChecksum(''), isFalse);
  });
}
