import 'package:flutter/material.dart';

import '../models/brand.dart';
import '../services/inventory_service.dart';
import 'widgets/tab_loader.dart';

/// Alles, was abgelaufen ist oder in den nächsten 14 Tagen abläuft.
class ExpiringListPage extends StatelessWidget {
  final bool active;
  const ExpiringListPage({super.key, required this.active});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bald ablaufend')),
      body: TabLoader(
        active: active,
        load: () async => (await InventoryService().getInventory())
            .where((e) => e.expirationDate != null && daysUntil(e.expirationDate!) <= 14)
            .toList(),
        builder: (context, entries, _) => entries.isEmpty
            ? const EmptyHint('In den nächsten 14 Tagen läuft nichts ab.')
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
              ),
      ),
    );
  }
}
