import 'package:flutter/material.dart';
import '../services/dashboard_service.dart';
import '../models/dashboard_metrics.dart';

class HomePage extends StatefulWidget {
  final VoidCallback onLogout;

  const HomePage({super.key, required this.onLogout});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _svc = DashboardService();
  DashboardMetrics? _metrics;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    final m = await _svc.loadMetrics();
    if (mounted) {
      setState(() { _metrics = m; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('FoodStock'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
          IconButton(icon: const Icon(Icons.logout), onPressed: widget.onLogout),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return Center(child: Text(_error!));
    if (_metrics == null) return const Center(child: Text('Keine Daten'));

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _metricCard(
            'Lebensmittel gesamt',
            '${_metrics!.inventoryUnits}',
            Icons.inventory_2,
            Colors.blue,
          ),
          _metricCard(
            'Abgelaufen',
            '${_metrics!.expiring.expired}',
            Icons.warning,
            Colors.red,
          ),
          _metricCard(
            'Bald ablaufend (dringend)',
            '${_metrics!.expiring.urgent}',
            Icons.access_time,
            Colors.orange,
          ),
          _metricCard(
            'Bald ablaufend (bald)',
            '${_metrics!.expiring.soon}',
            Icons.schedule,
            Colors.amber,
          ),
          _metricCard(
            'Einkaufsliste',
            '${_metrics!.shoppingItems}',
            Icons.shopping_cart,
            Colors.green,
          ),
        ],
      ),
    );
  }

  Widget _metricCard(String label, String value, IconData icon, Color color) {
    return Card(
      child: ListTile(
        leading: Icon(icon, color: color, size: 40),
        title: Text(value, style: Theme.of(context).textTheme.headlineMedium),
        subtitle: Text(label),
      ),
    );
  }
}
