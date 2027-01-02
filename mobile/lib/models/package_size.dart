import 'dart:math';

import '../core/app_language.dart';

/// So viel lässt sich mit einer Buchung einlagern, mehr nimmt der Server nicht an.
const maxQuantity = 1000;

/// Die Menge, wenn eine Packung nicht mehr [from], sondern [to] Stück hat.
///
/// Die Zahl der Packungen bleibt: Aus einer werden 10 Stück, aus zweien 20. Eine
/// von Hand in Stück gewählte Menge ([byHand]) ändert sich nur, wenn sie aus
/// ganzen alten Packungen besteht und mit den neuen nicht aufgeht. 7 lose Eier
/// bleiben also 7. Hatte eine Packung bisher 1 Stück, gilt die Zahl als Stück.
int quantityForSize(int quantity, {required int from, required int to, required bool byHand}) {
  if (byHand && (from == 1 || quantity % from != 0 || quantity % to == 0)) return quantity;
  final packages = max(1, quantity ~/ from);
  return to * min(packages, maxQuantity ~/ to);
}

/// Was gebucht wird, in Packungen zu [size] Stück ausgedrückt.
String packageCount(int quantity, int size) {
  final packages = quantity ~/ size, rest = quantity % size;
  if (packages == 0) return l10n.packagesNone(amount: l10n.pieces(n: quantity));
  final whole = l10n.packages(n: packages), total = l10n.pieces(n: quantity);
  return rest == 0
      ? l10n.packagesExact(packages: whole, total: total)
      : l10n.packagesAndRest(packages: whole, rest: l10n.pieces(n: rest), total: total);
}

// Dieselben Regeln wie `pieces` im Backend (`app/rules.py`). Beide sollten gleich bleiben.
const _noWord = r'(?![\p{L}\p{N}_])';

/// „6 x 1,5 l“, auch verschachtelt wie „4 x 6 x 0,33 l“. Danach muss eine Zahl kommen, und
/// „10 x 15 cm“ ist ein Format. Das Suchen in `(?=…)\1` probiert jede Stelle nur einmal.
final _times = RegExp(
    r'(?<![\p{L}\p{N}_.,])(?=((?:[0-9]{1,4}\s*[x×*]\s*)+))\1(?=[0-9])(?![0-9.,]+\s*[cm]?m' '$_noWord)',
    caseSensitive: false,
    unicode: true);

/// „10 Stück“, „10 frische Eier“, „6er Pack“, „Eier 10er“. Beutel oder Kapseln fehlen: Die nimmt
/// niemand einzeln aus dem Bestand.
final _counted = RegExp(
    r'(?<![\p{L}\p{N}_.,])([0-9]{1,4})(?:'
    r'\s*(?:stücke?|stueck|stck|stk|pcs|pieces?|eggs|œufs|oeufs|flaschen|dosen|'
    r'(?:[a-zäöüß][\p{L}\p{N}_-]*-|[a-zäöüß]{3,}|(?:bio|frische|braune|weiße|bunte|kleine|große|(?:hart)?gekochte)\s)?eier)'
    r'(?![\p{L}\p{N}_-])'
    r'|\s*st\.?(?=\s*(?:$|[,;)]))'
    r'|\s*er(?:[\s-]*(?:pack|packung|karton|kiste|kasten|träger|tray|eier)' '$_noWord'
    r'|(?=\s*(?:$|[,;)]))))',
    caseSensitive: false,
    unicode: true);

/// Liest aus Texten wie „6 x 1,5 l“ oder „10 Stück“, wie viel in der Packung ist. null, wenn dort
/// keine eindeutige Zahl über 1 steht. Die Texte kommen von außen und können beliebig lang sein.
int? piecesIn(Iterable<String?> texts) {
  for (final long in texts.nonNulls) {
    var text = long.length > 300 ? long.substring(0, 300) : long;
    final found = <int>{};
    for (final match in _times.allMatches(text)) {
      var pieces = RegExp('[0-9]+').allMatches(match[1]!).fold(1, (product, n) => product * int.parse(n[0]!));
      // „2 x 10 Stück“ sind 20.
      if (_counted.matchAsPrefix(text.substring(match.end)) case final counted?) {
        pieces *= int.parse(counted[1]!);
        text = text.replaceRange(match.end, match.end + counted.end, ' ' * counted.end);
      }
      found.add(pieces);
    }
    found
      ..addAll([for (final match in _counted.allMatches(text)) int.parse(match[1]!)])
      ..removeWhere((n) => n <= 1 || n > maxQuantity);
    if (found.length == 1) return found.single;
  }
  return null;
}
