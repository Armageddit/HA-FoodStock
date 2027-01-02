import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/models/package_size.dart';

void main() {
  test('eine andere Packungsgröße behält die Zahl der Packungen, lose Stücke bleiben', () {
    for (final (quantity, from, to, byHand, expected, why) in [
      (1, 1, 10, false, 10, 'eine Packung'),
      (10, 10, 12, false, 12, 'weiter eine Packung'),
      (20, 10, 6, false, 12, 'zwei Packungen'),
      (20, 10, 20, false, 40, 'mit „+ Packung“ gewählt, also zwei'),
      (20, 10, 1, false, 2, 'zwei Packungen zu einem Stück'),
      (1, 10, 12, false, 12, 'weniger als eine gibt es nicht'),
      (30, 10, 400, false, 800, 'höchstens 1000 Stück'),
      (7, 10, 12, true, 7, 'lose'),
      (7, 1, 10, true, 7, 'lose, bisher keine Packungsgröße'),
      (2, 1, 10, true, 2, 'als Stück eingetippt'),
      (10, 1, 10, true, 10, 'schon eine ganze Packung'),
      (20, 10, 12, true, 24, 'zwei alte Packungen'),
      (30, 10, 30, true, 30, 'schon eine ganze neue Packung'),
      (20, 10, 1, true, 20, 'als Stück eingetippt'),
    ]) {
      expect(quantityForSize(quantity, from: from, to: to, byHand: byHand), expected,
          reason: '$quantity Stück, $from → $to: $why');
    }
    for (var q = 1; q <= maxQuantity; q += 37) {
      for (final (from, to) in [(1, 1), (1, 1000), (1000, 1), (7, 999), (999, 7), (10, 600)]) {
        for (final byHand in [true, false]) {
          expect(quantityForSize(q, from: from, to: to, byHand: byHand), inInclusiveRange(1, maxQuantity));
        }
      }
    }
  });

  test('was gebucht wird, in Worten', () {
    expect([for (final q in [10, 20, 27, 17, 7]) packageCount(q, 10)], [
      '1 Packung = 10 Stück', '2 Packungen = 20 Stück', '2 Packungen und 7 Stück = 27 Stück', //
      '1 Packung und 7 Stück = 17 Stück', '7 Stück, keine ganze Packung',
    ]);
  });

  // Dieselben Beispiele wie in `backend/foodstock/tests/test_packages.py`.
  group('Packungsgröße aus Texten von Open Food Facts, gelesen wie im Backend', () {
    test('eindeutige Zahlen', () {
      const clear = {
        '10 Stück': 10, '10 Stk.': 10, '12 pcs': 12, '10 Bio-Eier': 10, 'Eier 10er': 10, //
        'Eier (10er), Bodenhaltung': 10, '6er-Pack': 6, '6er Kasten Bier': 6, '6 Flaschen': 6, '6 x 1,5 l': 6,
        '6x1.5L': 6, '4 × 125 g (500 g)': 4, 'Cola 24 x 0,33l Dosen': 24, '4 x 6 x 0,33 l': 24, '2 x 10 Stück': 20,
        '2x10 Stück': 20, '1 x 10 Stück': 10, '1000 Stück': 1000, '10 St.': 10, '10 St': 10, '10 St., Größe M': 10,
        '6 x 10 St.': 60, '10er Eier': 10, '10 frische Eier': 10, '10 Bio Eier Größe M': 10, '10 Freilandeier': 10,
      };
      expect({for (final text in clear.keys) text: piecesIn([text])}, clear);
    });

    test('alles andere ist kein Vorschlag', () {
      for (final text in [
        '500 g', '1,5 l', '10', '1 Stück', '1 x 500 g', '1001 Stück', '2026er Riesling', '80er Jahre Pizza', //
        '3.5 x 2', '20 Beutel', '10 Stückchen', '12 Eier, 10 Stück', 'Type 405', '10 x', '', null,
        'Toastscheiben 10 x 10 cm', 'Backpapier 38 x 42 cm', 'Folie 20 x 30m', '3 Frischeier-Nudeln 500 g',
        'Nudeln 7-Eier', 'Vitamin B12 x 60', '500 g Eier', '10 Stollen', 'Karton 30 x 20 x 10 cm', '2 x 10 x 5 cm',
        '500 Gramm Eier', '7 Tage Eier', '5 St. Galler Bratwurst',
      ]) {
        expect(piecesIn([text]), isNull, reason: text);
      }
    });

    test('der erste Text mit einer Zahl gilt', () {
      expect([
        piecesIn(['500 g', 'Eier 10 Stück']), piecesIn([null, '6 x 1 l']), piecesIn(['4 x 125 g', 'Joghurt 8 Stück']), //
      ], [10, 6, 4]);
    });

    test('sehr lange Texte halten nichts auf', () {
      for (final text in ['1x' * 50000, 'a1' * 50000, '1-' * 50000, '9999x' * 50000, '1 ' * 50000, '1${'a' * 50000}']) {
        final watch = Stopwatch()..start();
        piecesIn([text]);
        expect(watch.elapsedMilliseconds, lessThan(500), reason: text.substring(0, 5));
      }
    });
  });
}
