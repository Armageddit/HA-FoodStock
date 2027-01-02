import 'package:flutter/material.dart';

import '../core/app_language.dart';
import '../models/user.dart';
import '../services/api_config.dart';
import '../services/auth_service.dart';
import '../services/foodstock_api_client.dart';
import '../services/server_version.dart';
import '../services/user_service.dart';
import 'widgets/dialogs.dart';
import 'widgets/server_address.dart' show MessageBox, SmallSpinner;
import 'widgets/tab_loader.dart';

String roleName(User user) => user.role == 'admin' ? l10n.roleAdmin : l10n.roleUser;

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
    if (name != null) _say(l10n.userCanLogIn(name: name));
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
                      ? Text(l10n.thisIsYou)
                      : null,
                ),
                entry(
                  Icons.key_outlined,
                  l10n.newPassword,
                  ServerVersion.isRecent ? l10n.newPasswordLogsOut : l10n.newPasswordNextLogin,
                  () => _setPassword(user, own: own),
                ),
                if (!own) ...[
                  admin
                      ? entry(Icons.remove_moderator_outlined, l10n.revokeAdmin,
                          l10n.revokeAdminHint, () => _setAdmin(user, false))
                      : entry(Icons.add_moderator_outlined, l10n.makeAdmin,
                          l10n.makeAdminHint, () => _setAdmin(user, true)),
                  user.active
                      ? entry(Icons.block, l10n.block, l10n.blockHint, () => _setActive(user, false))
                      : entry(Icons.lock_open, l10n.unblock, l10n.unblockHint, () => _setActive(user, true)),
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
        ? l10n.ownPasswordSaved
        : l10n.passwordSaved(name: user.username));
  }

  Future<void> _setAdmin(User user, bool admin) async {
    if (admin &&
        !await confirm(context, l10n.makeAdminQuestion(name: user.username),
            l10n.makeAdminWarning, l10n.giveRights)) {
      return;
    }
    await _users.setAdmin(user.id, admin);
    if (mounted) _say(admin ? l10n.isAdminNow(name: user.username) : l10n.isUserNow(name: user.username));
  }

  Future<void> _setActive(User user, bool active) async {
    if (!active &&
        !await confirm(context, l10n.blockQuestion(name: user.username),
            l10n.blockWarning, //
            l10n.block)) {
      return;
    }
    await _users.setActive(user.id, active);
    if (mounted) _say(active ? l10n.isUnblocked(name: user.username) : l10n.isBlocked(name: user.username));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(l10n.users)),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _add,
          icon: const Icon(Icons.person_add_outlined),
          label: Text(l10n.newUser),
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
                  title: Text(own ? l10n.userYou(name: u.username) : u.username),
                  subtitle: Text([roleName(u), if (!u.active) l10n.blocked].join(', ')),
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
    if (!await acceptsConnection(context, ApiConfig.baseUrl, l10n.saveAnyway) || !mounted) return;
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
        _error = user != null && e.isOffline ? l10n.unclearPassword(message: e.message) : e.message;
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
        title: Text(user == null ? l10n.newUser : l10n.newPasswordFor(name: user.username)),
        content: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (user != null && ServerVersion.isRecent) ...[
                Text(widget.own
                    ? l10n.ownPasswordHint
                    : l10n.passwordHint(name: user.username)),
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
                  decoration: InputDecoration(
                    labelText: l10n.username,
                    errorMaxLines: 3,
                    border: const OutlineInputBorder(),
                  ),
                  validator: (v) => _allowedName.hasMatch(v!.trim())
                      ? null
                      : l10n.usernameRules,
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
                  labelText: l10n.password,
                  helperText: l10n.atLeast(n: _minPassword),
                  errorMaxLines: 3,
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    tooltip: _visible ? l10n.hidePassword : l10n.showPassword,
                    icon: Icon(_visible ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setState(() => _visible = !_visible),
                  ),
                ),
                validator: (v) => switch (v!.runes.length) {
                  < _minPassword => l10n.atLeastSoFar(n: _minPassword, count: v.runes.length),
                  > _maxPassword => l10n.atMost(n: _maxPassword),
                  _ => null,
                },
              ),
              if (user == null)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.roleAdmin),
                  subtitle: Text(l10n.adminHint),
                  value: _admin,
                  onChanged: _saving ? null : (v) => setState(() => _admin = v),
                ),
              if (_error != null) ...[const SizedBox(height: 12), MessageBox(_error!)],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: Text(l10n.cancel)),
          FilledButton(
            onPressed: _saving ? null : _submit,
            child: _saving ? const SmallSpinner() : Text(user == null ? l10n.create : l10n.save),
          ),
        ],
      ),
    );
  }
}
