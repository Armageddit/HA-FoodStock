import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/scan/barcode_vote.dart';

void main() {
  BarcodeHit at(String code, double x, [double y = 0.5]) =>
      BarcodeHit(code, Rect.fromCenter(center: Offset(x, y), width: 0.3, height: 0.1));
  List<String>? decide(List<List<BarcodeHit>> readings) {
    final vote = BarcodeVote();
    for (final (i, reading) in readings.indexed) {
      final decided = vote.add(reading);
      if (decided == null) continue;
      expect(i, readings.length - 1, reason: 'zu früh entschieden');
      return decided.map((h) => h.value).toList()..sort();
    }
    return null;
  }

  test('ein Code in der Mitte braucht zwei gleiche Lesungen', () {
    expect(decide([[at('A', 0.5)]]), isNull);
    expect(decide([[at('A', 0.5)], [], [at('A', 0.5)]]), ['A']);
    expect(decide([[at('A', 0.5)], [at('B', 0.5)]]), isNull);
  });

  test('ein einzelner Code am Rand braucht drei', () {
    expect(decide([[at('A', 0.2)], [at('A', 0.2)]]), isNull);
    expect(decide([[at('A', 0.2)], [at('A', 0.2)], [at('A', 0.2)]]), ['A']);
  });

  test('bei zweien gewinnt die Mitte, sonst stehen beide zur Wahl', () {
    expect(decide([for (var i = 0; i < 2; i++) [at('A', 0.45), at('B', 0.85)]]), ['A']);
    expect(decide([for (var i = 0; i < 3; i++) [at('A', 0.2), at('B', 0.8)]]), ['A', 'B']);
    // Beide berühren die Mitte, also keine eindeutige Wahl.
    expect(decide([for (var i = 0; i < 3; i++) [at('A', 0.34), at('B', 0.66)]]), ['A', 'B']);
  });

  test('ein kurz verlorener zweiter Code führt nicht zur falschen Wahl', () {
    final both = [at('A', 0.2), at('B', 0.8)], one = [at('A', 0.2)];
    expect(decide([one, one, both]), isNull);
    expect(decide([one, both, both]), ['A', 'B']);
  });

  test('ein Lesefehler oder Schwenk zählt nicht', () {
    expect(decide([[at('A', 0.2)], [at('X', 0.2)], [at('A', 0.2)]]), isNull);
    expect(decide([[at('A', 0.2)], [at('A', 0.2)], [at('B', 0.2)], [at('B', 0.2)], [at('B', 0.2)]]), ['B']);
  });

  test('zwei gleiche Packungen sind keine Auswahl', () {
    expect(decide([for (var i = 0; i < 3; i++) [at('A', 0.2), at('A', 0.8)]]), ['A']);
  });

  test('Lage in Worten', () {
    List<String> names(List<BarcodeHit> hits) => [for (final (n, h) in nameByPosition(hits)) '$n ${h.value}'];
    expect(names([at('B', 0.8), at('A', 0.2)]), ['links A', 'rechts B']);
    expect(names([at('B', 0.5, 0.9), at('A', 0.45, 0.1)]), ['oben A', 'unten B']);
    expect(names([at('C', 0.9), at('A', 0.1), at('B', 0.5)]), ['1. von links A', '2. von links B', '3. von links C']);
  });
}
