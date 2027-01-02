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
