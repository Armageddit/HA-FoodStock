import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../core/app_language.dart';
import '../models/brand.dart';
import '../models/inventory_entry.dart';
import '../models/pending_booking.dart';
import '../models/storage_location.dart';
import '../services/api_config.dart';
import '../services/foodstock_api_client.dart';
import '../services/inventory_service.dart';
import '../services/new_product_images.dart';
import '../services/offline_cache.dart';
import '../services/outbox.dart';
import '../services/server_version.dart';
import '../services/storage_location_service.dart';
import 'stock_filter.dart';
import 'widgets/product_image.dart';
import 'widgets/stock_filter_sheet.dart';
import 'widgets/tab_loader.dart';
import 'widgets/waiting_bookings.dart';

/// Bestand, nach Produkt gruppiert, mit allen Chargen.
class InventoryListPage extends StatefulWidget {
  final bool active;
  const InventoryListPage({super.key, required this.active});
  @override
  State<InventoryListPage> createState() => _InventoryListPageState();
}

typedef _Stock = (
  List<InventoryEntry>,
  List<StorageLocation>,
  Map<int, String> images,

  /// Barcodes wartender Buchungen nach `stockId`. Ein Produkt, das der Server
  /// noch nicht kennt, ist nur darüber zu finden. Beim Antippen kann es schon
  /// angelegt sein, dann hat es dort eine andere Nummer.
  Map<int, String> barcodes,
);

class _InventoryListPageState extends State<InventoryListPage> {
  final _outbox = Outbox();
  late final _changes = Listenable.merge([_outbox.changed, ImageQueue().changed]);
  String _search = '';

  /// Gilt, solange die App läuft. Gespeichert könnte er später Packungen verstecken.
  StockFilter _filter = const StockFilter();
  _Stock _stock = const ([], [], {}, {}); // was gerade zu sehen ist
  final _stockChanges = ValueNotifier(0); // für die offene Filterauswahl

  @override
  void dispose() {
    _stockChanges.dispose();
    super.dispose();
  }
  final _booking = <int>{};

  Future<_Stock> _load() async {
    final version = ServerVersion.refresh();
    final stock = await InventoryService().getInventory();
    final locations = await StorageLocationService().getLocations();
    await version;
    return _withWaiting(stock, locations, await OfflineCache.readImageVersions());
  }

  _Stock _withWaiting(List<InventoryEntry> stock, List<StorageLocation> locations, Map<int, String> images) {
    final waiting = _outbox.waiting;
    return (stockAfter(stock, waiting), locations, images, {for (final b in waiting) b.stockId: ?b.barcode});
  }

  Future<(_Stock, DateTime)?> _offline() async {
    final saved = await OfflineCache.readInventory();
    if (saved == null) return null;
    final locations = (await OfflineCache.readLocations())?.$1 ?? const <StorageLocation>[];
    await ServerVersion.load();
    final images = await OfflineCache.readImageVersions();
    return (_withWaiting(saved.$1, locations, images), saved.$2);
  }

  /// [exact] nimmt aus genau dieser Packung, sonst aus der zuerst ablaufenden.
  Future<void> _consume(InventoryEntry entry, String? barcode, Future<void> Function() reload,
      {String? place, bool exact = false}) async {
    final id = entry.productId;
    setState(() => _booking.add(id));
    String message = l10n.usedOne(amount: amountText(1, entry.unit), title: _title(entry));
    try {
      final result = await _outbox.book(PendingBooking(
        server: ApiConfig.baseUrl,
        createdAt: DateTime.now(),
        takeId: const Uuid().v4(),
        // Negativ: Das Produkt wartet selbst noch darauf, angelegt zu werden.
        productId: id < 0 ? null : id,
        // Geht das Produkt inzwischen in einem anderen auf, ist es dort nur darüber zu finden.
        barcode: barcode ?? await OfflineCache.barcodeOf(id, ApiConfig.baseUrl),
        name: entry.productName,
        brand: entry.manufacturer,
        quantity: 1,
        inventoryId: exact ? entry.id : null,
        packageText: exact ? packageText(entry, place) : null,
      ));
      final reloaded = reload();
      if (result == BookingResult.queued) {
        message = l10n.savedForLater(message: message);
      } else {
        await reloaded;
      }
    } on FoodStockApiException catch (e) {
      message = e.message;
      if (e.statusCode == 404 || e.statusCode == 409) await reload(); // Die Packung gibt es so nicht mehr.
    }
    if (!mounted) return;
    setState(() => _booking.remove(id));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(l10n.stock)),
      body: Column(
        children: [
          SearchField(
            onChanged: (v) => setState(() => _search = v),
            action: ListenableBuilder(
              listenable: _stockChanges,
              builder: (context, _) {
                final count = _filter.known(_names(_stock)).count;
                return IconButton(
                  tooltip: l10n.filterAndSort,
                  onPressed: _openFilter,
                  icon: Badge(isLabelVisible: count > 0, label: Text('$count'), child: const Icon(Icons.filter_list)),
                );
              },
            ),
          ),
          const WaitingBookings(),
          Expanded(
            child: TabLoader(
              active: widget.active,
              load: _load,
              offline: _offline,
              reloadOn: _changes,
              builder: (context, data, reload) {
                if (!identical(data.$1, _stock.$1)) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) _stockChanges.value++;
                  });
                }
                return _list(_stock = data, reload);
              },
            ),
          ),
        ],
      ),
    );
  }

  static String _title(InventoryEntry e) => brandedName(e.productName, e.manufacturer);
  static Map<int, String> _names(_Stock stock) => {for (final l in stock.$2) l.id: l.name};

  Future<void> _openFilter() {
    FocusScope.of(context).unfocus();
    return showStockFilter(
      context,
      filter: _filter.known(_names(_stock)),
      changes: _stockChanges,
      places: () => _names(_stock),
      hasAdded: () => _stock.$1.any((e) => e.isStored && e.added != null),
      count: (filter) => filter.known(_names(_stock)).apply(_stock.$1, _names(_stock), _search).length,
      onChanged: (filter) => setState(() => _filter = filter),
    );
  }

  /// Was gerade gefiltert ist. So fällt auf, dass etwas fehlt, und es lässt sich
  /// einzeln aufheben. Nur eine Zeile, damit Platz für die Liste bleibt.
  Widget _activeFilters(StockFilter filter, Map<int, String> names) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
        child: Row(
          spacing: 8,
          children: [
            for (final (text, without) in [
              if (filter.places.isNotEmpty)
                (
                  filter.places.length == 1
                      ? names[filter.places.single] ?? l10n.noLocation
                      : l10n.locations(n: filter.places.length),
                  filter.withPlaces(const {}),
                ),
              if (filter.expiry case final rule?) (l10n.filterExpiry(rule: rule.label), filter.withExpiry(null)),
              if (filter.added case final rule?) (l10n.filterStored(rule: rule.label), filter.withAdded(null)),
            ])
              InputChip(
                // Ein langer Name soll die übrigen Filter nicht aus dem Bild schieben.
                label: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.6),
                  child: Text(text, overflow: TextOverflow.ellipsis),
                ),
                deleteButtonTooltipMessage: l10n.removeFilter,
                onPressed: _openFilter,
                onDeleted: () => setState(() => _filter = without),
              ),
          ],
        ),
      );

  Widget _list(_Stock stock, Future<void> Function() reload) {
    final (entries, _, images, barcodes) = stock;
    final names = _names(stock), filter = _filter.known(names);
    final choice = ServerVersion.isRecent;
    final products = filter.apply(entries, names, _search);
    final Widget list = products.isEmpty
        ? EmptyHint(entries.isEmpty ? l10n.nothingStored : l10n.noMatch)
        : _products(products, names, images, barcodes, choice, reload);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (filter.count > 0) _activeFilters(filter, names),
        Expanded(key: const ValueKey('list'), child: list), // behält beim Filtern seine Stelle
      ],
    );
  }

  Widget _products(List<({List<InventoryEntry> shown, List<InventoryEntry> all})> products, Map<int, String> names,
      Map<int, String> images, Map<int, String> barcodes, bool choice, Future<void> Function() reload) {
    int sum(List<InventoryEntry> batches) => batches.fold(0, (sum, e) => sum + e.quantity);
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: products.length,
      itemBuilder: (context, i) {
        final (shown: batches, :all) = products[i];
        final first = batches.first; // frühestes MHD, das Backend sortiert danach
        final barcode = barcodes[first.productId];
        final total = amountText(sum(all), first.unit);
        final amount =
            batches.length == all.length ? total : l10n.amountOf(part: sum(batches), amount: total);
        return ExpansionTile(
          key: PageStorageKey(first.productId),
          leading: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [
              Icon(Icons.circle, size: 14, color: expiryColor(context, first.expirationDate)),
              ProductImage(first.productId, images[first.productId]),
            ],
          ),
          title: Text(_title(first)),
          subtitle: Text('$amount, ${expiryText(first.expirationDate)}'),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          children: [
            for (final e in batches)
              _batch(e, names[e.storageLocationId], barcode, choice ? reload : null, first: e == all.first),
            // Ein älterer Server nimmt immer die zuerst ablaufende, auch wenn sie ausgeblendet ist.
            if (!choice && first == all.first)
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.tonalIcon(
                  onPressed: _booking.contains(first.productId) ? null : () => _consume(first, barcode, reload),
                  icon: const Icon(Icons.restaurant),
                  label: Text(l10n.useOne),
                ),
              ),
          ],
        );
      },
    );
  }

  /// Eine Packung. Mit [reload] lässt sich genau aus ihr etwas verbrauchen.
  ///
  /// Eine, die noch auf den Server wartet, hat keine Nummer. Als [first] trifft
  /// es sie trotzdem, weil der Server die zuerst ablaufende nimmt.
  Widget _batch(InventoryEntry e, String? place, String? barcode, Future<void> Function()? reload,
          {required bool first}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${e.quantity} × ${expiryText(e.expirationDate)}'),
                  if (place != null || e.added != null)
                    Text([?place, if (e.added case final day?) l10n.storedOn(date: formatDate(day))].join(', '),
                        style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            if (reload != null)
              e.isStored || first
                  ? FilledButton.tonal(
                      style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12)),
                      onPressed: _booking.contains(e.productId)
                          ? null
                          : () => _consume(e, barcode, reload, place: place, exact: e.isStored),
                      child: Text(l10n.useOne),
                    )
                  : Text(l10n.stillWaiting, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      );
}

class SearchField extends StatelessWidget {
  final ValueChanged<String> onChanged;
  final Widget? action; // Knopf rechts daneben
  const SearchField({super.key, required this.onChanged, this.action});
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(16, 0, action == null ? 16 : 8, 8),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                onChanged: (v) => onChanged(v.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText: l10n.search,
                  prefixIcon: const Icon(Icons.search),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            ?action,
          ],
        ),
      );
}
