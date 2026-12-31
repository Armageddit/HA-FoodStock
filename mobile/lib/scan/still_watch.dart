import 'dart:ui';

import 'package:clock/clock.dart';

/// Ein gelesenes Wort und seine Mitte, gemessen in Längen der längeren Bildseite.
typedef Spot = ({String text, Offset at});

/// Misst, wie lange das Kamerabild schon ruhig steht. Verglichen wird mit dem
/// ersten ruhigen Bild und nicht mit dem letzten, sonst fiele ein langsamer
/// Schwenk nicht auf.
class StillWatch {
  /// So weit darf das Bild wandern. Eine ruhige Hand zittert weniger, ein Schwenk
  /// ist nach einer Sekunde weiter.
  static const _tolerance = 0.045;

  List<Spot> _first = const [];
  DateTime _since = DateTime(0);

  Duration add(List<Spot> spots) {
    final now = clock.now();
    // Ein unscharfes Bild sagt nichts, das nächste lesbare zeigt es wieder.
    if (spots.isEmpty) return now.difference(_since);
    final moves = <double>[];
    for (final spot in spots) {
      final same = _first.where((s) => s.text == spot.text).map((s) => (s.at - spot.at).distance);
      if (same.isNotEmpty) moves.add(same.reduce((a, b) => a < b ? a : b));
    }
    moves.sort();
    // Die Mitte aller Verschiebungen, damit einzelne Lesefehler nicht zählen.
    if (moves.isEmpty || moves[moves.length ~/ 2] > _tolerance) {
      _first = spots;
      _since = now;
    }
    return now.difference(_since);
  }

  void reset() {
    _first = const [];
    _since = DateTime(0);
  }
}
