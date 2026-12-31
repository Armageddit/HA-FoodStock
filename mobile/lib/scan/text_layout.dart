import 'dart:math' as math;
import 'dart:ui';

/// Steht dort, wo am Bildrand etwas fehlen könnte.
const cutMark = '…';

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
String joinWords(List<List<Word>> lines, Size image) {
  final cut = {
    for (final line in lines)
      for (final word in line)
        if (_isCut(word, image)) word,
  };
  return lines.map((line) {
    final sorted = [...line]..sort((a, b) => a.box.left.compareTo(b.box.left));
    final first = sorted.first, last = sorted.last;
    final box = line.map((w) => w.box).reduce((a, b) => a.expandToInclude(b));
    // Ein angeschnittener Tag kann als eigene Zeile erkannt worden sein.
    final beside = cut.where((w) =>
        !line.contains(w) && w.box.center.dy > box.top && w.box.center.dy < box.bottom);
    final before = first.box.left < _charWidth(first) * 4.5 || beside.any((w) => w.box.center.dx < box.center.dx);
    final after = last.box.right > image.width - _charWidth(last) * 2.5 ||
        beside.any((w) => w.box.center.dx > box.center.dx);
    return [
      if (before) cutMark,
      for (final word in line) cut.contains(word) ? cutMark : word.text,
      if (after) cutMark,
    ].join(' ');
  }).join('\n');
}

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
