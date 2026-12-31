import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/scan/date_parser.dart';
import 'package:foodstockmobile/scan/frame_recognizer.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

void main() {
  const image = Size(700, 200);
  final now = DateTime(2026, 12, 31);

  /// Eine Zeile, wie ML Kit sie meldet. [from] und [to] sind die Mitten des
  /// ersten und letzten Zeichens.
  TextLine line(String text, Offset from, Offset to, {bool symbols = true, double angle = 0}) {
    final step = text.length == 1 ? Offset.zero : (to - from) / (text.length - 1);
    Rect at(int i) => Rect.fromCenter(center: from + step * i.toDouble(), width: 20, height: 20);
    final box = at(0).expandToInclude(at(text.length - 1));
    final corners = [math.Point(from.dx.round(), from.dy.round()), math.Point(to.dx.round(), to.dy.round())];
    return TextLine(
      text: text,
      boundingBox: box,
      recognizedLanguages: const [],
      cornerPoints: corners,
      confidence: 1,
      angle: angle,
      elements: [
        TextElement(
          text: text,
          boundingBox: box,
          recognizedLanguages: const [],
          cornerPoints: corners,
          confidence: 1,
          angle: angle,
          symbols: [
            if (symbols)
              for (var i = 0; i < text.length; i++)
                TextSymbol(
                  text: text[i],
                  boundingBox: at(i),
                  recognizedLanguages: const [],
                  cornerPoints: const [],
                  confidence: 1,
                  angle: angle,
                ),
          ],
        ),
      ],
    );
  }

  DateTime? read(TextLine l) => parseBestBefore(MlKitRecognizer.joinLines([l], image), now: now)?.date;

  test('die Schriftrichtung kommt aus der Lage der Zeichen, ersatzweise aus den Ecken', () {
    for (final symbols in [true, false]) {
      // Aufrecht: links ist Platz. Kopfüber: das Datum beginnt rechts am Rand.
      expect(read(line('4.02.2027', const Offset(480, 100), const Offset(640, 100), symbols: symbols)), DateTime(2027, 2, 4));
      expect(read(line('4.02.2027', const Offset(640, 100), const Offset(480, 100), symbols: symbols)), isNull);
      expect(read(line('4.02.2027', const Offset(440, 100), const Offset(280, 100), symbols: symbols)), DateTime(2027, 2, 4));
      // Schräg über das Bild.
      expect(read(line('14.02.2027', const Offset(280, 40), const Offset(400, 160), symbols: symbols)), isNull);
    }
  });

  test('der Winkel von ML Kit zählt nicht, er bezieht sich nicht aufs aufrechte Bild', () {
    expect(read(line('14.02.2027', const Offset(280, 100), const Offset(460, 100), angle: 90)), DateTime(2027, 2, 14));
  });

  test('leere Zeilen und einzelne Zeichen stören nicht', () {
    final empty = TextLine(
      text: '', elements: const [], boundingBox: Rect.zero, recognizedLanguages: const [], //
      cornerPoints: const [], confidence: null, angle: null,
    );
    final date = line('14.02.2027', const Offset(280, 100), const Offset(460, 100));
    final text = MlKitRecognizer.joinLines([empty, line('B', const Offset(300, 40), const Offset(300, 40)), date], image);
    expect(parseBestBefore(text, now: now)?.date, DateTime(2027, 2, 14));
  });
}
