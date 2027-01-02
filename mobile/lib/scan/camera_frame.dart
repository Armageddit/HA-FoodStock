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

  /// Größe des aufrechten Bildes im Verhältnis zur Aufnahme.
  final double scaleX, scaleY;

  const CameraFrame({
    required this.nv21,
    required this.width,
    required this.height,
    required this.rotation,
    this.scaleX = 1,
    this.scaleY = 1,
  });

  /// Liest ein Foto in Graustufen, verkleinert auf höchstens [maxWidth].
  static Future<CameraFrame> fromPhoto(Uint8List bytes, {int maxWidth = 1300}) async {
    final buffer = await ImmutableBuffer.fromUint8List(bytes);
    final codec = await instantiateImageCodecWithSize(buffer,
        getTargetSize: (w, h) => TargetImageSize(width: math.min(w, maxWidth)));
    final image = (await codec.getNextFrame()).image;
    final rgba = (await image.toByteData())!.buffer.asUint8List(), row = image.width;
    final width = row & ~1, height = image.height & ~1;
    codec.dispose();
    image.dispose();
    final nv21 = Uint8List(width * height * 3 ~/ 2)..fillRange(width * height, width * height * 3 ~/ 2, 128);
    for (var y = 0, to = 0; y < height; y++) {
      for (var x = 0, from = y * row * 4; x < width; x++, from += 4) {
        nv21[to++] = (rgba[from] * 77 + rgba[from + 1] * 151 + rgba[from + 2] * 28) >> 8;
      }
    }
    return CameraFrame(nv21: nv21, width: width, height: height, rotation: 0);
  }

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
  final shown = _shown(view, image);
  return Rect.fromLTRB(
    (window.left - shown.left) / shown.width,
    (window.top - shown.top) / shown.height,
    (window.right - shown.left) / shown.width,
    (window.bottom - shown.top) / shown.height,
  );
}

/// Der umgekehrte Weg: wo in [view] zu sehen ist, was im Ausschnitt [area] des
/// Kamerabildes bei [box] liegt. [box] zählt innerhalb des Ausschnitts von 0 bis 1.
Rect viewRectFor({required Rect box, required Rect area, required Size view, required Size image}) {
  final shown = _shown(view, image);
  double x(double inArea) => shown.left + (area.left + inArea * area.width) * shown.width;
  double y(double inArea) => shown.top + (area.top + inArea * area.height) * shown.height;
  return Rect.fromLTRB(x(box.left), y(box.top), x(box.right), y(box.bottom));
}

/// Wo das ganze Kamerabild liegt, samt dem, was über [view] hinausragt.
Rect _shown(Size view, Size image) {
  final scale = math.max(view.width / image.width, view.height / image.height);
  return Rect.fromCenter(
      center: view.center(Offset.zero), width: image.width * scale, height: image.height * scale);
}
