import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/scan/camera_frame.dart';
import 'package:foodstockmobile/scan/dot_print.dart';
import 'package:image/image.dart' as img;

/// Ein Sensorbild, das aufrecht so aussieht wie [upright].
CameraFrame sensor(img.Image upright, int rotation) {
  final turned = rotation == 0 ? upright : img.copyRotate(upright, angle: 360 - rotation);
  final size = turned.width * turned.height;
  final bytes = Uint8List(size * 3 ~/ 2)..fillRange(size, size * 3 ~/ 2, 128);
  for (final p in turned) {
    bytes[p.y * turned.width + p.x] = p.r.toInt();
  }
  return CameraFrame(nv21: bytes, width: turned.width, height: turned.height, rotation: rotation);
}

void main() {
  const filter = (blurX: 0.0, blurY: 2.5, scaleX: 1.0, scaleY: 0.5);

  for (final rotation in [0, 90, 180, 270]) {
    test('übereinander stehende Punkte verschmelzen, nebeneinander stehende nicht, Drehung $rotation', () {
      // Zwei Spalten aus Punkten, alle vier Pixel einer.
      final upright = img.Image(width: 120, height: 80, numChannels: 1)..clear(img.ColorRgb8(200, 200, 200));
      for (var y = 20; y < 60; y += 4) {
        for (final x in [40, 41, 50, 51]) {
          upright
            ..setPixelR(x, y, 20)
            ..setPixelR(x, y + 1, 20);
        }
      }
      final result = applyDotFilter(sensor(upright, rotation), filter);
      expect(result.nv21.length, result.width * result.height * 3 ~/ 2);
      expect((result.scaleX, result.scaleY), (1, 0.5));
      final seen = img.decodePng(result.toPng())!;
      expect((seen.width, seen.height), (120, 40));
      final stroke = [for (var y = 14; y < 26; y++) seen.getPixel(40, y).r];
      expect(stroke.every((v) => (v - 110).abs() < 12), isTrue, reason: 'gleichmäßiger Strich: $stroke');
      for (var y = 14; y < 26; y++) {
        expect(seen.getPixel(45, y).r, closeTo(200, 2), reason: 'Lücke zwischen den Spalten');
      }
      expect(seen.getPixel(5, 5).r, closeTo(200, 2), reason: 'Die Helligkeit bleibt.');
    });
  }

  // Von nahem liegen die Punkte einer Ziffer weit auseinander. Dafür gibt es den vierten Filter.
  for (final (name, pitch) in [('dicht', 5), ('weit auseinander', 13)]) {
    test('stehen die Punkte $name, macht ein Filter Striche daraus', () {
      final upright = img.Image(width: 120, height: 240, numChannels: 1)..clear(img.ColorRgb8(200, 200, 200));
      for (var y = 40; y < 200; y += pitch) {
        for (var dy = 0; dy < pitch * 0.45; dy++) {
          for (var x = 56; x < 64; x++) {
            upright.setPixelR(x, y + dy, 20);
          }
        }
      }
      /// Wie stark der Strich noch schwankt, gemessen an seinem Abstand zum Hintergrund.
      double ripple(DotFilter f) {
        final seen = img.decodePng(applyDotFilter(sensor(upright, 90), f).toPng())!;
        final stroke = [
          for (var y = seen.height * 2 ~/ 5; y < seen.height * 3 ~/ 5; y++) seen.getPixel(seen.width ~/ 2, y).r.toDouble(),
        ];
        final dark = stroke.reduce(math.min), light = stroke.reduce(math.max);
        return (light - dark) / (200 - dark);
      }

      expect(dotFilters.map(ripple).reduce(math.min), lessThan(0.2), reason: '${dotFilters.map(ripple)}');
    });
  }

  test('alle Filter liefern gerade Maße und merken sich die Größenänderung', () {
    final frame = sensor(img.Image(width: 606, height: 384, numChannels: 1), 90);
    for (final f in dotFilters) {
      final result = applyDotFilter(frame, f);
      expect((result.width.isEven, result.height.isEven), (true, true));
      // Aufrecht ist die Breite des Sensorbildes die Höhe.
      expect(result.height / result.scaleX, closeTo(606, 0.01));
      expect(result.width / result.scaleY, closeTo(384, 0.01));
    }
    final tiny = applyDotFilter(sensor(img.Image(width: 40, height: 32, numChannels: 1), 0), dotFilters.first);
    expect((tiny.width, tiny.height), (32, 32), reason: 'ML Kit braucht 32 Pixel');
  });

  test('ein Foto wird zum Graustufenbild', () async {
    final photo = img.Image(width: 301, height: 200)..clear(img.ColorRgb8(255, 0, 0));
    final frame = await CameraFrame.fromPhoto(img.encodePng(photo), maxWidth: 150);
    expect((frame.width, frame.height), (150, 98), reason: 'gerade Maße');
    expect(frame.nv21[500], closeTo(76, 2));
    expect(frame.nv21.length, 150 * 98 * 3 ~/ 2);
  });
}
