import 'package:flutter/material.dart';

import '../models/brand.dart';
import '../models/inventory_entry.dart';
import '../services/inventory_service.dart';
import 'widgets/tab_loader.dart';

/// Zeiträume wie auf der Startseite, in Tagen bis zum MHD.
enum ExpiryRange {
  all('Alle', null, 14, 'In den nächsten 14 Tagen läuft nichts ab.'),
  expired('Abgelaufen', null, -1, 'Nichts ist abgelaufen.'),
  urgent('Dringend', 0, 3, 'Heute und in den nächsten 3 Tagen läuft nichts ab.'),
  soon('Bald', 4, 7, 'In 4 bis 7 Tagen läuft nichts ab.');

  final String label, empty;
  final int? from;
  final int to;
  const ExpiryRange(this.label, this.from, this.to, this.empty);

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
  late ExpiryRange _range = widget.range;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Ablauf')),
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
                load: InventoryService().getInventory,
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
              trailing: Text('${e.quantity} ${e.unit}'),
            );
          },
        );
}
