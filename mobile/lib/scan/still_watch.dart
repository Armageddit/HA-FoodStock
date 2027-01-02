import 'dart:ui';

import 'package:clock/clock.dart';

/// Ein gelesenes Wort und seine Mitte, gemessen in Längen der längeren Bildseite.
typedef Spot = ({String text, Offset at});

/// Misst, wie lange das Kamerabild schon ruhig steht. Verglichen wird mit dem
/// ersten ruhigen Bild und nicht mit dem letzten, sonst fiele ein langsamer
/// Schwenk nicht auf.
class StillWatch {
  /// So weit darf das Bild wandern. Eine ruhige Hand schwankt weniger.
  static const _tolerance = 0.08;

  List<Spot> _first = const [];
  DateTime _since = DateTime(0);

  Duration add(List<Spot> spots) {
    final now = clock.now();
    // Ein leeres Bild sagt nichts, das nächste lesbare zeigt es wieder.
    if (spots.isNotEmpty && (_first.isEmpty || _moved(spots) > _tolerance)) {
      _first = spots;
      _since = now;
    }
    return now.difference(_since);
  }

  /// Die mittlere Verschiebung aller Wörter, damit einzelne Lesefehler nicht zählen.
  double _moved(List<Spot> spots) {
    Iterable<double> moves({required bool sameText}) => [
          for (final spot in spots)
            [
              for (final first in _first)
                if (!sameText || first.text == spot.text) (first.at - spot.at).distance,
            ]..sort(),
        ].where((d) => d.isNotEmpty).map((d) => d.first);
    // Steht nur ein Wort im Bild und ist es anders gelesen, zählt nur die Lage.
    var found = moves(sameText: true).toList();
    if (found.isEmpty) found = moves(sameText: false).toList();
    found.sort();
    return found[found.length ~/ 2];
  }

  void reset() {
    _first = const [];
    _since = DateTime(0);
  }
}
