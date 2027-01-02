import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_theme.dart';
import '../models/dashboard_metrics.dart';
import '../models/recipe_needs.dart';
import '../models/storage_location.dart';
import '../services/api_config.dart';
import '../services/dashboard_service.dart';
import '../services/foodstock_api_client.dart';
import '../services/maintenance_service.dart';
import '../services/maintenance_setting.dart';
import '../services/outbox.dart';
import '../services/product_service.dart';
import '../services/server_version.dart';
import '../services/storage_location_service.dart';
import 'expiring_list.dart';
import 'locations_page.dart';
import 'maintenance_page.dart';
import 'shopping_list.dart';
import 'widgets/tab_loader.dart';
import 'widgets/waiting_bookings.dart';

/// Übersicht. Jedes Feld führt zu seiner Liste.
class HomePage extends StatefulWidget {
  final bool active;
  final VoidCallback onStock;
  const HomePage({super.key, required this.active, required this.onStock});
  @override
  State<HomePage> createState() => _HomePageState();
}

typedef _Overview = (DashboardMetrics, List<StorageLocation>?, RecipeNeeds);

class _HomePageState extends State<HomePage> {
  final _returned = ValueNotifier(0);
  late final _reloadOn = Listenable.merge([Outbox().changed, MaintenanceService.changed, _returned]);

  @override
  void dispose() {
    _returned.dispose();
    super.dispose();
  }

  Future<_Overview> _load() async {
    await MaintenanceSetting.load();
    return (await DashboardService().loadMetrics(), await _loadLocations(), await RecipeNeeds.load());
  }

  /// null, wenn nur sie nicht zu laden sind. Die anderen Felder bleiben dann nutzbar.
  Future<List<StorageLocation>?> _loadLocations() async {
    try {
      return await StorageLocationService().getLocations();
    } on FoodStockApiException catch (_) {
      return null;
    }
  }

  /// Auf der geöffneten Seite kann sich etwas geändert haben.
  Future<void> _open(Widget page) async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) _returned.value++;
  }

  Future<void> _copyRecipePrompt() async {
    final messenger = ScaffoldMessenger.of(context);
    String message;
    try {
      final prompt = await ProductService().recipePrompt();
      // Erst jetzt lesen: Während der Server antwortet, kann sich die Auswahl ändern.
      await Clipboard.setData(ClipboardData(text: (await RecipeNeeds.load()).addTo(prompt)));
      message = 'Kopiert. Jetzt in eine KI deiner Wahl einfügen.';
    } on FoodStockApiException catch (e) {
      message = e.message;
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text(ApiConfig.appName)),
        body: Column(
          children: [
            const WaitingBookings(),
            Expanded(
              child: TabLoader(
                active: widget.active,
                load: _load,
                reloadOn: _reloadOn,
                instead: _maintenanceOffline(),
                builder: (context, data, _) => _fields(data),
              ),
            ),
          ],
        ),
      );

  /// Die gemerkten Aufgaben sind sonst nach einem Start ohne Verbindung nicht zu erreichen.
  Widget _maintenanceOffline() => ValueListenableBuilder(
        valueListenable: MaintenanceSetting.enabled,
        builder: (_, shown, _) => shown && ServerVersion.hasMaintenance
            ? Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextButton.icon(
                  onPressed: () => _open(const MaintenancePage()),
                  icon: const Icon(Icons.build_outlined),
                  label: const Text('Wartung'),
                ),
              )
            : const SizedBox.shrink(),
      );

  Widget _fields(_Overview data) {
    final (m, locations, needs) = data;
    final colors = StatusColors.of(context);
    void expiring(ExpiryRange range) => _open(ExpiringListPage(range: range));
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      children: [
        _field('Lebensmittel gesamt', m.inventoryUnits, Icons.inventory_2, Colors.blue, widget.onStock),
        _field('Abgelaufen', m.expiring.expired, Icons.warning, colors.expired, () => expiring(ExpiryRange.expired)),
        _field('Dringend (bis 3 Tage)', m.expiring.urgent, Icons.access_time, colors.urgent,
            () => expiring(ExpiryRange.urgent)),
        _field('Bald (4 bis 7 Tage)', m.expiring.soon, Icons.schedule, colors.soon, () => expiring(ExpiryRange.soon)),
        _field('Einkaufsliste', m.shoppingItems, Icons.shopping_cart, colors.good,
            () => _open(const ShoppingListPage())),
        if (m.maintenance case final tasks?)
          ValueListenableBuilder(
            valueListenable: MaintenanceSetting.enabled,
            builder: (_, shown, _) => shown
                ? _field('Wartung', tasks.due, Icons.build_outlined, tasks.due > 0 ? colors.urgent : colors.good,
                    () => _open(const MaintenancePage()),
                    details: tasks.soon > 0 ? '${tasks.soon} in den nächsten 7 Tagen' : '')
                : const SizedBox.shrink(),
          ),
        _field('Lagerorte', locations?.length, Icons.location_on, Colors.blueGrey, () => _open(const LocationsPage()),
            details: locations?.map((l) => l.name).join(', ') ?? 'Nicht geladen'),
        Card(
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            leading: const Icon(Icons.restaurant_menu, size: 32),
            title: const Text('Rezeptideen'),
            subtitle: Text(['Vorrat für KI kopieren', if (needs.summary.isNotEmpty) needs.summary].join('\n'),
                maxLines: 3, overflow: TextOverflow.ellipsis),
            trailing: const Icon(Icons.copy),
            onTap: _copyRecipePrompt,
          ),
        ),
      ],
    );
  }

  /// Flach, damit alle Felder ohne Scrollen auf ein kleines Handy passen.
  Widget _field(String label, int? value, IconData icon, Color color, VoidCallback onTap, {String details = ''}) => Card(
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.only(left: 16, right: 12),
          leading: Icon(icon, color: color, size: 32),
          title: Text(label),
          subtitle: details.isEmpty ? null : Text(details, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${value ?? '–'}', style: Theme.of(context).textTheme.headlineSmall),
              const Icon(Icons.chevron_right),
            ],
          ),
          onTap: onTap,
        ),
      );
}
