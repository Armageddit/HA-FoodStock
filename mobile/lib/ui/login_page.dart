import 'package:flutter/material.dart';

import '../core/app_version.dart';
import '../services/api_config.dart';
import '../services/auth_service.dart';
import '../services/foodstock_api_client.dart';
import '../services/outbox.dart';
import 'widgets/dialogs.dart';
import 'widgets/server_address.dart';
import 'widgets/waiting_bookings.dart' show countBookings, keptBookings;

/// Anmeldung. Ist noch ein Token gespeichert, der Server aber nicht erreichbar,
/// bietet die Seite stattdessen „Wiederverbinden“ an.
class LoginPage extends StatefulWidget {
  final AuthService auth;

  /// Öffnet die App, angemeldet oder vorerst ohne Verbindung.
  final VoidCallback onEnter;
  final SessionCheck initial;

  const LoginPage({super.key, required this.auth, required this.onEnter, required this.initial});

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
  void initState() {
    super.initState();
    Outbox().load().catchError((Object e) => debugPrint('Warteschlange nicht lesbar: $e'));
  }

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
    if (!_form.currentState!.validate()) return;
    if (!await acceptsConnection(context, _url.text, 'Trotzdem anmelden', otherwise: 'Adresse ändern')) return;
    if (!mounted) return;
    await _run(() async {
      final name = _user.text.trim();
      if (!await _mayBookAs(name)) return;
      await widget.auth.login(name, _password.text);
      _password.clear();
      widget.onEnter();
    });
  }

  /// Wartendes geht gleich nach der Anmeldung raus, und der Server bucht es
  /// unter dem neuen Namen. Deshalb vorher fragen.
  Future<bool> _mayBookAs(String name) async {
    final outbox = Outbox();
    await outbox.load();
    final foreign = outbox.waiting.where((b) => b.user != name).toList();
    if (foreign.isEmpty) return true;
    if (!mounted) return false;
    final one = foreign.length == 1;
    final names = {for (final b in foreign) b.user ?? 'unbekannt'}.join(', ');
    return confirm(
      context,
      '${countBookings(foreign.length)} ${one ? 'wartet' : 'warten'} noch',
      'Gebucht von: $names. Nach der Anmeldung ${one ? 'wird sie' : 'werden sie'} unter dem Namen „$name“ gesendet.'
          '\n\nSoll das nicht so sein, melde dich zuerst mit dem richtigen Namen an.',
      'Trotzdem anmelden',
    );
  }

  Future<void> _tryReconnect() => _run(() async {
        final session = await widget.auth.checkSession();
        if (session.state == SessionState.valid) {
          widget.onEnter();
        } else {
          _error = session.message;
          _reconnect = session.state == SessionState.unreachable;
        }
      });

  /// Die Anmeldung gilt nur für ihre Adresse, auch ohne Verbindung.
  void _enterOffline() {
    if (widget.auth.hasToken && ApiConfig.normalize(_url.text) == ApiConfig.baseUrl) return widget.onEnter();
    setState(() => _error =
        'Unter dieser Adresse bist du nicht angemeldet. Ohne Verbindung geht es nur mit der bisherigen weiter.');
  }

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
                    Image.asset('assets/logo.png', height: 96, excludeFromSemantics: true),
                    const SizedBox(height: 12),
                    Text(ApiConfig.appName, textAlign: TextAlign.center, style: theme.textTheme.headlineMedium),
                    Text('Version $appVersion', textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
                    const SizedBox(height: 24),
                    if (_reconnect) ...[
                      Text('Du bist noch angemeldet. Sobald der Server erreichbar ist, geht es hier weiter. '
                          'Ein- und Auslagern geht auch ohne Verbindung.',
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
                    ListenableBuilder(
                      listenable: Outbox(),
                      builder: (_, _) => Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Text(keptBookings(Outbox().waiting.length), textAlign: TextAlign.center),
                      ),
                    ),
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
        OutlinedButton.icon(
          onPressed: _busy ? null : _enterOffline,
          icon: const Icon(Icons.cloud_off),
          label: const Text('Ohne Verbindung weiter'),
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
