import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:foodstockmobile/scan/camera_frame.dart';

/// Wie ein Aufdruck auf der Packung aussieht.
class PrintStyle {
  final double size, angle, blur;
  final Color ink, paper;
  final double noise;
  final String? font;
  const PrintStyle({
    this.size = 40,
    this.angle = 0,
    this.blur = 0,
    this.ink = Colors.black,
    this.paper = Colors.white,
    this.noise = 6,
    this.font,
  });
}

/// Zeichnet ein aufrechtes 720x1280-Bild und liefert es so, wie der Sensor es
/// schickt: um 90 Grad gedreht und als NV21.
Future<CameraFrame> syntheticFrame(void Function(Canvas) draw, [PrintStyle style = const PrintStyle()]) async {
  const w = 720, h = 1280;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..drawColor(style.paper, BlendMode.src);
  if (style.blur > 0) {
    canvas.saveLayer(null, Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: style.blur, sigmaY: style.blur));
  }
  canvas
    ..translate(w / 2, h / 2)
    ..rotate(style.angle * math.pi / 180);
  draw(canvas);
  if (style.blur > 0) canvas.restore();
  final image = await recorder.endRecording().toImage(w, h);
  final rgba = (await image.toByteData())!.buffer.asUint8List();
  image.dispose();

  final random = math.Random(1);
  final nv21 = Uint8List(w * h * 3 ~/ 2)..fillRange(w * h, w * h * 3 ~/ 2, 128);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      final luma = 0.3 * rgba[i] + 0.59 * rgba[i + 1] + 0.11 * rgba[i + 2];
      final noisy = luma + (random.nextDouble() - 0.5) * 2 * style.noise;
      // Aufrecht (x, y) liegt im Sensorbild bei (y, w - 1 - x).
      nv21[(w - 1 - x) * h + y] = noisy.clamp(0, 255).round();
    }
  }
  return CameraFrame(nv21: nv21, width: h, height: w, rotation: 90);
}

/// [shift] schiebt den Aufdruck zur Seite, auch aus dem Bild hinaus.
Future<CameraFrame> textFrame(String text, [PrintStyle style = const PrintStyle(), double shift = 0]) =>
    syntheticFrame((canvas) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(fontSize: style.size, color: style.ink, fontFamily: style.font, height: 1.2),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, Offset(shift - painter.width / 2, -painter.height / 2));
    }, style);

// Zeichen aus 5 mal 7 Punkten, wie Tintendrucker sie auf Dosen und Kartons setzen.
const _dots = {
  '0': '01110 10001 10001 10001 10001 10001 01110', '1': '00100 01100 00100 00100 00100 00100 01110', //
  '2': '01110 10001 00001 00110 01000 10000 11111', '3': '01110 10001 00001 00110 00001 10001 01110', //
  '4': '00010 00110 01010 10010 11111 00010 00010', '5': '11111 10000 11110 00001 00001 10001 01110', //
  '6': '00110 01000 10000 11110 10001 10001 01110', '7': '11111 00001 00010 00100 01000 01000 01000', //
  '8': '01110 10001 10001 01110 10001 10001 01110', '9': '01110 10001 10001 01111 00001 00010 01100', //
  '.': '0 0 0 0 0 0 1', ':': '0 0 1 0 1 0 0', '/': '00001 00001 00010 00100 01000 10000 10000', //
  ' ': '000 000 000 000 000 000 000', 'L': '10000 10000 10000 10000 10000 10000 11111', //
  'K': '10001 10010 10100 11000 10100 10010 10001', 'R': '11110 10001 10001 11110 10100 10010 10001', //
};

/// Punktschrift. [pitch] ist der Abstand der Punkte nebeneinander und
/// übereinander, [lineGap] der Abstand der Zeilen in Punkten.
Future<CameraFrame> dotFrame(String text, {required Offset pitch, double lineGap = 3, double shift = 0, //
        PrintStyle style = const PrintStyle(ink: Color(0xFF303030), paper: Color(0xFFB0B0A0), blur: 0.8)}) =>
    syntheticFrame((canvas) {
      final lines = [for (final line in text.split('\n')) [for (final c in line.split('')) _dots[c]!.split(' ')]];
      int width(List<List<String>> line) => line.fold(0, (sum, c) => sum + c.first.length + 1);
      final left = -lines.map(width).reduce(math.max) * pitch.dx / 2 + shift;
      final top = -lines.length * (7 + lineGap) * pitch.dy / 2;
      for (final (row, line) in lines.indexed) {
        var x = left;
        for (final char in line) {
          for (final (j, bits) in char.indexed) {
            for (var i = 0; i < bits.length; i++) {
              if (bits[i] == '0') continue;
              canvas.drawCircle(Offset(x + i * pitch.dx, top + (row * (7 + lineGap) + j) * pitch.dy), pitch.dx * 0.5,
                  Paint()..color = style.ink);
            }
          }
          x += (char.first.length + 1) * pitch.dx;
        }
      }
    }, style);

/// Zeichnet einen EAN-13- oder EAN-8-Code. [module] ist die Breite des
/// schmalsten Strichs in Pixeln.
Future<CameraFrame> barcodeFrame(String code, {double module = 4, PrintStyle style = const PrintStyle()}) =>
    barcodesFrame({Offset.zero: code}, module: module, style: style);

/// Wie [barcodeFrame], mit mehreren Codes. Der Schlüssel ist ihre Lage zur Bildmitte.
Future<CameraFrame> barcodesFrame(Map<Offset, String> codes, {double module = 4, PrintStyle style = const PrintStyle()}) =>
    syntheticFrame((canvas) {
      codes.forEach((offset, code) {
        final pattern = _pattern(code);
        final start = offset.dx - pattern.length * module / 2;
        for (var i = 0; i < pattern.length; i++) {
          if (pattern[i] == '1') {
            canvas.drawRect(
                Rect.fromLTWH(start + i * module, offset.dy - 70, module, 140), Paint()..color = style.ink);
          }
        }
      });
    }, style);

String _pattern(String code) {
  const l = ['0001101', '0011001', '0010011', '0111101', '0100011', '0110001', '0101111', '0111011', '0110111', '0001011'];
  const parity = ['LLLLLL', 'LLGLGG', 'LLGGLG', 'LLGGGL', 'LGLLGG', 'LGGLLG', 'LGGGLL', 'LGLGLG', 'LGLGGL', 'LGGLGL'];
  String right(int d) => l[d].split('').map((c) => c == '0' ? '1' : '0').join();
  String g(int d) => right(d).split('').reversed.join();
  final d = code.split('').map(int.parse).toList();
  final bits = StringBuffer('101');
  if (d.length == 13) {
    for (var i = 1; i <= 6; i++) {
      bits.write(parity[d[0]][i - 1] == 'L' ? l[d[i]] : g(d[i]));
    }
    bits.write('01010');
    for (var i = 7; i < 13; i++) {
      bits.write(right(d[i]));
    }
  } else {
    for (var i = 0; i < 4; i++) {
      bits.write(l[d[i]]);
    }
    bits.write('01010');
    for (var i = 4; i < 8; i++) {
      bits.write(right(d[i]));
    }
  }
  bits.write('101');
  return bits.toString();
}
