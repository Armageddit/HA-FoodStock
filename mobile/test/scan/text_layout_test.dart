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
    final reading = parseBestBefore(joinWords(lines, image, now: now), now: now);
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
    // Die Breite wird eher zu groß geschätzt, mit 45 statt 36.
    expect(date([[word('11.2027', 195, 429, top: 40, bottom: 160)]]), isNull);
    // Ein kurzes Stück sagt nichts über die Breite der Ziffern, da zählt die Höhe.
    final label = [word('haltbar', 220, 320, top: 5, bottom: 30), word('bis:', 330, 380, top: 5, bottom: 30)];
    expect(date([label, [word('05/27', 220, 382, top: 40, bottom: 160)]]), isNull);
    expect(date([label, [word('05/27', 310, 472, top: 40, bottom: 160)]]), '31.5.2027');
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
      expect(joinWords(eggs, image), contains('\nhatbar bis:\n13.01\n'));
      expect(date(eggs), '13.1.2027');
    });

    test('nach hinten rückt kein Wert', () {
      final lines = [eggs[4], eggs[2], eggs[3], eggs[0], eggs[1]];
      expect(joinWords(lines, image), startsWith('13.01\n'));
      expect(date(lines), isNull);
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

    /// Eine Zeile aus Wörtern, um [degrees] gedreht um die Bildmitte. Die Zeichen sind 11 breit und 22 hoch.
    List<Word> line(String text, double left, double top, {double degrees = 0}) {
      final angle = degrees * math.pi / 180, middle = image.center(Offset.zero);
      Rect turned(Rect box) {
        final corners = [
          for (final c in [box.topLeft, box.topRight, box.bottomLeft, box.bottomRight])
            middle + Offset.fromDirection((c - middle).direction + angle, (c - middle).distance),
        ];
        return corners.map((c) => c & Size.zero).reduce((a, b) => a.expandToInclude(b));
      }

      return [
        for (final m in RegExp(r'\S+').allMatches(text))
          (text: m[0]!, box: turned(Rect.fromLTRB(left + m.start * 11, top, left + m.end * 11, top + 22))),
      ];
    }

    /// Alle Zeilen in der Reihenfolge von ML Kit, die nichts verschieben darf
    void unchanged(List<List<Word>> lines, {String? reason}) =>
        expect(joinWords(lines, image).split('\n'), [for (final l in lines) l.map((w) => w.text).join(' ')], reason: reason);

    test('steht rechts neben dem Schlüsselwort ein Datum, rückt nichts dazwischen', () {
      final label = line('Mindestens haltbar bis:', 100, 50), day = line('20.06.2027', 400, 50);
      for (final below in ['10.31', '05/28', 'DE-140003', 'Gew.kl. M', '20.12.2026', '08.03.2027', 'L 1234 10:31']) {
        final lines = [label, day, line(below, 100, 80), line('trocken lagern', 100, 110)];
        unchanged(lines, reason: below);
        expect(date(lines), '20.6.2027', reason: below);
        unchanged([line('Gewichtsklasse', 390, 20), ...lines], reason: '$below, und über dem Datum steht auch etwas');
      }
    });

    test('auch ein Stempel, der höher oder tiefer sitzt als der Vordruck, behält sein Schlüsselwort', () {
      for (final label in ['haltbar bis:', 'Mindestens haltbar bis:']) {
        for (var off = -20.0; off <= 20; off += 2) {
          for (final below in ['10.31', '05/28', '08.03.2027', '20.12.2026']) {
            final lines = [
              line(label, 100, 50), line('20.06.2027', 100 + (label.length + 4) * 11, 50 + off), line(below, 100, 80), //
            ];
            expect(date(lines), '20.6.2027', reason: '$label, $off tiefer, darunter $below: ${joinWords(lines, image)}');
          }
        }
      }
    });

    test('steht unter einem Datum ohne Jahr eine Zahl, rückt nichts: Sie könnte das Jahr sein', () {
      for (final year in ['28', '2028']) {
        final lines = [
          line('mindestens haltbar bis:', 100, 50), line('Gew.kl. M', 420, 60), line('13.01.', 100, 80), //
          line('DE-140003', 420, 90), line(year, 100, 110),
        ];
        unchanged(lines, reason: year);
        expect(date(lines), isNull, reason: joinWords(lines, image));
      }
    });

    test('ergibt das Ordnen ein anderes Datum, zählt keins', () {
      // Die Uhrzeit steht über „Best before“ und das Datum rechts oben davon.
      final lines = [
        line('Best before', 100, 60), line('20.06.2027', 300, 20), line('05/28', 100, 90), //
      ];
      expect(parseBestBefore(lines.map((l) => l.map((w) => w.text).join(' ')).join('\n'), now: now)?.date, DateTime(2027, 6, 20));
      expect(joinWords(lines, image, now: now), '$unclearMark\nBest before\n20.06.2027\n05/28');
      expect(date(lines), isNull);
    });

    test('zwei Spalten machen aus einem richtigen Datum kein falsches', () {
      for (final (best, right) in [
        ('04.02.2027', '4.2.2027'), ('20 JUN 2027', '20.6.2027'), ('20062027', '20.6.2027'), //
        ('20 DEC 2026', '20.12.2026'), ('20122026', '20.12.2026'), // schon abgelaufen
      ]) {
        for (final (name, lines) in [
          // Nur die untere Zeile der Beschriftung steht direkt über dem Datum. Ein abgelaufenes
          // „20122026“ hält der Parser auch gleich hinter dem Schlüsselwort nicht für ein Datum.
          if (best != '20122026') (
            'zweizeilige Beschriftung',
            [
              line('Mindestens haltbar', 200, 40), line('Verpackt am:', 40, 70), line('bis Ende:', 200, 70), //
              line('EUR/kg', 450, 70), line('20.12.2026', 50, 100), line(best, 210, 100), line('12.30', 455, 100),
            ]
          ),
          (
            'zwei Daten in der Zukunft',
            [line('Einsendeschluss:', 40, 50), line('haltbar bis:', 320, 50), line('31.12.2027', 50, 80), line(best, 330, 80)]
          ),
          // Ohne Trennzeichen und ohne Schlüsselwort davor ist es nicht als Datum zu erkennen.
          if (!best.startsWith(RegExp(r'\d{8}'))) (
            'Datum über dem Vordruck',
            [line(best, 70, 40), line('Best before', 70, 70), line('Zutaten', 330, 70), line('08.30', 72, 100)]
          ),
        ]) {
          expect(date(lines), anyOf(isNull, right), reason: '$name, $best: ${joinWords(lines, image, now: now)}');
        }
      }
    });

    test('ist eine Zuordnung unklar, bleibt alles, wie es ist', () {
      unchanged([
        line('haltbar bis', 100, 20), line('Gewichtsklasse', 400, 20), line('20.06.2027', 100, 50), //
        line('Charge', 100, 100), line('08.30', 300, 100), line('10.31', 100, 130),
      ]);
    });

    test('eine einzelne Zahl weit links gehört auch bei leichter Neigung nicht zum Datum', () {
      for (final degrees in [-4.0, 0.0, 4.0]) {
        final lines = [line('28', 60, 80, degrees: degrees), line('EXP 06/27', 400, 80, degrees: degrees)];
        expect(joinWords(lines, image), degrees == 0 ? contains('…') : '28\nEXP 06/27', reason: '$degrees Grad');
      }
    });

    test('könnte eine Zahl darunter der Tag sein, springt das Datum nicht auf eine Uhrzeit um', () {
      // Lauter einzelne Wörter: Wie schräg die Packung liegt, ist nicht zu sehen.
      final lines = [line('MHD', 60, 40), line('06.2027', 220, 65), line('12.30', 70, 125), line('28', 180, 92)];
      expect(joinWords(lines, image, now: now), '$unclearMark\nMHD\n06.2027\n12.30\n28');
      expect(date(lines), isNull);
    });

    test('untereinander stehende Reihen bleiben zusammen', () {
      List<List<Word>> rows(List<(String, String)> rows) => [
            for (final (i, (left, right)) in rows.indexed) ...[line(left, 100, 40 + i * 30), line(right, 380, 40 + i * 30)],
          ];
      for (final (lines, expected) in [
        (rows([('haltbar bis:', '25.01'), ('kühlen ab:', '15.01')]), '25.1.2027'),
        (rows([('kühlen ab:', '15.01'), ('haltbar bis:', '25.01')]), '25.1.2027'),
        (rows([('gelegt am:', '28.12'), ('haltbar bis:', '25.01')]), '25.1.2027'),
        (rows([('Haltbar bis:', '20.06.2027'), ('Einsendeschluss:', '31.12.2027'), ('Inhalt:', '500 g')]), '20.6.2027'),
      ]) {
        unchanged(lines);
        expect(date(lines), expected, reason: joinWords(lines, image));
      }
    });

    test('stehen zwei Werte unter dem Schlüsselwort, bleibt die Reihenfolge', () {
      final label = line('Mindestens haltbar bis Ende / Los:', 100, 50), side = line('Gewichtsklasse', 490, 70);
      unchanged([label, side, line('10.31', 100, 80), line('06.2028', 300, 80)]);
      // auch wenn der zweite ein Stück daneben steht
      unchanged([line('haltbar bis', 100, 50), side, line('10.31', 100, 80), line('06.2028', 250, 80)]);
    });

    test('was kein Datum sein kann, rückt nicht', () {
      for (final value in ['0,512 kg', 'DE-140003', '500 g']) {
        unchanged([line('verpackt am', 100, 50), line('Gewicht', 400, 50), line(value, 100, 80)], reason: value);
      }
      expect(joinWords([line('verpackt am', 100, 50), line('Gewicht', 400, 50), line('20.12.26', 100, 80)], image),
          'Gewicht\nverpackt am\n20.12.26');
    });

    test('ist eine Spalte nicht zu lesen, gilt die andere trotzdem', () {
      // Stünden beide Beschriftungen vor dem einen Datum, wäre nicht klar, welche gilt.
      final lines = [
        line('verpackt am', 100, 50), line('zu verbrauchen bis', 250, 50), line('Gewicht kg', 480, 50), //
        line('08.01.27', 280, 80),
      ];
      expect(date(lines), '8.1.2027', reason: joinWords(lines, image));
    });

    test('unter einer Nummer bleibt ein Datum, wo es ist', () {
      // So auf einer Dose: Darüber steht die Losnummer, kein Schlüsselwort.
      unchanged([line('LK 016', 100, 50), line('Inhalt', 400, 50), line('12/2027', 100, 80)]);
    });

    test('ohne erkennbare Neigung bleibt die Reihenfolge', () {
      unchanged([line('MFG', 100, 50), line('EXP', 400, 50), line('20.12.2026', 100, 80), line('20.06.2027', 400, 80)]);
    });

    test('auch ein schräg gehaltener Eierkarton ist zu lesen', () {
      for (var degrees = -15.0; degrees <= 15; degrees++) {
        final lines = [
          line('mindestens haltbar bis:', 200, 60, degrees: degrees),
          line('Gew.kl. M', 480, 70, degrees: degrees),
          line('13.01', 210, 90, degrees: degrees),
          line('DE-140003', 200, 120, degrees: degrees),
        ];
        expect(date(lines), '13.1.2027', reason: '$degrees Grad: ${joinWords(lines, image)}');
      }
    });

    for (final day in ['14', '04', '14.']) {
      test('ein Tag $day in eigener Zeile geht nie verloren, auch nicht bei schräger Haltung', () {
        // Das Handy des Eigentümers machte daraus schon einmal den 28.02.2027.
        for (var degrees = -20.0; degrees <= 20; degrees++) {
          for (final gap in [1, 2, 3, 4]) {
            final label = line('haltbar bis Ende', 250, 70, degrees: degrees);
            final single = line(day, 260, 105, degrees: degrees);
            final month = line('02.2027', 260 + (day.length + gap) * 11, 105, degrees: degrees);
            for (final lines in [[label, single, month], [label, month, single], [month, single]]) {
              expect(date(lines), isNull, reason: '$degrees Grad, Abstand $gap: ${joinWords(lines, image)}');
            }
          }
        }
      });
    }

    test('eine einzelne Zahl dazwischen verhindert das Umstellen', () {
      final label = line('haltbar bis Ende', 250, 50), month = line('02.2027', 300, 80);
      expect(joinWords([label, line('Gew.kl. M', 500, 60), month], image), 'Gew.kl. M\nhaltbar bis Ende\n02.2027');
      unchanged([label, line('14', 500, 20), month]);
      // auch wenn der Tag und der Monat unter verschiedenen Wörtern stehen
      final lines = [line('haltbar bis', 250, 50), line('Ende', 400, 50), line('14', 250, 80), line('02.2027', 400, 80)];
      expect(joinWords(lines, image), 'haltbar bis\nEnde\n14\n… 02.2027');
    });

    test('Spalten bleiben auch bei schräger Haltung auseinander', () {
      for (final (left, right, first, second) in [
        ('Hergestellt am', 'Haltbar bis', '20.12.2026', '20.06.2027'),
        ('Haltbar bis', 'Verpackt am', '20.06.2027', '20.12.2026'),
      ]) {
        for (var degrees = -15.0; degrees <= 15; degrees++) {
          final lines = [
            line(left, 180, 70, degrees: degrees),
            line(right, 400, 70, degrees: degrees),
            line(first, 180, 100, degrees: degrees),
            line(second, 400, 100, degrees: degrees),
          ];
          final fromTop = [...lines]..sort((a, b) => a.first.box.top.compareTo(b.first.box.top));
          for (final order in [lines, fromTop]) {
            final text = joinWords(order, image, now: now);
            expect(date(order), text.startsWith(unclearMark) ? isNull : '20.6.2027', reason: '$degrees Grad: $text');
          }
        }
      }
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
