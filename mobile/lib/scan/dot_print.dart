import 'dart:math' as math;
import 'dart:typed_data';

import 'camera_frame.dart';

/// Wie ein Bild vor dem Lesen verändert wird: [blurX] und [blurY] zeichnen
/// weich (in Pixeln), [scaleX] und [scaleY] ändern die Größe. Alles gilt im
/// aufrechten Bild.
typedef DotFilter = ({double blurX, double blurY, double scaleX, double scaleY});

/// Aufdrucke aus einzelnen Punkten, wie auf Dosen und Kartons, liest ML Kit
/// kaum. Weichzeichnen macht aus den Punkten Striche. Genauso wichtig ist die
/// Form der Ziffern: Der erste Filter macht breite Punktschrift schmaler, der
/// zweite hohe flacher, der dritte streckt ein wenig. Der vierte ist für hohe
/// Schrift aus der Nähe, da liegen die Punkte weit auseinander. Ausgesucht aus
/// rund 60 Filtern, gemessen an drei echten Packungen und nachgestellter
/// Punktschrift.
const dotFilters = <DotFilter>[
  (blurX: 1.8, blurY: 1.8, scaleX: 0.7, scaleY: 1),
  (blurX: 1.5, blurY: 3.5, scaleX: 0.6, scaleY: 0.35),
  (blurX: 1, blurY: 1, scaleX: 1, scaleY: 1.4),
  (blurX: 2, blurY: 6, scaleX: 0.6, scaleY: 0.3),
];

/// Nur die Helligkeit wird verändert, Farbe braucht die Texterkennung nicht.
CameraFrame applyDotFilter(CameraFrame frame, DotFilter f) {
  final sideways = frame.rotation % 180 != 0;
  final (scaleW, blurW) = sideways ? (f.scaleY, f.blurY) : (f.scaleX, f.blurX);
  final (scaleH, blurH) = sideways ? (f.scaleX, f.blurX) : (f.scaleY, f.blurY);
  // NV21 und ML Kit verlangen gerade Maße von mindestens 32 Pixeln.
  int size(int from, double scale) => scale == 1 ? from : math.max(32, (from * scale).floor() & ~1);
  final w = size(frame.width, scaleW), h = size(frame.height, scaleH);
  var luma = frame.nv21;
  luma = _resample(luma, from: frame.width, to: w, step: 1, lines: frame.height, line: frame.width, toStep: 1, toLine: w, //
      blur: blurW);
  luma = _resample(luma, from: frame.height, to: h, step: w, lines: w, line: 1, toStep: w, toLine: 1, blur: blurH);
  return CameraFrame(
    nv21: Uint8List(w * h * 3 ~/ 2)
      ..setRange(0, w * h, luma)
      ..fillRange(w * h, w * h * 3 ~/ 2, 128),
    width: w,
    height: h,
    rotation: frame.rotation,
    scaleX: sideways ? h / frame.height : w / frame.width,
    scaleY: sideways ? w / frame.width : h / frame.height,
  );
}

/// Zeichnet [lines] Reihen von je [from] Pixeln weich und bringt sie auf [to].
/// [step] und [line] sind die Abstände zum nächsten Pixel und zur nächsten Reihe.
Uint8List _resample(Uint8List source,
    {required int from, required int to, required int step, required int lines, required int line, //
    required int toStep, required int toLine, required double blur}) {
  final ratio = from / to;
  // Verkleinern mittelt über [ratio] Pixel, das zeichnet zusätzlich weich.
  final sigma = math.sqrt(blur * blur + math.max(0, ratio * ratio - 1) / 12);
  if (from == to && sigma == 0) return source;
  final radius = (sigma * 2.5).ceil(), taps = 2 * radius + 1;
  final result = Uint8List(to * lines);
  final offsets = Int32List(taps), weights = Int32List(taps);
  for (var i = 0; i < to; i++) {
    final center = (i + 0.5) * ratio - 0.5, first = center.round() - radius;
    final raw = [for (var k = 0; k < taps; k++) math.exp(-math.pow(first + k - center, 2) / (2 * sigma * sigma))];
    final sum = raw.reduce((a, b) => a + b);
    for (var k = 0; k < taps; k++) {
      offsets[k] = (first + k).clamp(0, from - 1) * step;
      weights[k] = (raw[k] / sum * 65536).round();
    }
    for (var j = 0; j < lines; j++) {
      final start = j * line;
      var value = 32768;
      for (var k = 0; k < taps; k++) {
        value += weights[k] * source[start + offsets[k]];
      }
      result[i * toStep + j * toLine] = math.min(value >> 16, 255);
    }
  }
  return result;
}
