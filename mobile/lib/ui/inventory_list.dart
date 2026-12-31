import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/brand.dart';
import '../models/inventory_entry.dart';
import '../models/storage_location.dart';
import '../services/foodstock_api_client.dart';
import '../services/inventory_service.dart';
import '../services/storage_location_service.dart';
import 'widgets/tab_loader.dart';

/// Bestand, nach Produkt gruppiert, mit allen Chargen.
class InventoryListPage extends StatefulWidget {
  final bool active;
  const InventoryListPage({super.key, required this.active});
  @override
  State<InventoryListPage> createState() => _InventoryListPageState();
}

class _InventoryListPageState extends State<InventoryListPage> {
  final _inventory = InventoryService();
  String _search = '';
  final _booking = <int>{};

  /// Buchungen mit unklarem Ausgang behalten ihre ID, damit ein zweiter Versuch
  /// nicht doppelt bucht.
  final _pendingIds = <int, String>{};

  Future<(List<InventoryEntry>, List<StorageLocation>)> _load() async =>
      (await _inventory.getInventory(), await StorageLocationService().getLocations());

  Future<void> _consume(InventoryEntry entry, Future<void> Function() reload) async {
    final id = entry.productId;
    setState(() => _booking.add(id));
    String message;
    try {
      await _inventory.consume(
        productId: id,
        quantity: 1,
        operationId: _pendingIds.putIfAbsent(id, const Uuid().v4),
      );
      _pendingIds.remove(id);
      message = '1 ${entry.unit} ${_title(entry)} verbraucht';
      await reload();
    } on FoodStockApiException catch (e) {
      if (!e.isOffline) _pendingIds.remove(id);
      message = e.message;
    }
    if (!mounted) return;
    setState(() => _booking.remove(id));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bestand')),
      body: Column(
        children: [
          SearchField(onChanged: (v) => setState(() => _search = v)),
          Expanded(
            child: TabLoader(
              active: widget.active,
              load: _load,
              builder: (context, data, reload) => _list(data.$1, data.$2, reload),
            ),
          ),
        ],
      ),
    );
  }

  static String _title(InventoryEntry e) => brandedName(e.productName, e.manufacturer);

  Widget _list(List<InventoryEntry> entries, List<StorageLocation> locations, Future<void> Function() reload) {
    final names = {for (final l in locations) l.id: l.name};
    final groups = <int, List<InventoryEntry>>{};
    for (final e in entries) {
      if (_title(e).toLowerCase().contains(_search)) groups.putIfAbsent(e.productId, () => []).add(e);
    }
    if (groups.isEmpty) return EmptyHint(_search.isEmpty ? 'Noch nichts eingelagert.' : 'Kein Treffer.');
    final products = groups.values.toList()
      ..sort((a, b) => _title(a.first).toLowerCase().compareTo(_title(b.first).toLowerCase()));

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: products.length,
      itemBuilder: (context, i) {
        final batches = products[i];
        final first = batches.first; // frühestes MHD, das Backend sortiert danach
        final total = batches.fold(0, (sum, e) => sum + e.quantity);
        return ExpansionTile(
          key: PageStorageKey(first.productId),
          leading: Icon(Icons.circle, size: 14, color: expiryColor(context, first.expirationDate)),
          title: Text(_title(first)),
          subtitle: Text('$total ${first.unit}, ${expiryText(first.expirationDate)}'),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          children: [
            for (final e in batches)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(child: Text('${e.quantity} × ${expiryText(e.expirationDate)}')),
                    Text(names[e.storageLocationId] ?? ''),
                  ],
                ),
              ),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                onPressed: _booking.contains(first.productId) ? null : () => _consume(first, reload),
                icon: const Icon(Icons.restaurant),
                label: const Text('1 verbraucht'),
              ),
            ),
          ],
        );
      },
    );
  }
}

class SearchField extends StatelessWidget {
  final ValueChanged<String> onChanged;
  const SearchField({super.key, required this.onChanged});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: TextField(
          onChanged: (v) => onChanged(v.trim().toLowerCase()),
          decoration: const InputDecoration(
            hintText: 'Suchen',
            prefixIcon: Icon(Icons.search),
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
      );
}
