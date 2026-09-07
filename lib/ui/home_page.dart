import 'package:flutter/material.dart';
import '../services/dashboard_service.dart';
import '../services/foodstock_api_client.dart';
import '../models/dashboard_metrics.dart';

class HomePage extends StatefulWidget {
  final VoidCallback onLogout;

  const HomePage({super.key, required this.onLogout});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _svc = DashboardService();
  final _api = FoodStockApiClient();
  DashboardMetrics? _metrics;
  bool _loading = true;
  bool _offline = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _offline = false;
    });
    final online = await _api.healthProbe();
    if (!online) {
      if (mounted) {
        setState(() {
          _offline = true;
          _loading = false;
          _metrics = null;
        });
      }
      return;
    }
    final m = await _svc.loadMetrics();
    if (mounted) {
      setState(() {
        _metrics = m;
        _loading = false;
        _offline = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('FoodStock'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_offline) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.wifi_off, size: 64, color: Colors.grey),
              const SizedBox(height: 16),
              const Text('Keine Verbindung zum Server.',
                  style: TextStyle(fontSize: 16), textAlign: TextAlign.center),
              const SizedBox(height: 8),
              const Text('Keine Verbindung zum Server. Bitte Netzwerkverbindung prüfen und anschließend "Erneut versuchen" auswählen.',
                  style: TextStyle(color: Colors.grey), textAlign: TextAlign.center),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: const Text('Erneut versuchen'),
              ),
            ],
          ),
        ),
      );
    }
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
