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

  test('DateVote verlangt übereinstimmende Lesungen', () {
    final vote = DateVote();
    final good = DateReading(DateTime(2027, 5, 12), confidence: 2);
    final wrong = DateReading(DateTime(2027, 5, 17), confidence: 2);
    expect(vote.add(good), isNull);
    expect(vote.add(wrong), isNull);
    expect(vote.add(good), isNull);
    expect(vote.add(null), isNull);
    expect(vote.add(good), good);
  });

  test('nur Monat und Jahr müssen über eine Sekunde ohne Tag lesbar sein', () {
    final month = DateReading(DateTime(2027, 2, 28), monthOnly: true, confidence: 3);
    final day = DateReading(DateTime(2027, 2, 4), confidence: 3);
    DateReading? feed(DateVote vote, List<(int, DateReading?)> readings) {
      for (final (i, (ms, reading)) in readings.indexed) {
        final result = withClock(Clock.fixed(now.add(Duration(milliseconds: ms))), () => vote.add(reading));
        if (result == null) continue;
        expect(i, readings.length - 1, reason: 'zu früh bei $ms ms');
        return result;
      }
      return null;
    }

    expect(feed(DateVote(), [for (var t = 0; t <= 1200; t += 50) (t, month)]), month);
    // Der Tag taucht kurz vor Schluss auf und gewinnt.
    expect(feed(DateVote(), [for (var t = 0; t <= 1100; t += 50) (t, month), (1150, day), (1200, day)]), day);
    // Einmal gesehen, setzt der Tag die Wartezeit zurück.
    expect(feed(DateVote(), [for (var t = 0; t <= 1100; t += 50) (t, month), (1150, day), (1250, month), (1300, month)]), isNull);
    // Zwei kurze Blicke mit Pause dazwischen zählen nicht zusammen.
    expect(feed(DateVote(), [(0, month), (50, month), (1300, month), (1350, month)]), isNull);
  });

  test('DateVote gibt eindeutige Daten nach zwei Bildern frei', () {
    final vote = DateVote();
    final sure = DateReading(DateTime(2027, 5, 12), confidence: 3);
    expect(vote.add(sure), isNull);
    expect(vote.add(sure), sure);
  });
}
