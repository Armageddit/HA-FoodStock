import 'dart:math' as math;
import 'dart:ui';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/scan/date_parser.dart';
import 'package:foodstockmobile/scan/text_layout.dart';

void main() {
  const image = Size(700, 200);
  final now = DateTime(2026, 12, 31, 12);
  Word word(String text, double left, double right, {double top = 80, double bottom = 120}) =>
      (text: text, box: Rect.fromLTRB(left, top, right, bottom));
  String? date(List<List<Word>> lines) {
    final reading = parseBestBefore(joinWords(lines, image), now: now);
    return reading == null ? null : '${reading.date.day}.${reading.date.month}.${reading.date.year}';
  }

  test('was der Rand anschneidet, zählt nicht', () {
    expect(date([[word('02.2027', 3, 160)]]), isNull);
    expect(date([[word('4.02.2027', 0, 200)]]), isNull);
    expect(date([[word('04.02.20', 520, 700)]]), isNull);
    expect(date([[word('04.02.2027', 200, 420, top: 0, bottom: 30)]]), isNull);
    // Der Punkt vor dem Monat ist nicht erkannt, aber der Abstand ist zu klein.
    expect(date([[word('02.2027', 18, 175)]]), isNull);
    expect(date([[word('02.2027', 200, 360)]]), '28.2.2027');
    expect(date([[word('04.02.2027', 200, 420)]]), '4.2.2027');
  });

  test('ein angeschnittener Tag entwertet Monat und Jahr daneben', () {
    expect(date([[word('4.', 0, 30), word('02.', 60, 110), word('2027', 140, 230)]]), isNull);
    // auch wenn die Erkennung ihn für eine eigene Zeile hält
    expect(date([[word('4.', 0, 30)], [word('02.2027', 60, 230)]]), isNull);
    expect(date([[word('4.', 0, 30, top: 10, bottom: 50)], [word('02.2027', 160, 330)]]), '28.2.2027');
  });

  test('Schutzrahmen: neben einem kurzen Datum muss Platz für einen Tag sein', () {
    // So kam es auf dem Galaxy S9+ vor: Die 1 von 14 ist gerade aus dem Bild.
    expect(date([[word('4.02.2027', 38, 218)]]), isNull);
    expect(date([[word('4 FEB 2027', 38, 238)]]), isNull);
    expect(date([[word('2027-02-1', 470, 650)]]), isNull);
    expect(date([[word('02.2027', 80, 220)]]), isNull);
    expect(date([[word('02.2027', 100, 240)]]), '28.2.2027');
    expect(date([[word('4.02.2027', 150, 330)]]), '4.2.2027');
    // Zwei Ziffern sind vollständig, da reicht der schmale Rand.
    expect(date([[word('14.02.2027', 38, 238)]]), '14.2.2027');
    // Links neben dem Datum steht ein Wort, dort fehlt also nichts.
    expect(date([[word('MHD', 5, 65), word('02.2027', 80, 220)]]), '28.2.2027');
  });

  test('angeschnittene ganze Wörter stören nicht', () {
    expect(date([[word('haltbar', 0, 120), word('bis:', 140, 190), word('02/2027', 210, 370)]]), '28.2.2027');
    expect(date([[word('bis', 0, 40), word('04.02.2027', 60, 280), word('L1234', 600, 700)]]), '4.2.2027');
  });

  // Ein 20 Punkte breites Zeichen nach dem anderen kommt ins Bild.
  for (final (print, expected) in [
    ('04.02.2027', DateTime(2027, 2, 4)),
    ('14.02.2027', DateTime(2027, 2, 14)),
    ('31.12.27', DateTime(2027, 12, 31)),
    ('04. 02. 2027', DateTime(2027, 2, 4)),
    ('02 11 2028', DateTime(2028, 11, 2)),
  ]) {
    for (final toRight in [true, false]) {
      test('Schwenk über $print ${toRight ? 'von links' : 'von rechts'} ergibt nie ein falsches Datum', () {
        final vote = DateVote();
        DateReading? result;
        var time = now;
        final start = toRight ? -300.0 : 750.0;
        for (var step = 0; step < 260 && result == null; step++) {
          final x = start + (toRight ? 4 : -4) * step;
          final words = <Word>[];
          for (final m in RegExp(r'\S+').allMatches(print)) {
            // Nur Zeichen, die mindestens zur Hälfte im Bild sind, sind lesbar.
            final seen = [
              for (var i = m.start; i < m.end; i++)
                if (x + i * 20 + 10 > 0 && x + i * 20 + 10 < image.width) i,
            ];
            if (seen.isEmpty) continue;
            words.add(word(print.substring(seen.first, seen.last + 1), math.max(0, x + seen.first * 20),
                math.min(image.width, x + seen.last * 20 + 20), top: 80, bottom: 115));
          }
          time = time.add(const Duration(milliseconds: 45));
          withClock(Clock.fixed(time), () {
            result = vote.add(parseBestBefore(joinWords([if (words.isNotEmpty) words], image), now: now));
          });
        }
        expect(result?.date, expected);
        expect(result?.monthOnly, isFalse);
      });
    }
  }
}
