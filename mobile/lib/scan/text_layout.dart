import 'dart:math' as math;
import 'dart:ui';

/// Steht dort, wo am Bildrand etwas fehlen könnte.
const cutMark = '…';

/// Am Ende des Textes, wenn ein hochkant laufendes Datum nicht ganz ins Bild passt.
const sidewaysMark = '⟳';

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
String joinWords(List<List<Word>> lines, Size image, {List<int?>? turns}) {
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
    for (final line in _readingOrder(same)) {
      final text = _joinLine(line, cut, alone, size);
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
/// „haltbar bis:“ und „13.01“. Eine Zeile rückt deshalb direkt hinter die, unter
/// der sie steht. Außer, links neben ihr steht etwas: Das gehört eher dazu.
List<List<Word>> _readingOrder(List<List<Word>> lines) {
  final boxes = {for (final line in lines) line: line.map((w) => w.box).reduce((a, b) => a.expandToInclude(b))};
  final result = [...lines];
  for (final line in [...lines]..sort((a, b) => boxes[a]!.center.dy.compareTo(boxes[b]!.center.dy))) {
    final box = boxes[line]!;
    List<Word>? above;
    for (final other in lines) {
      final o = boxes[other]!, height = math.min(box.height, o.height);
      if (box.center.dy - o.center.dy < height / 2 || box.top - o.bottom > height) continue;
      if (math.min(box.right, o.right) - math.max(box.left, o.left) < math.min(box.width, o.width) / 2) continue;
      if (above == null || o.center.dy > boxes[above]!.center.dy) above = other;
    }
    if (above == null) continue;
    final from = result.indexOf(line), to = result.indexOf(above);
    bool beside(List<Word> other) {
      final o = boxes[other]!;
      return o.center.dx < box.left && o.center.dy > box.top && o.center.dy < box.bottom;
    }

    if (result.sublist(math.min(from, to) + 1, math.max(from, to)).any(beside)) continue;
    result.removeAt(from);
    result.insert(result.indexOf(above) + 1, line);
  }
  return result;
}

/// Eine einzelne Zahl als eigene Zeile, vielleicht der Tag zum Monat daneben.
final _loneNumber = RegExp(r'^(?=.*\d)\S{1,2}[.,:;/\-]?$');

String _joinLine(List<Word> line, Set<Word> cut, List<Word> alone, Size image) {
  final sorted = [...line]..sort((a, b) => a.box.left.compareTo(b.box.left));
  final first = sorted.first, last = sorted.last;
  final box = line.map((w) => w.box).reduce((a, b) => a.expandToInclude(b));
  // Ein Tag kann als eigene Zeile erkannt worden sein, angeschnitten oder ganz.
  bool level(Word w) => !line.contains(w) && w.box.center.dy > box.top && w.box.center.dy < box.bottom;
  final beside = cut.where(level);
  // Was links weiter weg steht, als ein Tag breit ist, gehört nicht zum Datum.
  final day = _charWidth(first) * 4.5;
  final before = first.box.left < day ||
      beside.any((w) => w.box.center.dx < box.center.dx && first.box.left - w.box.right < day);
  final after = last.box.right > image.width - _charWidth(last) * 2.5 ||
      beside.any((w) => w.box.center.dx > box.center.dx);
  bool dayBefore(int i) => alone.any((w) =>
      level(w) && w.box.center.dx < line[i].box.left && (i == 0 || w.box.center.dx > line[i - 1].box.left));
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
