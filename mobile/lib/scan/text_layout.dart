import 'dart:math' as math;
import 'dart:ui';

import 'date_parser.dart' show MaybeMade, parseBestBefore;

/// Steht dort, wo am Bildrand etwas fehlen könnte.
const cutMark = '…';

/// Am Ende des Textes, wenn ein hochkant laufendes Datum nicht ganz ins Bild passt.
const sidewaysMark = '⟳';

/// Am Anfang des Textes, wenn das Datum davon abhängt, welche Zeile zu welcher gehört.
const unclearMark = '≠';

/// Ein Wort aus der Texterkennung und seine Lage im aufrechten Bild, in Pixeln.
typedef Word = ({String text, Rect box});

/// Setzt erkannte Zeilen zu Text zusammen und markiert mit [cutMark], wo der
/// Bildrand etwas verdecken könnte.
///
/// Beim Schwenken über „14.02.2027“ ist zuerst „02.2027“ und dann „4.02.2027“
/// zu lesen. Beides sieht wie ein gültiges, aber falsches Datum aus. Deshalb
/// gibt es einen Schutzrahmen, der mit der Schriftgröße wächst:
/// Zahlen direkt am Rand zählen gar nicht, und eine Zeile gilt nur dann als
/// vollständig, wenn daneben noch Platz für einen Tag wäre.
///
/// [turns] nennt je Zeile die Schriftrichtung aus [quarterTurns], ohne Angabe
/// steht alles aufrecht. Gedrehte Zeilen werden mitsamt dem Bild aufgerichtet,
/// damit „daneben“ auch bei einer Packung auf dem Kopf stimmt. Von schrägen
/// Zeilen bleibt nur [cutMark]. Hochkant passt ein Datum meist nicht in den
/// schmalen Ausschnitt, dann steht am Ende [sidewaysMark].
///
/// Nebeneinander stehende Spalten ordnet [_readingOrder], und ein Tag in eigener
/// Zeile zählt auch bei schräger Haltung. Ergibt der Text schon ohne beides ein
/// Datum, gilt ein anderes nur, wenn danach jedes unter seiner eigenen Beschriftung
/// steht und aus einem möglichen Herstelldatum ein klares MHD wird. Sonst zählt
/// keins von beiden.
String joinWords(List<List<Word>> lines, Size image, {List<int?>? turns, DateTime? now}) {
  var clear = true;
  final read = _join(lines, image, turns);
  final sorted = _join(lines, image, turns, order: (lines, tilt) {
    final (result, allClear) = _readingOrder(lines, tilt);
    clear &= allClear;
    return result;
  });
  if (sorted == read) return read;
  final before = parseBestBefore(read, now: now), after = parseBestBefore(sorted, now: now);
  if (before == null || before == after) return sorted;
  final better = clear && before.maybeMade != MaybeMade.no && after?.maybeMade == MaybeMade.no;
  return better ? sorted : '$unclearMark\n$read';
}

String _join(List<List<Word>> lines, Size image, List<int?>? turns,
    {List<List<Word>> Function(List<List<Word>>, double tilt)? order}) {
  final result = <String>[];
  var uprightDigits = false, sidewaysCut = false;
  for (final turn in turns == null ? const {0} : turns.nonNulls.toSet()) {
    final upright = [
      for (final line in lines) [for (final w in line) (text: w.text, box: _turnBack(w.box, image, turn))],
    ];
    final size = turn.isOdd ? image.flipped : image;
    final cut = {
      for (final line in upright)
        for (final word in line)
          if (_isCut(word, size)) word,
    };
    final alone = [
      for (final (i, line) in upright.indexed)
        if (line.length == 1 && _loneNumber.hasMatch(line.single.text) && (turns == null || turns[i] == turn))
          line.single,
    ];
    final same = [for (final (i, line) in upright.indexed) if (turns == null || turns[i] == turn) line];
    final tilt = _tilt(same);
    for (final line in tilt == null || order == null ? same : order(same, tilt)) {
      final text = _joinLine(line, cut, alone, size, tilt, slanted: order != null);
      result.add(text);
      if (!line.any((w) => w.text.contains(RegExp(r'\d')))) continue;
      uprightDigits |= turn.isEven;
      sidewaysCut |= turn.isOdd && text.contains(cutMark);
    }
  }
  if (turns != null && turns.contains(null)) result.add(cutMark);
  if (sidewaysCut && !uprightDigits) result.add(sidewaysMark);
  return result.join('\n');
}

/// ML Kit mischt Spalten: Auf Eierkartons kommt dann „Gew.kl. M“ zwischen
/// „haltbar bis:“ und „13.01“. Eine Beschriftung rückt deshalb direkt vor das Datum,
/// das unter ihr steht. Aber nur, wenn das eindeutig ist, sonst bleibt die Reihenfolge
/// von ML Kit: Ein Datum hinter dem falschen Schlüsselwort ist schlimmer als keins.
/// Nennt auch, ob am Ende vor jedem Datum seine eigene Beschriftung steht.
(List<List<Word>>, bool) _readingOrder(List<List<Word>> lines, double tilt) {
  final boxes = {for (final line in lines) line: _straight(line, tilt)};
  final values = {for (final line in lines) if (line.any((w) => w.text.contains(RegExp(r'\d')))) line};
  final labels = {
    for (final value in values)
      if (_lineAbove(value, boxes) case final label? when !values.contains(label)) value: label,
  };
  bool lone(List<Word> line) => line.length == 1 && _loneNumber.hasMatch(line.single.text);
  bool level(Rect a, Rect b) => (a.center.dy - b.center.dy).abs() < math.max(a.height, b.height) / 2;

  final dates = {for (final value in values) if (value.map((w) => w.text).join(' ').contains(_likeDate)) value};
  final result = [...lines];
  for (final MapEntry(key: value, value: label) in labels.entries) {
    if (!dates.contains(value)) continue;
    final box = boxes[value]!, head = boxes[label]!;
    final from = result.indexOf(label), to = result.indexOf(value);
    if (to <= from + 1) continue;
    final unclear = lines.any((other) {
      if (other == value || other == label) return false;
      final o = boxes[other]!, isValue = values.contains(other);
      // Rechts neben der Beschriftung steht schon ein Wert. Ein gestempelter sitzt oft höher oder tiefer.
      if (isValue && o.center.dx > head.center.dx && (o.center.dy - head.center.dy).abs() < math.max(o.height, head.height)) {
        return true;
      }
      // Auch dieser Wert könnte zu ihr gehören.
      if (isValue && (labels[other] ?? label) == label && o.center.dy > head.top && o.center.dy < box.bottom) {
        return true;
      }
      // Links neben dem Wert steht, wozu er gehört.
      return !isValue && level(o, box) && o.center.dx < box.center.dx;
    });
    if (unclear) return (lines, false); // Sonst stünde eine richtige neben einer falschen Zuordnung.
    // Eine einzelne Zahl könnte immer der Tag sein, sie bleibt vor dem Monat.
    if (result.sublist(from, to + 1).any(lone)) continue;
    // Darunter könnte das Jahr stehen.
    if (lines.any((other) => _year.hasMatch(other.map((w) => w.text).join(' ')) && _lineAbove(other, boxes) == value)) continue;
    result.insert(to - 1, result.removeAt(from));
  }
  return (result, dates.every((d) => labels[d] != null && result.indexOf(labels[d]!) == result.indexOf(d) - 1));
}

/// Was ein Datum sein könnte, aber nicht „0,512 kg“ oder „DE-140003“.
final _likeDate = RegExp(r'\d ?[.,/\- ] ?(?:\d{2}|\d{4})(?!\d)');

final _year = RegExp(r'^(?:\d{2}|\d{4})$');

/// Die nächste Zeile, unter der [line] steht.
List<Word>? _lineAbove(List<Word> line, Map<List<Word>, Rect> boxes) {
  final box = boxes[line]!;
  List<Word>? best;
  for (final MapEntry(key: other, value: o) in boxes.entries) {
    final height = math.min(box.height, o.height);
    if (box.center.dy - o.center.dy < height / 2 || box.top - o.bottom > height) continue;
    if (math.min(box.right, o.right) - math.max(box.left, o.left) < math.min(box.width, o.width) / 2) continue;
    if (best == null || o.center.dy > boxes[best]!.center.dy) best = other;
  }
  return best;
}

/// Wie schräg die Packung gehalten ist, im Bogenmaß. null, wenn das nicht zu
/// erkennen ist, etwa weil jede Zeile nur ein Wort hat.
double? _tilt(List<List<Word>> lines) {
  final along = lines.fold(Offset.zero, (sum, line) => sum + line.last.box.center - line.first.box.center);
  return along.dx > along.dy.abs() * 2 ? along.direction : null;
}

/// Lage der Zeile, wenn die Packung gerade gehalten wäre. Schon bei 5 Grad steht ein
/// Wert sonst neben der falschen Zeile.
Rect _straight(List<Word> line, double tilt) {
  final c = math.cos(tilt), s = math.sin(tilt);
  // Um ein schräges Wort ist der Rahmen größer als das Wort.
  Rect straight(Rect box) => Rect.fromCenter(
        center: Offset(box.center.dx * c + box.center.dy * s, box.center.dy * c - box.center.dx * s),
        width: math.max(1, (box.width * c - box.height * s.abs()) / (c * c - s * s)),
        height: math.max(1, (box.height * c - box.width * s.abs()) / (c * c - s * s)),
      );
  return line.map((w) => straight(w.box)).reduce((a, b) => a.expandToInclude(b));
}

/// Eine einzelne Zahl als eigene Zeile, vielleicht der Tag zum Monat daneben.
final _loneNumber = RegExp(r'^(?=.*\d)\S{1,2}[.,:;/\-]?$');

String _joinLine(List<Word> line, Set<Word> cut, List<Word> alone, Size image, double? tilt, {required bool slanted}) {
  final sorted = [...line]..sort((a, b) => a.box.left.compareTo(b.box.left));
  final first = sorted.first, last = sorted.last;
  final box = line.map((w) => w.box).reduce((a, b) => a.expandToInclude(b));
  bool level(Word w) => !line.contains(w) && w.box.center.dy > box.top && w.box.center.dy < box.bottom;
  final beside = cut.where(level);
  // Was links weiter weg steht, als ein Tag breit ist, gehört nicht zum Datum.
  final day = _charWidth(first) * 4.5;
  final before = first.box.left < day ||
      beside.any((w) => w.box.center.dx < box.center.dx && first.box.left - w.box.right < day);
  final after = last.box.right > image.width - _charWidth(last) * 2.5 ||
      beside.any((w) => w.box.center.dx > box.center.dx);

  // Ein Tag kann als eigene Zeile erkannt worden sein. Bei schräger Haltung steht er
  // höher oder tiefer. Ist die Neigung nicht bekannt, zählt in der Nähe beides.
  bool tilted(Word w) {
    final gap = first.box.left - w.box.right;
    if (tilt != null) {
      final row = _straight(line, tilt), y = _straight([w], tilt).center.dy;
      return gap < day * 1.5 && y > row.top && y < row.bottom;
    }
    final away = box.center - w.box.center;
    return gap < day && away.dy.abs() < box.height / 2 + away.dx * 0.4;
  }

  bool dayBefore(int i) => alone.any((w) =>
      (level(w) || slanted && tilted(w)) &&
      w.box.center.dx < line[i].box.left &&
      (i == 0 || w.box.center.dx > line[i - 1].box.left));
  return [
    if (before) cutMark,
    for (final (i, word) in line.indexed) ...[
      if (dayBefore(i)) cutMark,
      cut.contains(word) ? cutMark : word.text,
    ],
    if (after) cutMark,
  ].join(' ');
}

/// Wohin die Schrift läuft, in Vierteldrehungen im Uhrzeigersinn: 0 nach
/// rechts, 1 nach unten, 2 nach links (kopfüber), 3 nach oben. null bei
/// schräger Schrift, dort lässt sich nicht sagen, was am Rand fehlt.
int? quarterTurns(Offset direction) {
  final angle = direction.direction / (math.pi / 2);
  final turns = angle.round();
  return (angle - turns).abs() > 0.25 ? null : turns % 4;
}

/// Lage von [box], nachdem [image] so gedreht wurde, dass die Schrift aufrecht steht.
Rect _turnBack(Rect box, Size image, int turns) => switch (turns) {
      1 => Rect.fromLTRB(box.top, image.width - box.right, box.bottom, image.width - box.left),
      2 => Rect.fromLTRB(
          image.width - box.right, image.height - box.bottom, image.width - box.left, image.height - box.top),
      3 => Rect.fromLTRB(image.height - box.bottom, box.left, image.height - box.top, box.right),
      _ => box,
    };

/// Breite eines Zeichens, eher zu groß als zu klein. Sie folgt aus der Höhe, weil
/// Punkte und Einsen schmal sind. Bei hohen, schmalen Ziffern käme so fast das
/// Doppelte heraus, dort begrenzt sie die gemessene Breite einer Ziffer.
double _charWidth(Word word) {
  final length = word.text.length, width = word.box.width, byHeight = word.box.shortestSide * 0.55;
  if (length < 6) return math.max(width / length, byHeight);
  final digit = width / (length - RegExp(r'[.,:/\-]').allMatches(word.text).length / 2);
  return math.max(width / length, math.min(byHeight, digit * 1.25));
}

bool _isCut(Word word, Size image) {
  // Ganze Wörter wie „haltbar“ können kein Teil eines Datums sein.
  if (RegExp(r'^\p{L}{3,}\P{N}*$', unicode: true).hasMatch(word.text)) return false;
  // Die Lage aus der Texterkennung ist auf echten Geräten nur ungefähr richtig.
  // Oben und unten reicht weniger. Um hohe, schmale Ziffern wird der Rahmen durch
  // das Weichzeichnen viel zu hoch, da richtet sich der Abstand nach der Breite.
  final box = word.box, width = _charWidth(word), side = width * 1.5;
  final edge = math.min(box.shortestSide * 0.15, width * 0.27);
  return box.left < side ||
      box.right > image.width - side ||
      box.top < edge ||
      box.bottom > image.height - edge;
}
