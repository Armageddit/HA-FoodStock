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
}
