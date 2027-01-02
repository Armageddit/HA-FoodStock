import 'dart:math' as math;
import 'dart:ui';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/scan/date_parser.dart';
import 'package:foodstockmobile/scan/still_watch.dart';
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

  test('eine einzelne Zahl zählt nur, wenn sie auf gleicher Höhe links steht', () {
    final month = [word('05/2027', 300, 440)];
    for (final other in ['14.', '14', '3', 'A1']) {
      expect(date([month, [word(other, 240, 280)]]), isNull, reason: '$other links daneben');
      expect(date([[word(other, 240, 280)], month]), isNull, reason: '$other links daneben');
    }
    for (final other in ['3', 'A1', '12']) {
      expect(date([month, [word(other, 480, 510)]]), '31.5.2027', reason: '$other rechts');
      expect(date([month, [word(other, 300, 330, top: 140, bottom: 170)]]), '31.5.2027', reason: '$other darunter');
    }
    expect(date([[word('3', 240, 260)], [word('MHD', 300, 360), word('05/2027', 380, 520)]]), '31.5.2027');
    // Mit Punkt ist es ein Tag, und zwischen „MHD“ und dem Monat erst recht.
    expect(date([[word('14.', 240, 290)], [word('MHD', 300, 360), word('05.2027', 380, 520)]]), isNull);
    expect(date([[word('14', 340, 375)], [word('MHD', 260, 330), word('05.2027', 390, 530)]]), isNull);
    expect(date([[word('3', 240, 260)], [word('12.05.2027', 300, 500)]]), '12.5.2027');
  });

  test('was weit links steht, gehört nicht zum Datum', () {
    // So auf einer Teepackung: Am linken Rand ist ein Zeichen angeschnitten.
    final month = [word('11.2027', 300, 460)];
    expect(date([[word('D', 0, 20)], month]), '30.11.2027');
    expect(date([[word('4.', 0, 30)], month]), isNull, reason: 'eine lesbare Zahl könnte immer der Tag sein');
    // Näher dran könnte auch ein Strich der Tag sein.
    expect(date([[word('D', 0, 20)], [word('11.2027', 120, 280)]]), isNull);
    expect(date([[word('4.', 0, 30)], [word('11.2027', 120, 280)]]), isNull);
    expect(date([[word('14.', 240, 290)], month]), isNull);
  });

  test('hohe schmale Ziffern brauchen keinen breiteren Rand', () {
    // Die Ziffern sind 36 breit und 120 hoch. Links ist Platz für fünf davon.
    expect(date([[word('11.2027', 220, 454, top: 40, bottom: 160)]]), '30.11.2027');
    expect(date([[word('11.2027', 120, 354, top: 40, bottom: 160)]]), isNull);
    // Auch oben und unten ist weniger Platz nötig als bei breiten Ziffern.
    expect(date([[word('11.2027', 220, 454, top: 14, bottom: 160)]]), '30.11.2027');
    expect(date([[word('11.2027', 220, 454, top: 8, bottom: 160)]]), isNull);
    expect(date([[word('11.2027', 180, 560, top: 14, bottom: 160)]]), isNull);
    // Ein kurzes Stück sagt nichts über die Breite der Ziffern.
    expect(date([[word('1.27', 200, 260, top: 40, bottom: 160)]]), isNull);
  });

  group('nebeneinander stehende Spalten', () {
    // Der Eierkarton des Eigentümers, in der Reihenfolge von ML Kit
    final eggs = [
      [word('mindestens', 380, 490, top: 10, bottom: 35)],
      [word('hatbar', 380, 450, top: 38, bottom: 62), word('bis:', 455, 490, top: 38, bottom: 62)],
      [word('M', 620, 650, top: 70, bottom: 120)],
      [word('Gew.kl.', 530, 600, top: 90, bottom: 120)],
      [word('13.01', 375, 490, top: 66, bottom: 108)],
      [word('DE-140003', 385, 485, top: 112, bottom: 135)],
    ];
    test('das Datum steht unter seinem Schlüsselwort', () {
      expect(joinWords(eggs, image).split('\n').skip(1).take(3), ['hatbar bis:', '13.01', 'DE-140003']);
      expect(date(eggs), '13.1.2027');
      expect(date([eggs[4], eggs[2], eggs[3], eggs[0], eggs[1]]), '13.1.2027');
    });

    test('ein Wort links daneben geht vor', () {
      // Das Datum steht auch unter „Mindestens haltbar bis“, gehört aber zu „Herst.“
      final text = joinWords([
        [word('Mindestens', 100, 280, top: 20, bottom: 50), word('haltbar', 290, 410, top: 20, bottom: 50), word('bis', 420, 470, top: 20, bottom: 50)],
        [word('Herst.', 100, 180, top: 60, bottom: 90)],
        [word('20.12.2026', 300, 500, top: 60, bottom: 90)],
      ], image);
      expect(text, 'Mindestens haltbar bis\nHerst.\n20.12.2026');
      expect(parseBestBefore(text, now: now), isNull);
    });

    test('Herstelldatum und MHD in zwei Spalten bleiben auseinander', () {
      final made = [word('Hergestellt', 60, 200, top: 20, bottom: 50), word('am', 210, 240, top: 20, bottom: 50)];
      final best = [word('Haltbar', 400, 490, top: 20, bottom: 50), word('bis', 500, 540, top: 20, bottom: 50)];
      final old = [word('20.12.2026', 60, 240, top: 60, bottom: 90)], day = [word('20.06.2027', 400, 580, top: 60, bottom: 90)];
      for (final lines in [[made, best, old, day], [made, old, best, day], [best, made, day, old], [day, old, best, made]]) {
        expect(date(lines), '20.6.2027', reason: joinWords(lines, image));
      }
      expect(date([made, best, old]), isNull);
    });
  });

  test('hochkant abgeschnittene Daten werden gemeldet', () {
    final cut = [word('02.2027', 330, 350, top: 5, bottom: 190)], upright = [word('14.02.2027', 0, 200)];
    expect(joinWords([cut], image, turns: [1]), contains(sidewaysMark));
    expect(joinWords([cut], image, turns: [3]), contains(sidewaysMark));
    expect(joinWords([cut], image, turns: [2]), isNot(contains(sidewaysMark)));
    // Steht daneben ein aufrechtes Datum, hilft Drehen nicht.
    expect(joinWords([cut, upright], image, turns: [1, 0]), isNot(contains(sidewaysMark)));
    expect(joinWords([[word('Zutaten', 330, 350, top: 5, bottom: 190)]], image, turns: [1]),
        isNot(contains(sidewaysMark)));
    expect(joinWords([[word('27', 330, 350, top: 80, bottom: 110)]], image, turns: [1]), isNot(contains(sidewaysMark)));
  });

  /// Lage im Bild, wenn die Schrift aus [box] um [turn] Vierteldrehungen gedreht
  /// aufgedruckt ist. [size] ist das Bild, aus Sicht der Schrift aufrecht.
  Rect turned(Rect box, Size size, int turn) => switch (turn) {
        1 => Rect.fromLTRB(size.height - box.bottom, box.left, size.height - box.top, box.right),
        2 => Rect.fromLTRB(size.width - box.right, size.height - box.bottom, size.width - box.left, size.height - box.top),
        3 => Rect.fromLTRB(box.top, size.width - box.right, box.bottom, size.width - box.left),
        _ => box,
      };

  test('Schriftrichtung in Vierteldrehungen, schräge Schrift ist keine', () {
    expect(quarterTurns(const Offset(100, 10)), 0);
    expect(quarterTurns(const Offset(-10, 100)), 1);
    expect(quarterTurns(const Offset(-100, 10)), 2);
    expect(quarterTurns(const Offset(-100, -10)), 2);
    expect(quarterTurns(const Offset(10, -100)), 3);
    expect(quarterTurns(const Offset(100, 60)), isNull);
    expect(quarterTurns(const Offset(-100, -100)), isNull);
    expect(quarterTurns(Offset.zero), 0, reason: 'ein einzelnes Zeichen');
  });

  test('gedrehte Packung: der Schutzrahmen folgt der Schrift', () {
    String? read(String text, Rect box, int? turn) {
      final reading = parseBestBefore(joinWords([[(text: text, box: box)]], image, turns: [turn]), now: now);
      return reading == null ? null : '${reading.date.day}.${reading.date.month}.${reading.date.year}';
    }

    // Kopfüber beginnt das Datum rechts, dort fehlt die 1 von 14.
    expect(read('4.02.2027', const Rect.fromLTRB(482, 80, 662, 120), 2), isNull);
    expect(read('02.2027', const Rect.fromLTRB(480, 80, 640, 120), 2), isNull);
    expect(read('4.02.2027', const Rect.fromLTRB(260, 80, 440, 120), 2), '4.2.2027');
    // Nach unten laufende Schrift beginnt oben, nach oben laufende unten.
    expect(read('4.02.2027', const Rect.fromLTRB(330, 20, 350, 120), 1), isNull);
    expect(read('4.02.2027', const Rect.fromLTRB(330, 60, 350, 160), 1), '4.2.2027');
    expect(read('4.02.2027', const Rect.fromLTRB(330, 80, 350, 180), 3), isNull);
    expect(read('4.02.2027', const Rect.fromLTRB(330, 40, 350, 140), 3), '4.2.2027');
    // Bei schräger Schrift lässt sich nicht sagen, was fehlt.
    expect(read('14.02.2027', const Rect.fromLTRB(260, 40, 440, 160), null), isNull);
  });

  test('ein kopfüber stehender Text stört das aufrechte MHD nicht', () {
    final text = joinWords([
      [word('L1234', 450, 550, top: 20, bottom: 50)],
      [word('MHD', 150, 210), word('14.02.2027', 230, 430)],
    ], image, turns: [2, 0]);
    expect(parseBestBefore(text, now: now)?.date, DateTime(2027, 2, 14));
  });

  // Ein Zeichen nach dem anderen kommt ins Bild, auch bei gedrehter Packung.
  for (final (print, expected) in [
    ('04.02.2027', DateTime(2027, 2, 4)),
    ('14.02.2027', DateTime(2027, 2, 14)),
    ('31.12.27', DateTime(2027, 12, 31)),
    ('04. 02. 2027', DateTime(2027, 2, 4)),
    ('02 11 2028', DateTime(2028, 11, 2)),
    ('28.05.2028', DateTime(2028, 5, 28)),
    ('2028-02-27', DateTime(2028, 2, 27)),
    ('14 FEB 2027', DateTime(2027, 2, 14)),
  ]) {
    for (final (toRight, turn) in [for (var turn = 0; turn < 4; turn++) ...[(true, turn), (false, turn)]]) {
      test('Schwenk über $print ${toRight ? 'von links' : 'von rechts'}, $turn Vierteldrehungen: nie ein falsches Datum', () {
        // Quer zum schmalen Ausschnitt passt nur kleinere Schrift.
        final size = turn.isOdd ? image.flipped : image;
        final w = turn.isOdd ? 10.0 : 20.0;
        final vote = DateVote();
        DateReading? result;
        var time = now;
        final start = toRight ? -15 * w : size.width + 2.5 * w;
        for (var step = 0; step < 260 && result == null; step++) {
          final x = start + (toRight ? w : -w) / 5 * step;
          final words = <Word>[];
          for (final m in RegExp(r'\S+').allMatches(print)) {
            // Nur Zeichen, die mindestens zur Hälfte im Bild sind, sind lesbar.
            final seen = [
              for (var i = m.start; i < m.end; i++)
                if (x + i * w + w / 2 > 0 && x + i * w + w / 2 < size.width) i,
            ];
            if (seen.isEmpty) continue;
            final box = Rect.fromLTRB(math.max(0, x + seen.first * w), 80, math.min(size.width, x + seen.last * w + w), 80 + w * 1.75);
            words.add((text: print.substring(seen.first, seen.last + 1), box: turned(box, size, turn)));
          }
          time = time.add(const Duration(milliseconds: 45));
          withClock(Clock.fixed(time), () {
            final text = joinWords([if (words.isNotEmpty) words], image, turns: [if (words.isNotEmpty) turn]);
            result = vote.add(parseBestBefore(text, now: now));
          });
        }
        expect(result?.date, expected);
        expect(result?.monthOnly, isFalse);
      });
    }
  }

  // Das Herstelldatum darf nicht zählen, solange das MHD noch nicht im Bild ist,
  // auch nicht bei heute hergestellter Ware.
  for (final (print, expected) in [
    ('Abgefüllt 12.10.26\nMHD 12.10.27', DateTime(2027, 10, 12)),
    ('Verpackt am 31.12.26\nMHD 04.01.27', DateTime(2027, 1, 4)),
    ('PROD 12/2026\nEXP 12/2027', DateTime(2027, 12, 31)),
    ('PROD/EXP: 19.08.26 / 19.08.27', DateTime(2027, 8, 19)),
    ('12.10.26 12.10.27', DateTime(2027, 10, 12)),
    ('Haltbar bis\n12.10.26\ntrocken lagern', DateTime(2026, 10, 12)),
  ]) {
    for (final (name, dx, dy) in [('von links', 3.0, 0.0), ('von rechts', -3.0, 0.0), ('von oben', 0.0, 3.0), ('von unten', 0.0, -3.0)]) {
      test('Schwenk $name über ${print.replaceAll('\n', ' / ')}', () {
        const w = 14.0, h = 24.0;
        final rows = print.split('\n');
        final width = rows.map((row) => row.length).reduce(math.max) * w;
        final vote = DateVote(), watch = StillWatch();
        DateReading? result;
        var time = now;
        for (var step = -200; step <= 200 && result == null; step++) {
          final left = (image.width - width) / 2 + step * dx, top = (image.height - rows.length * h * 1.5) / 2 + step * dy;
          final lines = <List<Word>>[];
          for (final (r, row) in rows.indexed) {
            final y = top + r * h * 1.5;
            if (y + h / 2 < 0 || y + h / 2 > image.height) continue;
            final words = <Word>[];
            for (final m in RegExp(r'\S+').allMatches(row)) {
              final seen = [
                for (var i = m.start; i < m.end; i++)
                  if (left + i * w + w / 2 > 0 && left + i * w + w / 2 < image.width) i,
              ];
              if (seen.isEmpty) continue;
              words.add(word(row.substring(seen.first, seen.last + 1), math.max(0, left + seen.first * w),
                  math.min(image.width, left + seen.last * w + w),
                  top: math.max(0, y), bottom: math.min(image.height, y + h)));
            }
            if (words.isNotEmpty) lines.add(words);
          }
          time = time.add(const Duration(milliseconds: 45));
          final spots = [
            for (final line in lines)
              for (final e in line) (text: e.text, at: e.box.center / image.longestSide),
          ];
          withClock(Clock.fixed(time), () {
            result = vote.add(parseBestBefore(joinWords(lines, image), now: now), still: watch.add(spots));
          });
        }
        expect(result?.date, expected);
      });
    }
  }
}
