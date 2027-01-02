import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_language.dart';
import '../core/app_theme.dart';
import '../core/app_version.dart';
import '../models/recipe_needs.dart';
import '../models/user.dart';
import '../services/api_config.dart';
import '../services/auth_service.dart';
import '../services/foodstock_api_client.dart';
import '../services/maintenance_setting.dart';
import '../services/outbox.dart';
import '../services/server_version.dart';
import 'history_page.dart';
import 'ocr_testbench_page.dart';
import 'product_list.dart';
import 'recipe_needs_page.dart';
import 'users_page.dart';
import 'widgets/dialogs.dart';
import 'widgets/language_picker.dart';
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
  final _form = GlobalKey<FormState>();
  final _url = TextEditingController(text: ApiConfig.baseUrl);
  bool _debug = false;
  String _needs = '';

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
    _say(l10n.addressSaved);
    await _load();
  }

  Future<void> _load() => Future.wait([_loadUser(), _loadNeeds(), _loadMaintenance()]);

  /// Die Rolle kann sich seit der Anmeldung geändert haben.
  Future<void> _loadUser() async {
    try {
      await AuthService().loadUser();
    } on FoodStockApiException catch (_) {
      // Dann bleibt der bisherige Stand.
    }
  }

  Future<void> _loadNeeds() async {
    final needs = await RecipeNeeds.load();
    if (mounted) setState(() => _needs = needs.summary);
  }

  /// Ob es den Schalter gibt, hängt von der Version auf dem Server ab.
  Future<void> _loadMaintenance() async {
    await MaintenanceSetting.load();
    await ServerVersion.refresh();
    if (mounted) setState(() {});
  }

  Future<void> _push(Widget page) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

  /// Wer angemeldet ist, und für Administratoren der Weg zu Verlauf und Benutzern.
  List<Widget> _account(User? user) => [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.person_outline),
          title: Text(user == null ? l10n.loggedIn : l10n.loggedInAs(name: user.username)),
          subtitle: Text(user == null ? l10n.userNotLoaded : roleName(user)),
        ),
        if (AuthService.isAdmin) ...[
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.history),
            title: Text(l10n.history),
            subtitle: Text(l10n.historyHint),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _push(const HistoryPage()),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.group_outlined),
            title: Text(l10n.users),
            subtitle: Text(l10n.usersHint),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _push(const UsersPage()),
          ),
        ],
      ];

  /// Drei Knöpfe nebeneinander: Ein langes Wort wird lieber kleiner, als mitten drin umzubrechen.
  Widget _fitted(String text) => FittedBox(fit: BoxFit.scaleDown, child: Text(text));

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder(valueListenable: AuthService.user, builder: (context, user, _) => _page(context, user));

  Widget _page(BuildContext context, User? user) {
    final titles = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      // Kein ListView: Der vergisst den aufgeklappten Server, sobald er aus dem Bild ist.
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ..._account(user),
            const Divider(height: 40),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.category_outlined),
              title: Text(l10n.products),
              subtitle: Text(l10n.productsHint),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _push(const ProductListPage()),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.restaurant_menu),
              title: Text(l10n.recipeSuggestions),
              subtitle: _needs.isEmpty
                  ? Text(l10n.recipeNeedsEmpty)
                  : Text(_needs, maxLines: 2, overflow: TextOverflow.ellipsis),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                await _push(const RecipeNeedsPage());
                await _loadNeeds();
              },
            ),
            ValueListenableBuilder(
              valueListenable: MaintenanceSetting.enabled,
              builder: (_, shown, _) => SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.build_outlined),
                title: Text(l10n.maintenanceTasks),
                subtitle: Text(ServerVersion.hasMaintenance
                    ? l10n.maintenanceHint
                    : ServerVersion.tooOld(l10n.forThis, ServerVersion.maintenance)),
                value: shown && ServerVersion.hasMaintenance,
                onChanged: ServerVersion.hasMaintenance ? MaintenanceSetting.save : null,
              ),
            ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(top: 8, bottom: 8),
              expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
              shape: const Border(),
              leading: const Icon(Icons.dns_outlined),
              title: Text(l10n.server),
              subtitle: Text(ApiConfig.baseUrl),
              children: [
                Form(key: _form, child: ServerAddress(controller: _url)),
                const SizedBox(height: 8),
                FilledButton(onPressed: _saveUrl, child: Text(l10n.saveAddress)),
              ],
            ),
            const Divider(height: 40),
            const LanguageTile(),
            const SizedBox(height: 16),
            Text(l10n.appearance, style: titles),
            const SizedBox(height: 12),
            ValueListenableBuilder(
              valueListenable: AppTheme.mode,
              builder: (_, mode, _) => SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                      value: ThemeMode.system, label: _fitted(l10n.themeSystem), icon: const Icon(Icons.brightness_auto)),
                  ButtonSegment(
                      value: ThemeMode.light, label: _fitted(l10n.themeLight), icon: const Icon(Icons.light_mode)),
                  ButtonSegment(
                      value: ThemeMode.dark, label: _fitted(l10n.themeDark), icon: const Icon(Icons.dark_mode)),
                ],
                selected: {mode},
                onSelectionChanged: (s) => AppTheme.save(s.first),
              ),
            ),
            const Divider(height: 40),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.showOcr),
              subtitle: Text(l10n.showOcrHint),
              value: _debug,
              onChanged: (value) async {
                await (await SharedPreferences.getInstance()).setBool('show_ocr_debug', value);
                if (mounted) setState(() => _debug = value);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.ocrLab),
              subtitle: Text(l10n.ocrLabHint),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _push(const OcrTestbenchPage()),
            ),
            const Divider(height: 40),
            OutlinedButton.icon(
              onPressed: () async {
                final text = [l10n.logOutHint, keptBookings(Outbox().waiting.length)].join('\n\n');
                if (await confirm(context, l10n.logOutQuestion, text.trim(), l10n.logOut)) widget.onLogout();
              },
              icon: const Icon(Icons.logout),
              label: Text(l10n.logOut),
            ),
            const SizedBox(height: 16),
            Text(l10n.version(version: appVersion), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
