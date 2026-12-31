import 'package:flutter/material.dart';

import '../services/dashboard_service.dart';
import 'widgets/tab_loader.dart';

class HomePage extends StatelessWidget {
  final bool active;
  final VoidCallback onScan;
  const HomePage({super.key, required this.active, required this.onScan});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('FoodStock')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: onScan,
        icon: const Icon(Icons.qr_code_scanner),
        label: const Text('Scannen'),
      ),
      body: TabLoader(
        active: active,
        load: DashboardService().loadMetrics,
        builder: (context, m, _) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            _metric(context, 'Lebensmittel gesamt', m.inventoryUnits, Icons.inventory_2, Colors.blue),
            _metric(context, 'Abgelaufen', m.expiring.expired, Icons.warning, Colors.red.shade900),
            _metric(context, 'Dringend (bis 3 Tage)', m.expiring.urgent, Icons.access_time, Colors.red),
            _metric(context, 'Bald (bis 7 Tage)', m.expiring.soon, Icons.schedule, Colors.orange.shade800),
            _metric(context, 'Einkaufsliste', m.shoppingItems, Icons.shopping_cart, Colors.green),
          ],
        ),
      ),
    );
  }

  Widget _metric(BuildContext context, String label, int value, IconData icon, Color color) => Card(
        child: ListTile(
          leading: Icon(icon, color: color, size: 40),
          title: Text('$value', style: Theme.of(context).textTheme.headlineMedium),
          subtitle: Text(label),
        ),
      );
}
