import 'package:flutter/material.dart';

import '../core/app_version.dart';
import '../services/api_config.dart';
import '../services/auth_service.dart';
import '../services/foodstock_api_client.dart';
import 'widgets/server_address.dart';

/// Anmeldung. Ist noch ein Token gespeichert, der Server aber nicht erreichbar,
/// bietet die Seite stattdessen „Wiederverbinden“ an.
class LoginPage extends StatefulWidget {
  final AuthService auth;
  final VoidCallback onLoggedIn;
  final SessionCheck initial;

  const LoginPage({super.key, required this.auth, required this.onLoggedIn, required this.initial});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _url = TextEditingController(text: ApiConfig.baseUrl);
  final _user = TextEditingController();
  final _password = TextEditingController();
  late bool _reconnect = widget.initial.state == SessionState.unreachable;
  late String? _error = widget.initial.message;
  bool _busy = false;
  bool _showPassword = false;

  @override
  void dispose() {
    _url.dispose();
    _user.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ApiConfig.setBaseUrl(_url.text);
      await action();
    } on FoodStockApiException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = 'Unerwarteter Fehler: $e';
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _login() async {
    if (_form.currentState!.validate() && ApiConfig.isUnprotected(_url.text) && !await _acceptUnprotected()) return;
    if (!mounted) return;
    await _run(() async {
      await widget.auth.login(_user.text.trim(), _password.text);
      _password.clear();
      widget.onLoggedIn();
    });
  }

  /// Warnt, bevor das Passwort lesbar durchs Internet geht. Verboten wird es nicht.
  Future<bool> _acceptUnprotected() async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          icon: Icon(Icons.no_encryption_outlined, color: Theme.of(context).colorScheme.error),
          title: const Text('Verbindung ist nicht geschützt'),
          content: Text(
            '${ApiConfig.normalize(_url.text)} liegt nicht im Heimnetz. Benutzername und Passwort gehen '
            'unverschlüsselt durchs Internet, andere könnten sie mitlesen.\n\n'
            'Kann der Server https, gib die Adresse mit „https://“ am Anfang ein.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Trotzdem anmelden')),
            FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Adresse ändern')),
          ],
        ),
      ) ??
      false;

  Future<void> _tryReconnect() => _run(() async {
        final session = await widget.auth.checkSession();
        if (session.state == SessionState.valid) {
          widget.onLoggedIn();
        } else {
          _error = session.message;
          _reconnect = session.state == SessionState.unreachable;
        }
      });

  Future<void> _forget() async {
    await widget.auth.logout();
    if (!mounted) return;
    setState(() {
      _reconnect = false;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(Icons.food_bank, size: 72, color: theme.colorScheme.primary),
                    const SizedBox(height: 12),
                    Text('FoodStock', textAlign: TextAlign.center, style: theme.textTheme.headlineMedium),
                    Text('Version $appVersion', textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
                    const SizedBox(height: 24),
                    if (_reconnect) ...[
                      Text('Du bist noch angemeldet. Sobald der Server erreichbar ist, geht es hier weiter.',
                          textAlign: TextAlign.center, style: theme.textTheme.bodyLarge),
                      const SizedBox(height: 16),
                    ],
                    ServerAddress(
                      controller: _url,
                      enabled: !_busy,
                      // Das Ergebnis der Prüfung ersetzt eine ältere Fehlermeldung.
                      onCheck: () => setState(() => _error = null),
                    ),
                    const SizedBox(height: 16),
                    if (_error != null) ...[MessageBox(_error!), const SizedBox(height: 16)],
                    if (_reconnect) ..._reconnectActions() else ..._loginFields(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _reconnectActions() => [
        FilledButton.icon(
          onPressed: _busy ? null : _tryReconnect,
          icon: _busy ? const SmallSpinner() : const Icon(Icons.refresh),
          label: const Text('Wiederverbinden'),
        ),
        const SizedBox(height: 8),
        TextButton(onPressed: _busy ? null : _forget, child: const Text('Mit anderem Benutzer anmelden')),
      ];

  List<Widget> _loginFields() => [
        TextFormField(
          controller: _user,
          decoration: const InputDecoration(
            labelText: 'Benutzername',
            prefixIcon: Icon(Icons.person_outline),
            border: OutlineInputBorder(),
          ),
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.next,
          validator: (v) => (v == null || v.trim().isEmpty) ? 'Bitte Benutzername eingeben' : null,
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _password,
          obscureText: !_showPassword,
          decoration: InputDecoration(
            labelText: 'Passwort',
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: IconButton(
              tooltip: _showPassword ? 'Passwort verbergen' : 'Passwort anzeigen',
              icon: Icon(_showPassword ? Icons.visibility_off : Icons.visibility),
              onPressed: () => setState(() => _showPassword = !_showPassword),
            ),
            border: const OutlineInputBorder(),
          ),
          onFieldSubmitted: (_) => _login(),
          validator: (v) => (v == null || v.isEmpty) ? 'Bitte Passwort eingeben' : null,
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _busy ? null : _login,
          child: _busy ? const SmallSpinner() : const Text('Anmelden'),
        ),
      ];
}
