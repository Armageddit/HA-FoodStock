import 'dart:ui';

import 'package:clock/clock.dart';

import '../core/app_language.dart';

/// Ein gelesener Barcode und seine Lage im ausgewerteten Ausschnitt (0 bis 1).
class BarcodeHit {
  final String value;
  final Rect box;
  const BarcodeHit(this.value, this.box);
}

/// Was die Kamera zeigt, solange mehrere Barcodes zur Wahl stehen.
class BarcodeChoice {
  final List<BarcodeHit> hits;

  /// Der in der Bildmitte und wie weit die Wartezeit ist, nach der er gilt (0 bis 1).
  final String? aimed;
  final double held;
  const BarcodeChoice(this.hits, this.aimed, this.held);
  static const none = BarcodeChoice([], null, 0);
}

/// Ein Barcode, der gerade im Bild ist oder eben noch war.
class _Seen {
  Rect box;
  int times = 0;
  Duration missing = Duration.zero;
  _Seen(this.box);
}

/// Entscheidet über mehrere Bilder hinweg, welcher Barcode gemeint ist.
///
/// Ist nur einer im Bild, gilt er sofort. Sind es mehrere, stehen sie in [choice]
/// zur Wahl, und der in der Mitte gilt erst, wenn er dort eine Weile bleibt. Liegt
/// auf Dauer keiner in der Mitte oder immer wieder ein anderer, wird nachgefragt
/// statt geraten.
class BarcodeVote {
  static const hold = Duration(seconds: 1), ask = Duration(seconds: 2);

  /// So lange darf die Wahl insgesamt dauern. Zwischen zwei dicht nebeneinander
  /// wechselt die Mitte sonst endlos.
  static const patience = Duration(seconds: 3);

  /// Länger, als ein Bild je braucht. Dann stand die Kamera still, etwa weil die App
  /// im Hintergrund war.
  static const pause = Duration(seconds: 5);

  /// So lange zählt ein Barcode noch mit, wenn nur noch andere gelesen werden. Kleine
  /// und unscharfe fehlen immer wieder in einzelnen Bildern.
  static const keep = Duration(milliseconds: 500);
  static const _center = Offset(0.5, 0.5);

  final _seen = <String, _Seen>{};
  String? _aimed;
  int _aimedTimes = 0;

  /// Bleibt, bis nichts mehr zu lesen ist. Sonst würde einer sofort genommen, nur
  /// weil der andere kurz nicht lesbar war.
  bool _choosing = false;

  /// Seit wann sich [_aimed] und [_choosing] nicht geändert haben, und seit wann [_choosing] gilt.
  DateTime _since = DateTime(0), _started = DateTime(0);

  /// Das letzte Bild und das letzte, in dem etwas zu lesen war.
  DateTime _last = DateTime(0), _lastRead = DateTime(0);

  BarcodeChoice _choice = BarcodeChoice.none;
  BarcodeChoice get choice => _choice;

  void reset() {
    _seen.clear();
    _aimed = null;
    _aimedTimes = 0;
    _choosing = false;
    _choice = BarcodeChoice.none;
  }

  /// null: noch nicht sicher. Ein Treffer: eindeutig. Mehrere: nachfragen.
  List<BarcodeHit>? add(List<BarcodeHit> hits) {
    final now = clock.now(), passed = now.difference(_last);
    _last = now;
    if (_choosing && passed > pause) reset(); // Diese Zeit zählt nicht als Halten.
    if (hits.isEmpty) {
      // Ein leeres Bild sagt nichts, erst mehrere heißen, dass die Auswahl nicht mehr stimmt.
      if (now.difference(_lastRead) > keep && (_choosing || _seen.length > 1)) reset();
      return null;
    }
    _lastRead = now;
    _follow(hits, passed);

    final aimed = _aim(hits), read = hits.any((h) => h.value == aimed);
    // Ein Lesefehler kommt kaum zweimal, deshalb steht nur zur Wahl, was öfter zu lesen war.
    final sure = [for (final MapEntry(:key, :value) in _seen.entries) if (value.times > 1) BarcodeHit(key, value.box)];
    final choosing = _choosing || sure.length > 1;
    final same = aimed == _aimed;
    if (!same) _aimedTimes = 0;
    if (!same || choosing != _choosing) _since = now;
    if (choosing && !_choosing) _started = now;
    if (read) _aimedTimes++;
    _aimed = aimed;
    _choosing = choosing;

    if (choosing) {
      final waited = now.difference(_since);
      _choice = BarcodeChoice(
          sure, aimed, aimed == null ? 0 : (waited.inMilliseconds / hold.inMilliseconds).clamp(0, 1).toDouble());
      if (aimed != null && read && waited >= hold) return [BarcodeHit(aimed, _seen[aimed]!.box)];
      if (sure.isEmpty || aimed != null && same) return null; // Wer gerade einen hinhält, wird nicht unterbrochen.
      if (aimed == null && waited >= ask) return sure;
      // Ist nur noch einer übrig, soll der andere nicht bloß kurz unlesbar gewesen sein.
      return now.difference(_started) >= (sure.length > 1 ? patience : patience + ask) ? sure : null;
    }
    if (_seen.length > 1) return null;
    final MapEntry(:key, :value) = _seen.entries.single;
    return _aimedTimes > 1 || value.times > 2 ? [BarcodeHit(key, value.box)] : null;
  }

  static bool _inCenter(Rect box, [double margin = 0.03]) => box.inflate(margin).contains(_center);

  /// Der Barcode in der Mitte, null bei keinem oder mehreren.
  String? _aim(List<BarcodeHit> hits) {
    // Wer schon in der Mitte ist, darf etwas weiter wandern. Sonst finge eine
    // zitternde Hand am Rand immer wieder von vorn an.
    final inCenter = {for (final h in hits) if (_inCenter(h.box, h.value == _aimed ? 0.06 : 0.03)) h.value};
    // Fehlt er nur in diesem Bild, bleibt er es, auch wenn an seiner Stelle etwas anderes gelesen wurde.
    if (_seen[_aimed] case final s? when _inCenter(s.box, 0.06) && hits.every((h) => h.value != _aimed)) {
      if (inCenter.every((value) => _seen[value]!.times < 2)) return _aimed;
    }
    return inCenter.length == 1 ? inCenter.single : null;
  }

  /// Merkt sich, was wo zu sehen ist. [passed] ist die Zeit seit dem vorigen Bild.
  void _follow(List<BarcodeHit> hits, Duration passed) {
    // Zwei gleiche Packungen sind keine Auswahl. Es zählt die in der Mitte, sonst die,
    // die schon vorher zählte, damit die Markierung nicht hin und her springt.
    final read = <String, Rect>{};
    for (final BarcodeHit(:value, :box) in hits) {
      double far(Rect box) => _inCenter(box) ? -1 : (box.center - (_seen[value]?.box.center ?? _center)).distance;
      final other = read[value];
      if (other == null || far(box) < far(other)) read[value] = box;
    }
    // Was in diesem Bild fehlt, wandert mit den anderen mit, statt stehen zu bleiben.
    final moves = [
      for (final MapEntry(:key, :value) in read.entries)
        if (_seen[key] case final s?) value.center - s.box.center,
    ];
    final move = moves.isEmpty ? Offset.zero : moves.reduce((a, b) => a + b) / moves.length.toDouble();
    _seen.removeWhere((value, s) {
      if (read.containsKey(value)) return false;
      s
        ..box = s.box.shift(move)
        ..missing += passed;
      return s.missing > keep || !(Offset.zero & const Size(1, 1)).contains(s.box.center);
    });
    read.forEach((value, box) => _seen.putIfAbsent(value, () => _Seen(box))
      ..box = box
      ..missing = Duration.zero
      ..times += 1);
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
  final (first, last) = sideways ? (l10n.left, l10n.right) : (l10n.top, l10n.bottom);
  String nth(int n) => sideways ? l10n.nthFromLeft(n: n) : l10n.nthFromTop(n: n);
  return [
    for (final (i, hit) in sorted.indexed)
      (sorted.length > 2 ? nth(i + 1) : (i == 0 ? first : last), hit),
  ];
}
