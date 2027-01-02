import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/scan/date_parser.dart';

void main() {
  final now = DateTime(2026, 12, 31);
  String? read(String text) => parseBestBefore(text, now: now)?.date.toIso8601String().substring(0, 10);

  group('gängige Aufdrucke', () {
    const cases = {
      '31.12.2027': '2027-12-31',
      '15/09/27': '2027-09-15',
      '15-09-27': '2027-09-15',
      '2027-09-15': '2027-09-15',
      '2027.09.15': '2027-09-15',
      '31 12 2027': '2027-12-31',
      '05. 03. 27': '2027-03-05',
      'MHD: 12.05.27': '2027-05-12',
      'MHD:12.05.27': '2027-05-12',
      'EXP.12.05.27': '2027-05-12',
      'MHD 120527': '2027-05-12',
      'BEST BEFORE 12052027': '2027-05-12',
      'mindestens haltbar bis:\n24.02.2027': '2027-02-24',
      '12 DEZ 2027': '2027-12-12',
      '12DEC27': '2027-12-12',
      '03 März 2028': '2028-03-03',
      '01.01.2030': '2030-01-01',
      '12.05.27 14:32': '2027-05-12',
      'L6123 12.05.27': '2027-05-12',
      '12\n052027': '2027-05-12',
      '1205 2027': '2027-05-12',
      '12\n05\n2027': '2027-05-12',
    };
    cases.forEach((text, expected) => test(text.replaceAll('\n', ' / '), () => expect(read(text), expected)));
  });

  group('nur Monat und Jahr ergibt den Monatsletzten', () {
    const cases = {
      '05/27': '2027-05-31',
      '05.2027': '2027-05-31',
      '02/2028': '2028-02-29',
      'DEZ 2027': '2027-12-31',
      'BBE OCT 27': '2027-10-31',
      'EXP.05.27': '2027-05-31',
      'BB 05/27': '2027-05-31',
      'MHD: 05.2027': '2027-05-31',
      'MHD - 05.2027': '2027-05-31',
    };
    cases.forEach((text, expected) => test(text, () {
          expect(read(text), expected);
          expect(parseBestBefore(text, now: now)!.monthOnly, isTrue);
        }));
  });

  group('typische OCR-Verwechslungen', () {
    const cases = {
      '3O.12.2O27': '2027-12-30',
      'O5.12.27': '2027-12-05',
      'l2.05.27': '2027-05-12',
      '1I.1I.27': '2027-11-11',
      '31,12,2027': '2027-12-31',
    };
    cases.forEach((text, expected) => test(text, () => expect(read(text), expected)));
  });

  group('wird abgelehnt', () {
    for (final text in [
      '', 'Zutaten: Weizenmehl', '31.02.27', '45.13.2027', '4001234567890', 'L120527', '120527', '14:32:10', //
      '12.05.1999', '12.05.2049', '250 g', '3.5 % Fett', '2,99', //
      // Vom Tag ist nur ein Rest zu sehen.
      '.02.2027', '. 02.2027', 'A.02.2027', '/02/2027', '-02-2027', '… 02.2027', '… 02/27', '… FEB 2027', '02.2027 …',
    ]) {
      test('"$text"', () => expect(read(text), isNull));
    }
  });

  group('mehrere Daten', () {
    test('MHD schlägt Herstellungsdatum', () {
      expect(read('Hergestellt 01.12.2026\nMHD 01.06.2027'), '2027-06-01');
      expect(read('MHD 01.02.2027 verpackt 05.03.2027'.replaceAll(' verpackt', '\nverpackt')), '2027-02-01');
    });
    test('ohne Schlüsselwort zählt das spätere', () {
      expect(read('01.12.2026\n01.06.2027'), '2027-06-01');
    });
  });

  group('abgelaufene Ware bekommt nie ein Datum in der Zukunft', () {
    const cases = {
      'MHD 28.06.24': '2024-06-28',
      '27.12.24': '2024-12-27',
      'MHD 28.11.25': '2025-11-28',
      '29.01.23': '2023-01-29',
      '28.11.2025': '2025-11-28',
      'MHD 06/2024': '2024-06-30',
      'MHD 28.06.24\nRezept 12.05.2027': '2024-06-28',
      // Ein altes Datum ohne Schlüsselwort verdrängt aber kein neueres.
      'Stand 12.05.2023\n12.05.27': '2027-05-12',
      '10/2023': null,
      // Kein Jahr oder ein abgeschnittenes
      '27.01. 14:35': null,
      'MHD 28.01. 14:35': null,
      '27.05.20 27': null,
      '28.05.20 …': null,
    };
    cases.forEach((text, expected) => test(text.replaceAll('\n', ' / '), () => expect(read(text), expected)));
  });

  group('Losnummern und Uhrzeiten sind kein Datum', () {
    const cases = {
      'MHD 12.05.27 L260828': '2027-05-12',
      'MHD 12.05.27 L 260831': '2027-05-12',
      'EXP 12.05.27 LOT 280131': '2027-05-12',
      'MHD 12.05.27 CH 280131': '2027-05-12',
      'MHD 12.05.27 280131': '2027-05-12',
      'MHD:\n12.05.27 L260828': '2027-05-12',
      'MHD\n130829\n12.05.27': '2027-05-12',
      'MHD 05/2027 L260828': '2027-05-31',
      'MHD L120527': null,
      'MHD LOT: 120527': null,
      'MHD Ch.-B. 120527': null,
      'LOT-Nr. 12.05.2027': null,
      // JJMMTT oder TTMMJJ? Das lässt sich nicht sagen.
      'MHD 250528': null,
      'L14 05/2027': '2027-05-31',
      'L 14 05/2027': '2027-05-31',
      '14:12 05/2027': '2027-05-31',
      '12.05.27/14:32': '2027-05-12',
      '6 x 12 05/2027': null,
      '6 x 12 MAI 2027': null,
      'L6 14\n05 2027': null,
      'Tel. 0800 12 11 27': null,
    };
    cases.forEach((text, expected) => test(text.replaceAll('\n', ' / '), () => expect(read(text), expected)));
  });

  group('eine abgetrennte oder falsch gelesene Ziffer geht nicht verloren', () {
    for (final text in [
      '1 4.02.2027', '1 2.05.27', 'MHD 1 2.05.27', '3 1.12.2027', '1 4 FEB 2027', '!4.02.2027', 'J4.02.2027', //
      'T4.02.2027', '(4.02.2027', 'MHD:A2.05.2027', 'bisI4.02.2027', '1\n4.02.2027', '1 1.2027', '2027-02-1 4',
      // Vom Tag ist etwas zu sehen, also nicht nur Monat und Jahr.
      '12:05.2027', '12;05.2027', '12.0 5.2027', '12.1 1.2027', '15.1 2.27', '14.\n02.2027', '14\n02.2027', //
      '02.2027\n14.', 'MHD 14.\n02.2027', '12.0\n5.2027', '31 FEB 2027',
    ]) {
      test(text.replaceAll('\n', ' / '), () => expect(read(text), isNull));
    }
    test('12..05.2027 ist trotzdem eindeutig', () => expect(read('12..05.2027'), '2027-05-12'));
    test('i4.02.2027 auch', () => expect(read('i4.02.2027'), '2027-02-14'));
    test('ein einstelliger Tag braucht mehr übereinstimmende Bilder', () {
      expect(parseBestBefore('MHD 4.02.2027', now: now)!.confidence, 1);
      expect(parseBestBefore('MHD 14.02.2027', now: now)!.confidence, 3);
    });
  });

  group('nur echte Monatsnamen', () {
    const cases = {
      'Mais 28%': null,
      'Mai 28 %': null,
      'Marzipan 35 %': null,
      'Margarine 27': null,
      'Aprikosen 35 g': null,
      '30 Maiskörner 28': null,
      '12.05.27\nMais 28%': '2027-05-12',
      'SEPT. 2027': '2027-09-30',
      'MRZ 27': '2027-03-31',
      '12 MRZ 27': '2027-03-12',
      '12. Januar 2028': '2028-01-12',
      '3 March 2028': '2028-03-03',
    };
    cases.forEach((text, expected) => test(text.replaceAll('\n', ' / '), () => expect(read(text), expected)));
  });

  group('Herstellung und Verpackung sind kein MHD', () {
    const cases = {
      'Abgepackt am 20.12.2026': null,
      'Hergestellt 20.12.2026': null,
      'Hergestellt am:\n20.12.2026': null,
      'Herstellungsdatum\n20.12.2026': null,
      'Eingefroren am 20.12.2026': null,
      'PROD 01.12.2026 MHD 01.06.27': '2027-06-01',
      'verpackt am 20.12.2026 zu verbrauchen bis 03.01.2027': '2027-01-03',
      'Hergestellt am   Haltbar bis\n20.12.2026   20.06.2027': '2027-06-20',
      'Hergestellt am\nHaltbar bis\n20.12.2026\n20.06.2027': '2027-06-20',
      // Das steht oft über dem MHD und nennt kein Datum.
      'Tiefgefroren\n12.05.2027': '2027-05-12',
      'In Deutschland hergestellt\n12.05.2027': '2027-05-12',
      'Unter Schutzatmosphäre verpackt\n12.05.2027': '2027-05-12',
      'Hersteller: Müller GmbH\n12.05.2027': '2027-05-12',
    };
    cases.forEach((text, expected) => test(text.replaceAll('\n', ' / '), () => expect(read(text), expected)));
  });

  group('Preise, Uhrzeiten und Mengen', () {
    for (final text in ['7.30 Uhr', '1.29 EUR', 'Mo-Fr 08.30 - 17.00 Uhr', 'bis 12.30 Uhr', 'Fett 1,2 30 g']) {
      test(text, () => expect(read(text), isNull));
    }
  });

  test('auch sinnloser Text ist schnell gelesen', () {
    for (final word in ['DATUM', 'KEITSDATUM', 'HEIDSDATUM', 'ENDEENDE', 'BISENDATE', 'ABLAUFDATUM', 'HALTBAR', '. ', '/ ', '1 ', '… ']) {
      final watch = Stopwatch()..start();
      parseBestBefore('MHD ${word * 40}! 08 2027', now: now);
      expect(watch.elapsedMilliseconds, lessThan(1000), reason: word);
    }
  });

  test('DateVote verlangt übereinstimmende Lesungen', () {
    final vote = DateVote();
    final good = DateReading(DateTime(2027, 5, 12), confidence: 2);
    final wrong = DateReading(DateTime(2027, 5, 17), confidence: 2);
    expect(vote.add(good), isNull);
    expect(vote.add(wrong), isNull);
    expect(vote.add(good), isNull);
    expect(vote.add(null), isNull);
    expect(vote.add(good), isNull, reason: 'der Widerspruch zählt dagegen');
    expect(vote.add(good), isNull, reason: 'und zwar doppelt');
    expect(vote.add(good), good);
  });

  test('nur Monat und Jahr müssen eine Weile ohne Tag lesbar sein', () {
    final month = DateReading(DateTime(2027, 2, 28), monthOnly: true, confidence: 3);
    final day = DateReading(DateTime(2027, 2, 4), confidence: 3);
    DateReading? feed(DateVote vote, List<(int, DateReading?)> readings, {Duration still = const Duration(days: 1)}) {
      for (final (i, (ms, reading)) in readings.indexed) {
        final result = withClock(Clock.fixed(now.add(Duration(milliseconds: ms))), () => vote.add(reading, still: still));
        if (result == null) continue;
        expect(i, readings.length - 1, reason: 'zu früh bei $ms ms');
        return result;
      }
      return null;
    }

    expect(feed(DateVote(), [for (var t = 0; t <= 400; t += 50) (t, month)]), month);
    // Der Tag taucht kurz vor Schluss auf und gewinnt.
    expect(feed(DateVote(), [for (var t = 0; t <= 350; t += 50) (t, month), (380, day), (420, day)]), day);
    // Einmal gesehen, setzt der Tag die Wartezeit zurück.
    expect(feed(DateVote(), [for (var t = 0; t <= 350; t += 50) (t, month), (380, day), (420, month), (460, month)]), isNull);
    // Zwei kurze Blicke mit Pause dazwischen zählen nicht zusammen.
    const glances = [0, 50, 700, 750], slow = [0, 600, 1200];
    expect(feed(DateVote(), [for (final t in glances) (t, month)], still: Duration.zero), isNull);
    const unread = [(200, null), (400, null), (600, null), (800, null), (900, null)];
    expect(feed(DateVote(), [(0, month), (50, month), ...unread, (1000, month), (1050, month)]), isNull);
    // Steht das Bild ruhig, liest vielleicht nur jeder vierte Filter das Datum.
    expect(feed(DateVote(), [for (final t in slow) (t, month.limited(2))]), month.limited(2));
    // Auf einem langsamen Handy dauert ein Umlauf über eine Sekunde. Liest nur ein Filter den
    // Monat, kann der Tag ebenso gut fehlen: lieber nichts.
    List<(int, DateReading?)> everyFifth(int count) =>
        [for (var i = 0; i < count; i++) (i * 220, i % 5 == 0 ? month.limited(2) : null)];
    expect(feed(DateVote(), everyFifth(40)), isNull);
  });

  test('ein Tag in einem der letzten Bilder zählt gegen „nur Monat“', () {
    final month = DateReading(DateTime(2027, 2, 28), monthOnly: true, confidence: 2);
    final day = DateReading(DateTime(2027, 2, 14), confidence: 2), other = DateReading(DateTime(2027, 3, 14), confidence: 2);
    // Ein Filter liest den Tag, die anderen übersehen ihn. 200 ms je Bild
    DateReading? feed(DateReading seldom) {
      final vote = DateVote();
      for (var i = 0; i < 40; i++) {
        final time = now.add(Duration(milliseconds: i * 200));
        final result = withClock(Clock.fixed(time), () => vote.add(i % 5 == 1 ? seldom : month));
        if (result != null) return result;
      }
      return null;
    }

    expect(feed(day), day);
    expect(feed(other), month, reason: 'ein Tag in einem anderen Monat sagt dazu nichts');
  });

  test('was das Herstelldatum sein könnte, zählt erst bei ruhigem Bild', () {
    DateReading old(MaybeMade maybeMade) => DateReading(DateTime(2026, 10, 12), confidence: 3, maybeMade: maybeMade);
    final best = DateReading(DateTime(2027, 5, 12), confidence: 3);
    // Zehn Bilder pro Sekunde. [stillFrom]: seit wann das Bild ruhig steht
    int? firstAt(DateReading reading, {int stillFrom = 0, Map<int, DateReading?> instead = const {}}) {
      final vote = DateVote();
      for (var ms = 0; ms <= 4000; ms += 100) {
        final still = Duration(milliseconds: math.max(0, ms - stillFrom));
        final result = withClock(Clock.fixed(now.add(Duration(milliseconds: ms))),
            () => vote.add(instead.containsKey(ms) ? instead[ms] : reading, still: still));
        if (result != null) return ms;
      }
      return null;
    }

    expect(firstAt(old(MaybeMade.no)), 100);
    expect(firstAt(old(MaybeMade.unlikely)), 500);
    expect(firstAt(old(MaybeMade.likely)), 1500);
    expect(firstAt(old(MaybeMade.likely), stillFrom: 2000), 3500);
    expect(firstAt(old(MaybeMade.likely), stillFrom: 5000), isNull, reason: 'Das Bild bewegt sich noch.');
    expect(firstAt(old(MaybeMade.likely), instead: {600: null}), 1500, reason: 'ein unlesbares Bild');
    expect(firstAt(old(MaybeMade.likely), instead: {for (var ms = 300; ms < 1200; ms += 100) ms: null}), 1500,
        reason: 'länger unlesbar, aber das Bild steht ruhig');
    expect(firstAt(old(MaybeMade.likely), instead: {600: best}), 2200, reason: 'ein anderes Datum');
    expect(firstAt(old(MaybeMade.likely), instead: {600: best, 700: best}), 700);
  });

  test('was unvollständig sein könnte, zählt erst bei ruhigem Bild', () {
    final reading = parseBestBefore('L4 05.2027', now: now)!; // könnte auch die 14 sein
    expect((reading.date, reading.maybeDay, reading.confidence), (DateTime(2027, 5, 31), true, 1));
    int? firstAt(DateReading reading, {int stillFrom = 0}) {
      final vote = DateVote();
      for (var ms = 0; ms <= 4000; ms += 100) {
        final still = Duration(milliseconds: math.max(0, ms - stillFrom));
        final time = now.add(Duration(milliseconds: ms));
        if (withClock(Clock.fixed(time), () => vote.add(reading, still: still)) != null) return ms;
      }
      return null;
    }

    expect(firstAt(reading), 1500);
    expect(firstAt(reading, stillFrom: 1000), 2500);
    expect(firstAt(parseBestBefore('MHD 13.01.', now: now)!), 1500);
    expect(firstAt(parseBestBefore('112027', now: now)!), 400, reason: 'ergänzt, aber vollständig');
  });

  test('DateVote gibt eindeutige Daten nach zwei Bildern frei', () {
    final vote = DateVote();
    final sure = DateReading(DateTime(2027, 5, 12), confidence: 3);
    expect(vote.add(sure), isNull);
    expect(vote.add(sure), sure);
  });

  group('DateVote bei Widerspruch', () {
    // R ist das richtige Datum, W und V sind falsch gelesen. Ein Muster ist ein Umlauf:
    // erst das Bild ohne Filter, dann eines je Filter, der Punkt heißt nichts gelesen.
    final dates = {
      'R': DateReading(DateTime(2027, 6, 20), confidence: 3),
      'W': DateReading(DateTime(2027, 5, 20), confidence: 3),
      'V': DateReading(DateTime(2028, 6, 20), confidence: 3),
      'M': DateReading(DateTime(2027, 6, 30), monthOnly: true, confidence: 3),
    };
    final wrong = dates['W']!;

    /// Was nach höchstens [images] Bildern gilt, und nach wie vielen.
    (String, int)? feed(String pattern, {String first = '', int images = 200}) {
      final vote = DateVote();
      for (var i = 0; i < images; i++) {
        final sign = i < first.length ? first[i] : pattern[i % pattern.length];
        final reading = dates[sign]?.limited(i % 5 == 0 ? 3 : 2); // U ist ein unklares Bild
        if (vote.add(reading, unclear: sign == 'U') != null) return (sign, i + 1);
      }
      return null;
    }

    test('nach einem unklaren Bild zählt bis zum Neubeginn kein Datum', () {
      // ML Kit liefert die Zeilen nicht in jedem Bild in derselben Reihenfolge.
      for (final pattern in ['UUUUUUUUUW', 'UUUUW', 'UUW', 'UW']) {
        expect(feed(pattern), isNull, reason: pattern);
      }
      expect(feed('W', first: 'U'), isNull, reason: 'auch nicht, wenn es danach lange eindeutig aussieht');

      final vote = DateVote()..add(null, unclear: true);
      expect([for (var i = 0; i < 40; i++) ?vote.add(dates['R'])], isEmpty);
      vote.reset();
      expect([vote.add(dates['R']), vote.add(dates['R'])], [null, dates['R']]);
    });

    test('bleibt es dabei, gibt es kein Ergebnis', () {
      expect(feed('W....'), ('W', 6));
      // Ob das Bild ohne Filter stimmt oder das mit, ist nicht zu erkennen.
      for (final pattern in ['W.R..', 'WR...', 'R.W..', 'RW...', '.R.W.', 'W.RR.', 'R.WW.', 'R..WW', 'RWV..']) {
        expect(feed(pattern), isNull, reason: pattern);
      }
    });

    test('ein einzelner Fehler hält nicht lange auf', () {
      expect(feed('RRRRR', first: '.W'), ('R', 6));
      expect(feed('R.R..', first: 'W'), ('R', 13));
      expect(feed('R....', first: '.W'), ('R', 16));
    });

    test('auch was selten zu lesen ist, gilt irgendwann', () {
      expect(feed('.R.........'), ('R', 24));
    });

    test('liest nur einer etwas anderes, gilt das der übrigen, auch wenn es falsch ist', () {
      expect(feed('WRRRR'), ('R', 15));
      expect(feed('.RRWR'), ('R', 8));
      expect(feed('RWWWW'), ('W', 15));
    });

    test('der Monat desselben Datums ist keiner', () {
      expect(feed('M.R..'), ('R', 13));
      expect(feed('..R..'), ('R', 13));
    });

    test('ein Herstelldatum davor auch nicht', () {
      final made = DateReading(DateTime(2026, 12, 20), confidence: 3, maybeMade: MaybeMade.likely);
      final vote = DateVote();
      for (var i = 0; i < 4; i++) {
        expect(vote.add(made, still: Duration.zero), isNull);
      }
      expect(vote.add(wrong), isNull);
      expect(vote.add(wrong), wrong);
    });
  });
}
