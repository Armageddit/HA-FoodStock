import 'dart:ui';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/scan/barcode_vote.dart';

void main() {
  BarcodeHit at(String code, double x, [double y = 0.5]) =>
      BarcodeHit(code, Rect.fromCenter(center: Offset(x, y), width: 0.3, height: 0.1));

  /// Alle [ms] ein Bild, bis entschieden ist, höchstens [seconds]. Nennt, nach wie vielen
  /// Bildern welche Barcodes feststanden. [watch] sieht nach jedem Bild die Auswahl.
  (int, List<String>)? decide(List<BarcodeHit> Function(int i) reading,
      {double seconds = 5, int ms = 100, void Function(int i, BarcodeChoice)? watch}) {
    final vote = BarcodeVote(), start = DateTime(2027);
    for (var i = 0; i * ms < seconds * 1000; i++) {
      final decided = withClock(Clock.fixed(start.add(Duration(milliseconds: ms * i))), () => vote.add(reading(i)));
      if (decided != null) return (i + 1, decided.map((h) => h.value).toList()..sort());
      watch?.call(i, vote.choice);
    }
    return null;
  }

  (int, List<String>)? list(List<List<BarcodeHit>> readings) =>
      decide((i) => readings[i], seconds: readings.length / 10);

  List<String> values(BarcodeChoice c) => c.hits.map((h) => h.value).toList()..sort();
  final decidesNothing = isNull;
  Matcher after(int images, List<String> codes) => predicate<(int, List<String>)?>(
      (d) => d != null && d.$1 == images && '${d.$2}' == '$codes', 'nach $images Bildern $codes');

  group('nur einer im Bild', () {
    test('in der Mitte braucht er zwei gleiche Lesungen', () {
      expect(list([[at('A', 0.5)]]), decidesNothing);
      expect(list([[at('A', 0.5)], [at('A', 0.5)]]), after(2, ['A']));
      expect(list([[at('A', 0.5)], [], [at('A', 0.5)]]), after(3, ['A']));
      expect(list([[at('A', 0.5)], [at('B', 0.5)]]), decidesNothing);
    });

    test('am Rand braucht er drei', () {
      expect(list([[at('A', 0.2)], [at('A', 0.2)]]), decidesNothing);
      expect(list([[at('A', 0.2)], [at('A', 0.2)], [at('A', 0.2)]]), after(3, ['A']));
    });

    test('schwer lesbar gilt er auch nach langen Pausen', () {
      expect(decide((i) => i % 15 == 0 ? [at('A', 0.5)] : []), after(16, ['A']));
    });

    test('er gilt auch, wenn jedes Bild mehrere Sekunden braucht', () {
      expect(decide((_) => [at('A', 0.5)], ms: 3000, seconds: 30), after(2, ['A']));
      expect(decide((_) => [at('A', 0.2)], ms: 7000, seconds: 70), after(3, ['A']));
    });

    test('zweimal derselbe ist keine Auswahl', () {
      expect(decide((_) => [at('A', 0.2), at('A', 0.8)], watch: (_, c) => expect(c.hits, isEmpty)), after(3, ['A']));
      expect(decide((_) => [at('A', 0.2), at('A', 0.5)]), after(2, ['A']));
    });

    test('ein Lesefehler hält nur kurz auf und steht nicht zur Wahl', () {
      for (final wrong in [0.5, 0.2]) {
        final decided = decide((i) => i == 1 ? [at('X', wrong)] : [at('A', wrong)], watch: (_, c) => expect(c.hits, isEmpty));
        expect(decided!.$2, ['A']);
        expect(decided.$1, lessThan(9));
      }
    });

    test('ein Schwenk zum nächsten Artikel nimmt nicht den vorigen', () {
      expect(decide((i) => i < 2 ? [at('A', 0.2)] : [at('B', 0.2)])!.$2, ['B']);
      expect(decide((i) => [at(i < 1 ? 'A' : 'B', 0.5)])!.$2, ['B']);
    });
  });

  group('mehrere im Bild', () {
    final both = [at('A', 0.45), at('B', 0.85)];

    test('der in der Mitte gilt erst nach einer Sekunde, und so lange ist zu sehen, wie weit es ist', () {
      final held = <double>[];
      final decided = decide((_) => both, watch: (i, c) {
        if (i == 0) return expect(c.hits, isEmpty);
        expect([values(c), c.aimed], [['A', 'B'], 'A']);
        held.add(c.held);
      });
      expect(decided, after(12, ['A']));
      expect(held, [for (var i = 0; i < 10; i++) closeTo(i / 10, 1e-6)]);
    });

    test('liegt keiner in der Mitte oder beide, wird nach zwei Sekunden gefragt', () {
      for (final (a, b) in [(0.2, 0.8), (0.34, 0.66)]) {
        expect(decide((_) => [at('A', a), at('B', b)], watch: (_, c) => expect(c.aimed, isNull)), after(22, ['A', 'B']));
      }
    });

    test('wer zum anderen schwenkt, bekommt den anderen', () {
      // Erst liegt A in der Mitte, nach einer halben Sekunde wandert B dorthin.
      final decided = decide((i) {
        final x = i < 6 ? 0.0 : (i - 5) * 0.05 > 0.4 ? 0.4 : (i - 5) * 0.05;
        return [at('A', 0.5 - x), at('B', 0.9 - x)];
      });
      expect(decided!.$2, ['B']);
      expect(decided.$1, greaterThan(20), reason: 'auch B eine ganze Sekunde');
    });

    group('zwei dicht nebeneinander, und die Mitte liegt dazwischen', () {
      /// Alle drei Bilder liegt der andere in der Mitte.
      List<BarcodeHit> shaking(int i) {
        final x = i % 6 < 3 ? 0.06 : -0.06;
        return [at('A', 0.34 + x), at('B', 0.66 + x)];
      }

      test('nach drei Sekunden wird gefragt', () {
        final aims = <String?>{};
        final decided = decide(shaking, watch: (i, c) => i == 0 ? null : aims.add(c.aimed));
        expect(aims, {'A', 'B'});
        expect(decided, after(34, ['A', 'B']));
      });

      test('wer dann gerade einen ruhig hält, bekommt ihn', () {
        expect(decide((i) => shaking(i < 27 ? i : 27)), after(38, ['B']));
      });

      test('verschwindet einer, gilt der andere erst nach zwei weiteren Sekunden', () {
        expect(decide((i) => i < 20 ? shaking(i) : [at('A', i % 6 < 3 ? 0.4 : 0.2)], seconds: 8), after(52, ['A']));
      });
    });

    test('langsam ausgewertet gilt dasselbe', () {
      expect(decide((_) => both, ms: 2500, seconds: 20), after(3, ['A']));
      expect(decide((_) => [at('A', 0.2), at('B', 0.8)], ms: 2500, seconds: 20), after(3, ['A', 'B']));
    });

    test('fehlt einer in einzelnen Bildern, flackert nichts und wird nichts vorschnell genommen', () {
      for (final gap in [2, 3, 5]) {
        for (final flickering in ['A', 'B']) {
          final decided = decide(
            (i) => [for (final h in both) if (h.value != flickering || i % gap == 0) h],
            watch: (i, c) {
              if (i > gap) expect([values(c), c.aimed], [['A', 'B'], 'A'], reason: '$flickering jedes $gap. Mal, Bild $i');
            },
          );
          expect(decided!.$2, ['A']);
          expect(decided.$1, inInclusiveRange(11, 18), reason: '$flickering jedes $gap. Mal');
        }
      }
      // Auch Bilder ganz ohne Barcode ändern nichts.
      expect(decide((i) => i % 3 == 2 ? [] : both, watch: (i, c) {
        if (i > 1) expect(c.hits, hasLength(2));
      })!.$2, ['A']);
    });

    test('ein Lesefehler in der Mitte beginnt nicht von vorn', () {
      expect(decide((i) => i % 4 == 3 ? [at('X$i', 0.45), both[1]] : both), after(13, ['A']));
    });

    test('eine zitternde Hand beginnt nicht immer von vorn', () {
      // Der Rand des Barcodes schwankt um die Grenze, ab der er in der Mitte liegt.
      expect(decide((i) => [at('A', 0.32 + (i.isEven ? 0.005 : -0.015)), at('B', 0.85)]), after(12, ['A']));
    });

    test('verschwindet einer, wird der andere am Rand nicht sofort genommen', () {
      final decided = decide((i) => i < 5 ? [at('A', 0.2), at('B', 0.8)] : [at('A', 0.2)]);
      expect(decided, after(22, ['A']));
    });

    test('was in einem Bild fehlt, wandert mit und verschwindet am Rand', () {
      final places = <double?>[];
      decide((i) => [at('A', 0.9 - 0.05 * i), if (i < 3) at('B', 0.3 - 0.05 * i)], seconds: 0.9, watch: (i, c) {
        places.add(c.hits.where((h) => h.value == 'B').firstOrNull?.box.center.dx);
      });
      expect(places.sublist(1, 6), [for (var i = 1; i < 6; i++) closeTo(0.3 - 0.05 * i, 1e-6)]);
      expect(places.sublist(7), [null, null], reason: 'aus dem Bild gewandert');
    });

    test('von zwei gleichen bleibt dieselbe markiert', () {
      decide((i) {
        final twins = [at('A', 0.1 + 0.001 * i), at('A', 0.9)];
        return [...i.isEven ? twins : twins.reversed, at('B', 0.3, 0.9)];
      }, watch: (i, c) {
        if (i > 0) expect(c.hits.firstWhere((h) => h.value == 'A').box.center.dx, lessThan(0.2), reason: 'Bild $i');
      });
    });

    test('sieht die Kamera weg, ist die Auswahl vorbei', () {
      decide((i) => i < 5 ? both : [], seconds: 2, watch: (i, c) {
        if (i > 1 && i < 9) expect(c.hits, hasLength(2), reason: 'Bild $i');
        if (i > 10) expect(c.hits, isEmpty, reason: 'Bild $i');
      });
      expect(decide((i) => i < 5 ? both : i < 12 ? [] : [at('C', 0.5)]), after(14, ['C']), reason: 'so schnell wie sonst');
    });

    test('stand die Kamera still, zählt diese Zeit nicht als Halten', () {
      final vote = BarcodeVote();
      List<BarcodeHit>? look(int ms) => withClock(
          Clock.fixed(DateTime(2027).add(Duration(milliseconds: ms))), () => vote.add([at('A', 0.5), at('B', 0.1)]));
      for (final start in [0, 60000]) {
        for (var ms = 0; ms < 600; ms += 100) {
          expect(look(start + ms), isNull, reason: '$start + $ms');
        }
        expect(vote.choice.aimed, 'A');
      }
    });
  });

  test('Lage in Worten', () {
    List<String> names(List<BarcodeHit> hits) => [for (final (n, h) in nameByPosition(hits)) '$n ${h.value}'];
    expect(names([at('B', 0.8), at('A', 0.2)]), ['links A', 'rechts B']);
    expect(names([at('B', 0.5, 0.9), at('A', 0.45, 0.1)]), ['oben A', 'unten B']);
    expect(names([at('C', 0.9), at('A', 0.1), at('B', 0.5)]), ['1. von links A', '2. von links B', '3. von links C']);
  });
}
