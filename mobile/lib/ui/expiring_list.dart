import 'package:flutter/material.dart';

import '../core/app_language.dart';
import '../models/brand.dart';
import '../models/inventory_entry.dart';
import '../services/inventory_service.dart';
import '../services/offline_cache.dart';
import '../services/outbox.dart';
import 'widgets/tab_loader.dart';

/// Zeiträume wie auf der Startseite, in Tagen bis zum MHD.
enum ExpiryRange {
  all(null, 14),
  expired(null, -1),
  urgent(0, 3),
  soon(4, 7);

  final int? from;
  final int to;
  const ExpiryRange(this.from, this.to);

  String get label => switch (this) {
        all => l10n.all,
        expired => l10n.expired,
        urgent => l10n.urgent,
        soon => l10n.soon,
      };

  /// Steht da, wenn es nichts zu zeigen gibt.
  String get empty => switch (this) {
        all => l10n.nothingExpiring,
        expired => l10n.nothingExpired,
        urgent => l10n.nothingUrgent,
        soon => l10n.nothingSoon,
      };

  bool contains(InventoryEntry e) {
    if (e.expirationDate == null) return false;
    final days = daysUntil(e.expirationDate!);
    return days <= to && (from == null || days >= from!);
  }
}

/// Alles, was abgelaufen ist oder in den nächsten 14 Tagen abläuft.
class ExpiringListPage extends StatefulWidget {
  final ExpiryRange range;
  const ExpiringListPage({super.key, this.range = ExpiryRange.all});
  @override
  State<ExpiringListPage> createState() => _ExpiringListPageState();
}

class _ExpiringListPageState extends State<ExpiringListPage> {
  final _outbox = Outbox();
  late ExpiryRange _range = widget.range;

  /// Wie unter „Bestand“ sind wartende Buchungen schon eingerechnet.
  Future<List<InventoryEntry>> _load() async => stockAfter(await InventoryService().getInventory(), _outbox.waiting);

  Future<(List<InventoryEntry>, DateTime)?> _offline() async {
    final saved = await OfflineCache.readInventory();
    return saved == null ? null : (stockAfter(saved.$1, _outbox.waiting), saved.$2);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(l10n.expiry)),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Wrap(
                spacing: 4,
                children: [
                  for (final r in ExpiryRange.values)
                    ChoiceChip(
                      label: Text(r.label),
                      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                      showCheckmark: false,
                      selected: r == _range,
                      onSelected: (_) => setState(() => _range = r),
                    ),
                ],
              ),
            ),
            Expanded(
              child: TabLoader(
                active: true,
                load: _load,
                offline: _offline,
                reloadOn: _outbox.changed,
                builder: (context, stock, _) => _list(stock.where(_range.contains).toList()),
              ),
            ),
          ],
        ),
      );

  Widget _list(List<InventoryEntry> entries) => entries.isEmpty
      ? EmptyHint(_range.empty)
      : ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: entries.length,
          itemBuilder: (context, i) {
            final e = entries[i];
            final color = expiryColor(context, e.expirationDate);
            return ListTile(
              leading: Icon(Icons.schedule, color: color),
              title: Text(brandedName(e.productName, e.manufacturer)),
              subtitle: Text(expiryText(e.expirationDate), style: TextStyle(color: color)),
              trailing: Text(amountText(e.quantity, e.unit)),
            );
          },
        );
}
