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
    for (final (i, line) in upright.indexed) {
      if (turns != null && turns[i] != turn) continue;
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

/// Eine einzelne Zahl als eigene Zeile, vielleicht der Tag zum Monat daneben.
final _loneNumber = RegExp(r'^(?=.*\d)\S{1,2}[.,:;/\-]?$');

String _joinLine(List<Word> line, Set<Word> cut, List<Word> alone, Size image) {
  final sorted = [...line]..sort((a, b) => a.box.left.compareTo(b.box.left));
  final first = sorted.first, last = sorted.last;
  final box = line.map((w) => w.box).reduce((a, b) => a.expandToInclude(b));
  // Ein Tag kann als eigene Zeile erkannt worden sein, angeschnitten oder ganz.
  bool level(Word w) => !line.contains(w) && w.box.center.dy > box.top && w.box.center.dy < box.bottom;
  final beside = cut.where(level);
  final before = first.box.left < _charWidth(first) * 4.5 || beside.any((w) => w.box.center.dx < box.center.dx);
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

double _charWidth(Word word) => math.max(word.box.width / word.text.length, word.box.shortestSide * 0.55);

bool _isCut(Word word, Size image) {
  // Ganze Wörter wie „haltbar“ können kein Teil eines Datums sein.
  if (RegExp(r'^\p{L}{3,}\P{N}*$', unicode: true).hasMatch(word.text)) return false;
  // Die Lage aus der Texterkennung ist auf echten Geräten nur ungefähr richtig.
  final box = word.box, side = _charWidth(word) * 1.5, edge = box.shortestSide * 0.15;
  return box.left < side ||
      box.right > image.width - side ||
      box.top < edge ||
      box.bottom > image.height - edge;
}
