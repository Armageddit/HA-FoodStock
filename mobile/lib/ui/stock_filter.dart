import '../core/app_language.dart';
import '../models/brand.dart';
import '../models/inventory_entry.dart';
import 'widgets/tab_loader.dart' show daysUntil, formatDate;

/// Eine Bedingung an ein Datum. „Heute“ ist immer der aktuelle Tag, auch wenn
/// die App über Nacht offen bleibt.
class DateRule {
  final String Function() _label;
  String get label => _label();
  final bool Function(DateTime? date) matches;
  const DateRule._(this._label, this.matches);

  /// Tage ab heute, Vergangenes ist negativ. [from] und [to] zählen mit, null heißt offen.
  DateRule.days(String Function() label, {int? from, int? to})
      : this._(label, (date) {
          if (date == null) return false;
          final days = daysUntil(date);
          return (from == null || days >= from) && (to == null || days <= to);
        });

  /// Beide Tage zählen mit.
  DateRule.between(DateTime from, DateTime to)
      : this._(() => '${formatDate(from)} – ${formatDate(to)}', (date) {
          return date != null && daysUntil(date, now: from) >= 0 && daysUntil(date, now: to) <= 0;
        });

  static final expiry = [
    DateRule.days(() => l10n.expired, to: -1),
    for (final n in [3, 7, 30]) DateRule.days(() => l10n.nextDays(n: n), from: 0, to: n),
    DateRule._(() => l10n.withoutDate, (date) => date == null),
  ];

  static final added = [
    DateRule.days(() => l10n.today, from: 0),
    for (final n in [7, 30]) DateRule.days(() => l10n.lastDays(n: n), from: -n),
    DateRule.days(() => l10n.olderThanDays(n: 30), to: -31),
  ];
}

enum StockOrder {
  name,
  expiry,
  added;

  String get label => switch (this) {
        name => l10n.name,
        expiry => l10n.expiryDate,
        added => l10n.lastStored,
      };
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
      final product = products.putIfAbsent(e.productId, () => (shown: [], all: []));
      product.all.add(e);
      if (_title(e).contains(search) && matches(e, names)) product.shown.add(e);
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
