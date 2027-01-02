import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_language.dart';
import '../core/app_theme.dart';
import '../models/dashboard_metrics.dart';
import '../models/recipe_needs.dart';
import '../models/shopping_item.dart';
import '../models/storage_location.dart';
import '../services/api_config.dart';
import '../services/dashboard_service.dart';
import '../services/foodstock_api_client.dart';
import '../services/maintenance_service.dart';
import '../services/maintenance_setting.dart';
import '../services/offline_cache.dart';
import '../services/outbox.dart';
import '../services/product_service.dart';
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

/// Was auf „Start“ steht. Ohne Verbindung ist null, was das Handy nicht weiß, und das Feld fehlt.
typedef _Overview = ({
  int? units,
  ({int expired, int urgent, int soon})? expiring,
  int? shopping,
  MaintenanceMetrics? maintenance,
  List<StorageLocation>? locations,
  RecipeNeeds? needs, // nur mit Verbindung, den Text für die KI schreibt der Server
});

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
    final m = await DashboardService().loadMetrics(), e = m.expiring;
    return (
      units: m.inventoryUnits,
      expiring: (expired: e.expired, urgent: e.urgent, soon: e.soon),
      shopping: m.shoppingItems,
      maintenance: m.maintenance,
      locations: await _loadLocations(),
      needs: await RecipeNeeds.load(),
    );
  }

  /// Dieselben Zahlen aus dem, was auf dem Handy gemerkt ist, gerechnet wie beim Server und mit
  /// dem, was noch wartet. Als Stand gilt der älteste Teil.
  Future<(_Overview, DateTime)?> _offline() async {
    await MaintenanceSetting.load();
    final stock = await OfflineCache.readInventory(), list = await OfflineCache.readShopping();
    final locations = await OfflineCache.readLocations();
    final tasks = MaintenanceSetting.enabled.value ? await OfflineCache.readMaintenance() : null;
    final times = [?stock?.$2, ?list?.$2, ?tasks?.$2, ?locations?.$2];
    if (times.isEmpty) return null;
    final outbox = Outbox(), marks = outbox.marks;
    final packages = stock == null ? null : stockAfter(stock.$1, outbox.waiting);
    int within(ExpiryRange range) => packages!.where(range.contains).length;
    int due(int from, int to) => tasks!.$1.map((t) => t.dueDate).nonNulls.map(daysUntil).where((d) => d >= from && d <= to).length;
    return (
      (
        units: packages?.fold(0, (sum, e) => sum + e.quantity),
        expiring: packages == null
            ? null
            : (
                expired: within(ExpiryRange.expired),
                urgent: within(ExpiryRange.urgent),
                soon: within(ExpiryRange.soon),
              ),
        shopping: list?.$1.where((i) => !ShoppingItem.isDone(marks[i.productId]?.listStatus ?? i.status)).length,
        maintenance: tasks == null ? null : MaintenanceMetrics(due: due(-1 << 31, 0), soon: due(1, 7)),
        locations: locations?.$1,
        needs: null,
      ),
      times.reduce((a, b) => a.isBefore(b) ? a : b),
    );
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
      message = l10n.promptCopied;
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
                offline: _offline,
                builder: (context, data, _) => _fields(data),
              ),
            ),
          ],
        ),
      );

  Widget _fields(_Overview data) {
    final (:units, :expiring, :shopping, :maintenance, :locations, :needs) = data;
    final online = needs != null, colors = StatusColors.of(context);
    void open(ExpiryRange range) => _open(ExpiringListPage(range: range));
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      children: [
        if (units != null) _field(l10n.foodTotal, units, Icons.inventory_2, Colors.blue, widget.onStock),
        if (expiring != null) ...[
          _field(l10n.expired, expiring.expired, Icons.warning, colors.expired, () => open(ExpiryRange.expired)),
          _field(l10n.urgentDays, expiring.urgent, Icons.access_time, colors.urgent, () => open(ExpiryRange.urgent)),
          _field(l10n.soonDays, expiring.soon, Icons.schedule, colors.soon, () => open(ExpiryRange.soon)),
        ],
        if (shopping != null)
          _field(l10n.shoppingList, shopping, Icons.shopping_cart, colors.good,
              () => _open(const ShoppingListPage())),
        if (maintenance case final tasks?)
          ValueListenableBuilder(
            valueListenable: MaintenanceSetting.enabled,
            builder: (_, shown, _) => shown
                ? _field(l10n.maintenance, tasks.due, Icons.build_outlined, tasks.due > 0 ? colors.urgent : colors.good,
                    () => _open(const MaintenancePage()),
                    details: tasks.soon > 0 ? l10n.tasksSoon(n: tasks.soon) : '')
                : const SizedBox.shrink(),
          ),
        if (online || locations != null)
          _field(l10n.storageLocations, locations?.length, Icons.location_on, Colors.blueGrey,
              () => _open(const LocationsPage()),
              details: locations?.map((l) => l.name).join(', ') ?? l10n.notLoaded),
        if (needs != null)
          Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: const Icon(Icons.restaurant_menu, size: 32),
              title: Text(l10n.recipeIdeas),
              subtitle: Text([l10n.copyStockForAi, if (needs.summary.isNotEmpty) needs.summary].join('\n'),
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
