import 'dart:math' as math;
import 'dart:ui';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/scan/still_watch.dart';

void main() {
  /// Wie viele Sekunden das Bild nach [seconds] als ruhig gilt, bei 10 Bildern pro Sekunde.
  double still(double seconds, List<Spot> Function(double second) spots) {
    final watch = StillWatch(), start = DateTime(2026, 12, 31);
    var result = Duration.zero;
    for (var i = 0; i <= seconds * 10; i++) {
      final time = start.add(Duration(milliseconds: i * 100));
      withClock(Clock.fixed(time), () => result = watch.add(spots(i / 10)));
    }
    return result.inMilliseconds / 1000;
  }

  List<Spot> words(double x, [List<String> texts = const ['MHD', '12.10.26', 'L6231']]) =>
      [for (final (i, text) in texts.indexed) (text: text, at: Offset(x + i * 0.2, 0.1))];

  test('eine Hand, die etwas schwankt, gilt als ruhig', () {
    expect(still(3, (s) => words(0.3 + 0.03 * math.sin(s * 5))), 3);
  });

  test('auch ein langsamer Schwenk gilt nicht als ruhig', () {
    for (final speed in [0.065, 0.1, 0.3, -0.1]) {
      expect(still(3, (s) => words(0.3 + speed * s)), lessThan(1.5), reason: '$speed Bildbreiten je Sekunde');
    }
  });

  test('nach dem Schwenk zählt die Zeit von vorn', () {
    expect(still(4, (s) => words(0.2 + 0.2 * math.min(s, 2))), closeTo(2, 0.4));
  });

  test('Lesefehler und leere Bilder ändern nichts', () {
    expect(still(3, (s) => words(0.3, ['MHD', s % 0.2 < 0.1 ? '12.10.26' : '12.1O.26'])), 3);
    expect(still(3, (s) => words(0.3, [s % 0.2 < 0.1 ? '12.10.26' : '12.1O.26'])), 3);
    expect(still(3, (s) => s > 1 && s < 1.5 ? [] : words(0.3)), 3);
  });
}
