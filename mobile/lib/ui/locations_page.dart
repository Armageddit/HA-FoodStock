import 'package:flutter/material.dart';

import '../core/app_language.dart';
import '../models/storage_location.dart';
import '../services/auth_service.dart';
import '../services/foodstock_api_client.dart';
import '../services/offline_cache.dart';
import '../services/storage_location_service.dart';
import 'widgets/admin_only.dart';
import 'widgets/dialogs.dart';
import 'widgets/tab_loader.dart';

/// Lagerorte ansehen. Anlegen, umbenennen und entfernen können nur Administratoren.
class LocationsPage extends StatefulWidget {
  const LocationsPage({super.key});
  @override
  State<LocationsPage> createState() => _LocationsPageState();
}

class _LocationsPageState extends State<LocationsPage> {
  final _service = StorageLocationService();
  final _changed = ValueNotifier(0);

  @override
  void dispose() {
    _changed.dispose();
    super.dispose();
  }

  /// Mit der Rolle, denn sie kann sich seit der Anmeldung geändert haben.
  Future<List<StorageLocation>> _load() async {
    final role = _loadRole();
    final locations = await _service.getLocations();
    await role;
    return locations;
  }

  Future<void> _loadRole() async {
    try {
      await AuthService().loadUser();
    } on FoodStockApiException catch (_) {
      // Dann bleibt der bisherige Stand. Den Fehler melden schon die Lagerorte.
    }
  }

  Future<void> _change(Future<void> Function() action, String done) async {
    final messenger = ScaffoldMessenger.of(context);
    String message = done;
    try {
      await action();
    } on FoodStockApiException catch (e) {
      message = e.message;
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
    if (mounted) _changed.value++;
  }

  Future<void> _add() async {
    final name = await askForName(context, title: l10n.newLocation);
    if (name != null) await _change(() => _service.create(name), l10n.locationCreated);
  }

  Future<void> _rename(StorageLocation l) async {
    final name = await askForName(context, title: l10n.renameLocation, initial: l.name);
    if (name != null && name != l.name) await _change(() => _service.rename(l.id, name), l10n.locationRenamed);
  }

  Future<void> _remove(StorageLocation l) async {
    if (await confirm(
        context, l10n.removeLocationQuestion(name: l.name), l10n.removeLocationHint, l10n.remove)) {
      await _change(() => _service.remove(l.id), l10n.locationRemoved);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(l10n.storageLocations)),
        floatingActionButton: AdminOnly(
          child: FloatingActionButton.extended(
            onPressed: _add,
            icon: const Icon(Icons.add),
            label: Text(l10n.add),
          ),
        ),
        body: TabLoader(
          active: true,
          load: _load,
          offline: OfflineCache.readLocations,
          reloadOn: _changed,
          builder: (context, locations, _) => locations.isEmpty
              ? EmptyHint(l10n.noLocations)
              : ValueListenableBuilder(
                  valueListenable: AuthService.user,
                  builder: (context, _, _) => ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 96),
                    children: [for (final l in locations) _row(l)],
                  ),
                ),
        ),
      );

  Widget _row(StorageLocation l) => ListTile(
        leading: const Icon(Icons.location_on_outlined),
        title: Text(l.name),
        trailing: AuthService.isAdmin
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: l10n.renameItem(name: l.name),
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _rename(l),
                  ),
                  IconButton(
                    tooltip: l10n.removeItem(name: l.name),
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _remove(l),
                  ),
                ],
              )
            : null,
      );
}
