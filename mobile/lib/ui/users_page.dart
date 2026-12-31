import 'package:flutter/material.dart';

import '../models/user.dart';
import '../services/api_config.dart';
import '../services/auth_service.dart';
import '../services/foodstock_api_client.dart';
import '../services/server_version.dart';
import '../services/user_service.dart';
import 'widgets/dialogs.dart';
import 'widgets/server_address.dart' show MessageBox, SmallSpinner;
import 'widgets/tab_loader.dart';

String roleName(User user) => user.role == 'admin' ? 'Administrator' : 'Benutzer';

/// Benutzer anlegen, sperren, Rechte und Passwort ändern.
class UsersPage extends StatefulWidget {
  const UsersPage({super.key});
  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  final _users = UserService();

  /// Zählt nach dem Anlegen hoch, damit die Liste neu lädt.
  int _version = 0;

  /// Lädt auch den eigenen Benutzer: Ihn darf man hier nicht aussperren.
  Future<(User, List<User>)> _load() async {
    final me = await AuthService().loadUser();
    await ServerVersion.refresh(); // Davon hängt ab, was ein neues Passwort bewirkt.
    return (me, await _users.getUsers());
  }

  void _say(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _add() async {
    final name = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _UserDialog(),
    );
    if (!mounted) return;
    if (name != null) _say('$name kann sich jetzt anmelden');
    // Auch nach einem Abbruch: Der letzte Versuch kann angekommen sein.
    setState(() => _version++);
  }

  Future<void> _open(User user, {required bool own, required Future<void> Function() reload}) async {
    final admin = user.role == 'admin';
    final action = await showModalBottomSheet<Future<void> Function()>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) {
        Widget entry(IconData icon, String title, String subtitle, Future<void> Function() action) => ListTile(
              leading: Icon(icon),
              title: Text(title),
              subtitle: Text(subtitle),
              onTap: () => Navigator.pop(context, action),
            );
        return SingleChildScrollView(
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  title: Text(user.username, style: Theme.of(context).textTheme.titleLarge),
                  subtitle: own
                      ? const Text('Das bist du. Sperren und Rechte ändern kann nur ein anderer Administrator.')
                      : null,
                ),
                entry(
                  Icons.key_outlined,
                  'Neues Passwort',
                  ServerVersion.isRecent ? 'Beendet die Anmeldung auf allen Geräten' : 'Gilt ab der nächsten Anmeldung',
                  () => _setPassword(user, own: own),
                ),
                if (!own) ...[
                  admin
                      ? entry(Icons.remove_moderator_outlined, 'Administratorrechte entziehen',
                          'Kann weiter einlagern und verbrauchen', () => _setAdmin(user, false))
                      : entry(Icons.add_moderator_outlined, 'Zum Administrator machen',
                          'Darf dann auch Benutzer und Produkte verwalten', () => _setAdmin(user, true)),
                  user.active
                      ? entry(Icons.block, 'Sperren', 'Kommt sofort nicht mehr hinein', () => _setActive(user, false))
                      : entry(Icons.lock_open, 'Entsperren', 'Kann sich wieder anmelden', () => _setActive(user, true)),
                ],
              ],
            ),
          ),
        );
      },
    );
    if (action == null || !mounted) return;
    try {
      await action();
    } on FoodStockApiException catch (e) {
      if (mounted) _say(e.message);
    }
    if (mounted) await reload();
  }

  Future<void> _setPassword(User user, {required bool own}) async {
    final done = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _UserDialog(user: user, own: own),
    );
    if (done == null || !mounted) return;
    _say(own && ServerVersion.isRecent
        ? 'Neues Passwort gespeichert. Bitte damit neu anmelden.'
        : 'Neues Passwort für ${user.username} gespeichert');
  }

  Future<void> _setAdmin(User user, bool admin) async {
    if (admin &&
        !await confirm(context, '${user.username} zum Administrator machen?',
            'Administratoren dürfen alles, auch andere Benutzer sperren und deren Passwort ändern.', 'Rechte geben')) {
      return;
    }
    await _users.setAdmin(user.id, admin);
    if (mounted) _say('${user.username} ist jetzt ${admin ? 'Administrator' : 'normaler Benutzer'}');
  }

  Future<void> _setActive(User user, bool active) async {
    if (!active &&
        !await confirm(context, '${user.username} sperren?',
            'Die Anmeldung endet auf allen Geräten. Gebuchtes bleibt erhalten, Entsperren geht jederzeit.', //
            'Sperren')) {
      return;
    }
    await _users.setActive(user.id, active);
    if (mounted) _say('${user.username} ist ${active ? 'entsperrt' : 'gesperrt'}');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Benutzer')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _add,
          icon: const Icon(Icons.person_add_outlined),
          label: const Text('Neuer Benutzer'),
        ),
        body: TabLoader(
          key: ValueKey(_version),
          active: true,
          load: _load,
          builder: (context, data, reload) {
            final (me, users) = data;
            return ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 96),
              itemCount: users.length,
              itemBuilder: (context, i) {
                final u = users[i];
                final own = u.id == me.id;
                return ListTile(
                  leading: Icon(u.active ? Icons.person_outline : Icons.block),
                  title: Text(own ? '${u.username} (du)' : u.username),
                  subtitle: Text('${roleName(u)}${u.active ? '' : ', gesperrt'}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _open(u, own: own, reload: reload),
                );
              },
            );
          },
        ),
      );
}

/// Legt einen Benutzer an oder setzt für [user] ein neues Passwort. Gibt nach
/// Erfolg den Benutzernamen zurück.
class _UserDialog extends StatefulWidget {
  final User? user;

  /// [user] ist, wer gerade angemeldet ist.
  final bool own;
  const _UserDialog({this.user, this.own = false});
  @override
  State<_UserDialog> createState() => _UserDialogState();
}

class _UserDialogState extends State<_UserDialog> {
  // Vorgaben des Backends
  static final _allowedName = RegExp(r'^[A-Za-z0-9_.-]{3,80}$');
  static const _minPassword = 12, _maxPassword = 128;

  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _password = TextEditingController();
  bool _admin = false, _visible = false, _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    if (!await acceptsConnection(context, ApiConfig.baseUrl, 'Trotzdem speichern') || !mounted) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final user = widget.user, name = _name.text.trim();
    try {
      if (user == null) {
        await UserService().create(username: name, password: _password.text, admin: _admin);
      } else {
        await UserService().setPassword(user.id, _password.text);
      }
      if (mounted) Navigator.pop(context, user?.username ?? name);
    } on FoodStockApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = user != null && e.isOffline ? '${e.message}\nOb das neue Passwort schon gilt, ist offen.' : e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        scrollable: true,
        title: Text(user == null ? 'Neuer Benutzer' : 'Neues Passwort für ${user.username}'),
        content: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (user != null && ServerVersion.isRecent) ...[
                Text(widget.own
                    ? 'Danach musst du dich mit dem neuen Passwort neu anmelden, auch auf diesem Handy. '
                        'Wartende Buchungen bleiben erhalten.'
                    : 'Danach muss sich ${user.username} auf allen Geräten neu anmelden.'),
                const SizedBox(height: 16),
              ],
              if (user == null) ...[
                TextFormField(
                  controller: _name,
                  readOnly: _saving,
                  autofocus: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Benutzername',
                    errorMaxLines: 3,
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => _allowedName.hasMatch(v!.trim())
                      ? null
                      : 'Mindestens 3 Zeichen: Buchstaben ohne Umlaute, Ziffern, Punkt, _ und -',
                ),
                const SizedBox(height: 16),
              ],
              TextFormField(
                controller: _password,
                readOnly: _saving,
                autofocus: user != null,
                obscureText: !_visible,
                autocorrect: false,
                enableSuggestions: false,
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Passwort',
                  helperText: 'Mindestens $_minPassword Zeichen',
                  errorMaxLines: 3,
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    tooltip: _visible ? 'Passwort verbergen' : 'Passwort anzeigen',
                    icon: Icon(_visible ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setState(() => _visible = !_visible),
                  ),
                ),
                validator: (v) => switch (v!.runes.length) {
                  < _minPassword => 'Mindestens $_minPassword Zeichen, bisher ${v.runes.length}',
                  > _maxPassword => 'Höchstens $_maxPassword Zeichen',
                  _ => null,
                },
              ),
              if (user == null)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Administrator'),
                  subtitle: const Text('Darf auch Benutzer und Produkte verwalten'),
                  value: _admin,
                  onChanged: _saving ? null : (v) => setState(() => _admin = v),
                ),
              if (_error != null) ...[const SizedBox(height: 12), MessageBox(_error!)],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Abbrechen')),
          FilledButton(
            onPressed: _saving ? null : _submit,
            child: _saving ? const SmallSpinner() : Text(user == null ? 'Anlegen' : 'Speichern'),
          ),
        ],
      ),
    );
  }
}
