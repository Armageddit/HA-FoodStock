import '../models/inventory_entry.dart';

/// Welche Chargen das Backend bei einer Entnahme von [quantity] verbraucht:
/// frühestes MHD zuerst, Chargen ohne MHD zuletzt.
List<(InventoryEntry entry, int quantity)> fefoPlan(List<InventoryEntry> entries, int quantity) {
  final sorted = [...entries]..sort((a, b) {
      final x = a.expirationDate, y = b.expirationDate;
      if (x == null || y == null) return x == y ? 0 : (x == null ? 1 : -1);
      return x.compareTo(y);
    });
  final plan = <(InventoryEntry, int)>[];
  var open = quantity;
  for (final e in sorted) {
    if (open <= 0) break;
    final take = open < e.quantity ? open : e.quantity;
    if (take > 0) plan.add((e, take));
    open -= take;
  }
  return plan;
}
