import '../models/brand.dart';
import '../models/inventory_entry.dart';
import 'widgets/tab_loader.dart' show daysUntil, formatDate;

/// Eine Bedingung an ein Datum. „Heute“ ist immer der aktuelle Tag, auch wenn
/// die App über Nacht offen bleibt.
class DateRule {
  final String label;
  final bool Function(DateTime? date) matches;
  const DateRule._(this.label, this.matches);

  /// Tage ab heute, Vergangenes ist negativ. [from] und [to] zählen mit, null heißt offen.
  DateRule.days(String label, {int? from, int? to})
      : this._(label, (date) {
          if (date == null) return false;
          final days = daysUntil(date);
          return (from == null || days >= from) && (to == null || days <= to);
        });

  /// Beide Tage zählen mit.
  DateRule.between(DateTime from, DateTime to)
      : this._('${formatDate(from)} – ${formatDate(to)}', (date) {
          return date != null && daysUntil(date, now: from) >= 0 && daysUntil(date, now: to) <= 0;
        });

  static final expiry = [
    DateRule.days('Abgelaufen', to: -1),
    DateRule.days('Nächste 3 Tage', from: 0, to: 3),
    DateRule.days('Nächste 7 Tage', from: 0, to: 7),
    DateRule.days('Nächste 30 Tage', from: 0, to: 30),
    DateRule._('Ohne MHD', (date) => date == null),
  ];

  static final added = [
    DateRule.days('Heute', from: 0),
    DateRule.days('Letzte 7 Tage', from: -7),
    DateRule.days('Letzte 30 Tage', from: -30),
    DateRule.days('Vor mehr als 30 Tagen', to: -31),
  ];
}

enum StockOrder {
  name('Name'),
  expiry('Ablaufdatum'),
  added('Zuletzt eingelagert');

  final String label;
  const StockOrder(this.label);
}

/// Welche Packungen „Bestand“ zeigt und in welcher Reihenfolge.
class StockFilter {
  /// Nummern der Lagerorte, null steht für „ohne Lagerort“. Leer heißt alle.
  final Set<int?> places;
  final DateRule? expiry, added;
  final StockOrder order;
  const StockFilter({this.places = const {}, this.expiry, this.added, this.order = StockOrder.name});

  StockFilter withPlaces(Set<int?> places) => StockFilter(places: places, expiry: expiry, added: added, order: order);
  StockFilter withExpiry(DateRule? expiry) => StockFilter(places: places, expiry: expiry, added: added, order: order);
  StockFilter withAdded(DateRule? added) => StockFilter(places: places, expiry: expiry, added: added, order: order);
  StockFilter withOrder(StockOrder order) => StockFilter(places: places, expiry: expiry, added: added, order: order);

  /// Ohne Lagerorte, die es nicht mehr gibt. Sonst bliebe die Liste grundlos leer.
  StockFilter known(Map<int, String> names) => withPlaces({
        for (final p in places)
          if (p == null || names.containsKey(p)) p,
      });

  int get count => [places.isNotEmpty, expiry != null, added != null].where((on) => on).length;

  /// [names] sind die vorhandenen Lagerorte.
  bool matches(InventoryEntry e, Map<int, String> names) =>
      (places.isEmpty || places.contains(names.containsKey(e.storageLocationId) ? e.storageLocationId : null)) &&
      (expiry?.matches(e.expirationDate) ?? true) &&
      (added?.matches(e.added) ?? true);

  /// Ein Produkt mit den Packungen, die zu [search] und zum Filter passen, und mit
  /// allen, die es davon gibt. Beide sind nach MHD sortiert, so wie [entries].
  List<({List<InventoryEntry> shown, List<InventoryEntry> all})> apply(
      List<InventoryEntry> entries, Map<int, String> names, String search) {
    final products = <int, ({List<InventoryEntry> shown, List<InventoryEntry> all})>{};
    for (final e in entries) {
      if (!_title(e).contains(search)) continue;
      final product = products.putIfAbsent(e.productId, () => (shown: [], all: []));
      product.all.add(e);
      if (matches(e, names)) product.shown.add(e);
    }
    final list = products.values.where((p) => p.shown.isNotEmpty).toList();
    final latest = {
      for (final p in list) p: p.shown.map((e) => e.added).nonNulls.fold<DateTime?>(null, _later),
    };
    return list
      ..sort((a, b) {
        final first = switch (order) {
          StockOrder.name => 0,
          StockOrder.expiry => _compare(a.shown.first.expirationDate, b.shown.first.expirationDate),
          StockOrder.added => -_compare(latest[a], latest[b], none: -1),
        };
        return first != 0 ? first : _title(a.shown.first).compareTo(_title(b.shown.first));
      });
  }

  static String _title(InventoryEntry e) => brandedName(e.productName, e.manufacturer).toLowerCase();
  static DateTime? _later(DateTime? a, DateTime b) => a == null || b.isAfter(a) ? b : a;

  /// Ohne Datum kommt zuletzt, mit [none] -1 zuerst.
  static int _compare(DateTime? a, DateTime? b, {int none = 1}) => switch ((a, b)) {
        (null, null) => 0,
        (null, _) => none,
        (_, null) => -none,
        (final a?, final b?) => a.compareTo(b),
      };
}
