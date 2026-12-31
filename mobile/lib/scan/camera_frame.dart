import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:image/image.dart' as img;

/// Ein Kamerabild im Format NV21, so wie es der Sensor liefert.
class CameraFrame {
  final Uint8List nv21;
  final int width;
  final int height;

  /// Drehung im Uhrzeigersinn (0, 90, 180, 270), nach der das Bild aufrecht steht.
  final int rotation;

  const CameraFrame({required this.nv21, required this.width, required this.height, required this.rotation});

  /// Schneidet [area] aus. [area] ist im aufrechten Bild angegeben, von 0 bis 1.
  CameraFrame crop(Rect area) {
    final r = Rect.fromLTRB(
      area.left.clamp(0.0, 1.0),
      area.top.clamp(0.0, 1.0),
      area.right.clamp(0.0, 1.0),
      area.bottom.clamp(0.0, 1.0),
    );
    final sensor = switch (rotation) {
      90 => Rect.fromLTRB(r.top, 1 - r.right, r.bottom, 1 - r.left),
      180 => Rect.fromLTRB(1 - r.right, 1 - r.bottom, 1 - r.left, 1 - r.top),
      270 => Rect.fromLTRB(1 - r.bottom, r.left, 1 - r.top, r.right),
      _ => r,
    };
    // NV21 speichert Farbe je 2x2 Pixel, deshalb nur gerade Koordinaten.
    int even(double v) => v.floor() & ~1;
    final left = even(sensor.left * width), top = even(sensor.top * height);
    // ML Kit verlangt mindestens 32x32 Pixel.
    final w = math.min(math.max(even(sensor.width * width), 32), width - left) & ~1;
    final h = math.min(math.max(even(sensor.height * height), 32), height - top) & ~1;

    final out = Uint8List(w * h * 3 ~/ 2);
    var target = 0;
    for (var y = 0; y < h; y++, target += w) {
      out.setRange(target, target + w, nv21, (top + y) * width + left);
    }
    final chroma = width * height;
    for (var y = 0; y < h ~/ 2; y++, target += w) {
      out.setRange(target, target + w, nv21, chroma + (top ~/ 2 + y) * width + left);
    }
    return CameraFrame(nv21: out, width: w, height: h, rotation: rotation);
  }

  /// Aufrechtes Graustufenbild als PNG für die Vorschau.
  Uint8List toPng() {
    final gray = img.Image(width: width, height: height, numChannels: 1);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        gray.setPixelR(x, y, nv21[y * width + x]);
      }
    }
    return img.encodePng(rotation == 0 ? gray : img.copyRotate(gray, angle: rotation), level: 1);
  }
}

/// Rechnet einen Rahmen auf dem Bildschirm in den Ausschnitt des Kamerabildes
/// um. Die Vorschau füllt [view] wie `BoxFit.cover`, das Bild ragt also über.
Rect frameAreaFor({required Rect window, required Size view, required Size image}) {
  final scale = math.max(view.width / image.width, view.height / image.height);
  final shown = image * scale;
  final offset = Offset((shown.width - view.width) / 2, (shown.height - view.height) / 2);
  final r = window.shift(offset);
  return Rect.fromLTRB(r.left / shown.width, r.top / shown.height, r.right / shown.width, r.bottom / shown.height);
}
