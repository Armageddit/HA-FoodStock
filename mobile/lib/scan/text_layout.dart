import 'dart:math' as math;
import 'dart:ui';

/// Steht anstelle eines Wortes, das der Bildrand abschneidet.
const cutMark = '…';

/// Ein Wort aus der Texterkennung und seine Lage im aufrechten Bild, in Pixeln.
typedef Word = ({String text, Rect box});

/// Setzt erkannte Zeilen zu Text zusammen und ersetzt angeschnittene Zahlen
/// durch [cutMark].
///
/// Beim Schwenken über „14.02.2027“ ist sonst zuerst „02.2027“ oder
/// „4.02.2027“ zu lesen. Beides sieht wie ein gültiges, aber falsches Datum aus.
String joinWords(List<List<Word>> lines, Size image) {
  final cut = [
    for (final line in lines)
      for (final word in line)
        if (_isCut(word, image)) word,
  ];
  return lines.map((line) {
    final whole = [for (final word in line) cut.contains(word) ? cutMark : word.text].join(' ');
    // Ein angeschnittener Tag kann als eigene Zeile erkannt worden sein.
    final box = line.map((w) => w.box).reduce((a, b) => a.expandToInclude(b));
    final beside = cut.where((w) =>
        !line.contains(w) && w.box.center.dy > box.top && w.box.center.dy < box.bottom);
    final before = beside.any((w) => w.box.center.dx < box.center.dx);
    final after = beside.any((w) => w.box.center.dx > box.center.dx);
    return '${before ? '$cutMark ' : ''}$whole${after ? ' $cutMark' : ''}';
  }).join('\n');
}

bool _isCut(Word word, Size image) {
  // Ganze Wörter wie „haltbar“ können kein Teil eines Datums sein.
  if (RegExp(r'^\p{L}{3,}\P{N}*$', unicode: true).hasMatch(word.text)) return false;
  final box = word.box;
  // Seitlich mit Abstand: Der Punkt vor „02.2027“ ist schmal und wird leicht
  // übersehen, dahinter kann noch der Tag stehen.
  final side = math.max(box.shortestSide * 0.6, image.width * 0.01);
  return box.left < side || box.right > image.width - side || box.top < 2 || box.bottom > image.height - 2;
}
