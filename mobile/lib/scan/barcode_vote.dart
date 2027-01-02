import 'dart:ui';

/// Ein gelesener Barcode und seine Lage im ausgewerteten Ausschnitt (0 bis 1).
class BarcodeHit {
  final String value;
  final Rect box;
  const BarcodeHit(this.value, this.box);
}

/// Entscheidet über mehrere Bilder hinweg, welcher Barcode gemeint ist.
///
/// Wer einen Code in die Bildmitte hält, meint diesen. Liegt keiner in der
/// Mitte, zählt der einzige sichtbare. Sind es mehrere, wird nachgefragt statt
/// geraten.
class BarcodeVote {
  static const _window = 3;
  static const _center = Offset(0.5, 0.5);

  final _recent = <List<BarcodeHit>>[];
  String? _aimed;

  void reset() {
    _recent.clear();
    _aimed = null;
  }

  /// null: noch nicht sicher. Ein Treffer: eindeutig. Mehrere: nachfragen.
  List<BarcodeHit>? add(List<BarcodeHit> hits) {
    if (hits.isEmpty) return null;
    final inCenter = {
      for (final h in hits)
        if (h.box.inflate(0.03).contains(_center)) h.value: h,
    };
    final aimed = inCenter.length == 1 ? inCenter.values.single : null;
    if (aimed != null && aimed.value == _aimed) return [aimed];
    _aimed = aimed?.value;

    _recent.add(hits);
    if (_recent.length > _window) _recent.removeAt(0);
    if (_recent.length < _window) return null;
    final seen = <String, BarcodeHit>{};
    final count = <String, int>{};
    for (final reading in _recent) {
      for (final MapEntry(:key, :value) in {for (final h in reading) h.value: h}.entries) {
        seen[key] = value;
        count[key] = (count[key] ?? 0) + 1;
      }
    }
    // Ein einzelner Ausreißer oder ein Schwenk zum nächsten Artikel zählt nicht.
    return count.values.every((n) => n >= 2) ? seen.values.toList() : null;
  }
}

/// Sortiert die Treffer nach ihrer Lage und benennt sie („links“, „2. von oben“).
List<(String, BarcodeHit)> nameByPosition(List<BarcodeHit> hits) {
  double spread(double Function(Offset) axis) {
    final values = hits.map((h) => axis(h.box.center)).toList()..sort();
    return values.last - values.first;
  }

  final sideways = spread((o) => o.dx) >= spread((o) => o.dy);
  double position(BarcodeHit h) => sideways ? h.box.center.dx : h.box.center.dy;
  final sorted = [...hits]..sort((a, b) => position(a).compareTo(position(b)));
  final (first, last) = sideways ? ('links', 'rechts') : ('oben', 'unten');
  return [
    for (final (i, hit) in sorted.indexed)
      (sorted.length > 2 ? '${i + 1}. von $first' : (i == 0 ? first : last), hit),
  ];
}
