import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_theme.dart';
import '../core/app_version.dart';
import '../models/storage_location.dart';
import '../models/user.dart';
import '../services/api_config.dart';
import '../services/auth_service.dart';
import '../services/foodstock_api_client.dart';
import '../services/outbox.dart';
import '../services/storage_location_service.dart';
import 'history_page.dart';
import 'ocr_testbench_page.dart';
import 'users_page.dart';
import 'widgets/dialogs.dart';
import 'widgets/server_address.dart';
import 'widgets/waiting_bookings.dart' show keptBookings;

class SettingsPage extends StatefulWidget {
  final bool active;
  final VoidCallback onLogout;
  const SettingsPage({super.key, required this.active, required this.onLogout});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _service = StorageLocationService();
  final _form = GlobalKey<FormState>();
  final _url = TextEditingController(text: ApiConfig.baseUrl);
  List<StorageLocation>? _locations;
  String? _error;
  bool _debug = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      if (mounted) setState(() => _debug = prefs.getBool('show_ocr_debug') ?? false);
    });
    if (widget.active) _load();
  }

  @override
  void didUpdateWidget(covariant SettingsPage old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _load();
  }

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  void _say(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _saveUrl() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    await ApiConfig.setBaseUrl(_url.text);
    if (!mounted) return;
    _url.text = ApiConfig.baseUrl;
    // Ein anderer Server kennt die Anmeldung nicht und soll sie auch nicht sehen.
    if (!FoodStockApiClient().hasToken) return widget.onLogout();
    _say('Adresse gespeichert');
    await _load();
  }

  Future<void> _load() => Future.wait([_loadUser(), _loadLocations()]);

  /// Die Rolle kann sich seit der Anmeldung geändert haben.
  Future<void> _loadUser() async {
    try {
      await AuthService().loadUser();
    } on FoodStockApiException catch (_) {
      // Dann bleibt der bisherige Stand. Den Fehler melden schon die Lagerorte.
    }
  }

  Future<void> _loadLocations() async {
    try {
      final locations = await _service.getLocations();
      if (mounted) {
        setState(() {
          _locations = locations;
          _error = null;
        });
      }
    } on FoodStockApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _change(Future<void> Function() action, String done) async {
    try {
      await action();
      if (mounted) _say(done);
      await _loadLocations();
    } on FoodStockApiException catch (e) {
      if (mounted) _say(e.message);
    }
  }

  Future<void> _add() async {
    final name = await askForName(context, title: 'Neuer Lagerort');
    if (name != null) await _change(() => _service.create(name), 'Lagerort angelegt');
  }

  Future<void> _rename(StorageLocation l) async {
    final name = await askForName(context, title: 'Lagerort umbenennen', initial: l.name);
    if (name != null && name != l.name) await _change(() => _service.rename(l.id, name), 'Lagerort umbenannt');
  }

  Future<void> _remove(StorageLocation l) async {
    if (await confirm(
        context, 'Lagerort „${l.name}“ entfernen?', 'Eingelagerte Produkte bleiben erhalten.', 'Entfernen')) {
      await _change(() => _service.remove(l.id), 'Lagerort entfernt');
    }
  }

  void _push(Widget page) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

  /// Wer angemeldet ist, und für Administratoren der Weg zu Verlauf und Benutzern.
  List<Widget> _account(User? user) => [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.person_outline),
          title: Text(user == null ? 'Angemeldet' : 'Angemeldet als ${user.username}'),
          subtitle: Text(user == null ? 'Benutzer nicht geladen' : roleName(user)),
        ),
        if (AuthService.isAdmin) ...[
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.history),
            title: const Text('Änderungsverlauf'),
            subtitle: const Text('Wer wann was gebucht hat'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _push(const HistoryPage()),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.group_outlined),
            title: const Text('Benutzer'),
            subtitle: const Text('Anlegen, sperren, Passwort und Rechte'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _push(const UsersPage()),
          ),
        ],
      ];

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder(valueListenable: AuthService.user, builder: (context, user, _) => _page(context, user));

  Widget _page(BuildContext context, User? user) {
    final titles = Theme.of(context).textTheme.titleMedium;
    final admin = AuthService.isAdmin;
    return Scaffold(
      appBar: AppBar(title: const Text('Einstellungen')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ..._account(user),
          const Divider(height: 40),
          Text('Server', style: titles),
          const SizedBox(height: 12),
          Form(key: _form, child: ServerAddress(controller: _url)),
          const SizedBox(height: 8),
          FilledButton(onPressed: _saveUrl, child: const Text('Adresse speichern')),
          const Divider(height: 40),
          Row(
            children: [
              Expanded(child: Text('Lagerorte', style: titles)),
              if (admin) TextButton.icon(onPressed: _add, icon: const Icon(Icons.add), label: const Text('Hinzufügen')),
            ],
          ),
          if (_error != null) MessageBox(_error!),
          if (_error == null && _locations == null) const Center(child: CircularProgressIndicator()),
          if (_locations?.isEmpty ?? false) const Text('Noch keine Lagerorte vorhanden.'),
          for (final l in _locations ?? const <StorageLocation>[])
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.location_on_outlined),
              title: Text(l.name),
              onTap: admin ? () => _rename(l) : null,
              trailing: admin
                  ? IconButton(
                      tooltip: '${l.name} entfernen',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _remove(l),
                    )
                  : null,
            ),
          const Divider(height: 40),
          Text('Darstellung', style: titles),
          const SizedBox(height: 12),
          ValueListenableBuilder(
            valueListenable: AppTheme.mode,
            builder: (_, mode, _) => SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: ThemeMode.system, label: Text('System'), icon: Icon(Icons.brightness_auto)),
                ButtonSegment(value: ThemeMode.light, label: Text('Hell'), icon: Icon(Icons.light_mode)),
                ButtonSegment(value: ThemeMode.dark, label: Text('Dunkel'), icon: Icon(Icons.dark_mode)),
              ],
              selected: {mode},
              onSelectionChanged: (s) => AppTheme.save(s.first),
            ),
          ),
          const Divider(height: 40),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('OCR-Rohtext anzeigen'),
            subtitle: const Text('Zeigt beim MHD-Scan, was die Erkennung liest.'),
            value: _debug,
            onChanged: (value) async {
              await (await SharedPreferences.getInstance()).setBool('show_ocr_debug', value);
              if (mounted) setState(() => _debug = value);
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('OCR-Testlabor'),
            subtitle: const Text('MHD-Erkennung ausprobieren, ohne etwas zu buchen.'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _push(const OcrTestbenchPage()),
          ),
          const Divider(height: 40),
          OutlinedButton.icon(
            onPressed: () async {
              final text = ['Du kommst zurück zur Anmeldung.', keptBookings(Outbox().waiting.length)].join('\n\n');
              if (await confirm(context, 'Abmelden?', text.trim(), 'Abmelden')) widget.onLogout();
            },
            icon: const Icon(Icons.logout),
            label: const Text('Abmelden'),
          ),
          const SizedBox(height: 16),
          const Text('Version $appVersion', textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
