import 'package:flutter/material.dart';
import "package:flutter/foundation.dart";
import 'package:flutter/services.dart';
import '../services/app_config_storage.dart';
import '../services/api_config.dart';
import '../services/auth_service.dart';
import '../services/foodstock_api_client.dart';
import '../models/user.dart';

enum ConnectionStatus { unknown, disconnected, connected }

/// 3 Anzeige-Modi:
/// - [LoginMode.normal]       kein Token -> klassische Login-Maske
/// - [LoginMode.savedOnline]  Token vorhanden + /auth/me OK -> Callback in Startseite
/// - [LoginMode.savedOffline] Token vorhanden, Backend nicht erreichbar ->
///                            "Aktive Anmeldung vorhanden" + Wiederverbinden/Abmelden
enum LoginMode { normal, savedOnline, savedOffline }

class LoginPage extends StatefulWidget {
  final Future<(bool, String?)> Function(String username, String password) onLogin;
  final Future<User?> Function() onRestoreSession;
  final VoidCallback? onLoginSuccess;
  /// Der von AuthGate vorgegebene Anzeigemodus beim ersten Aufbau.
  /// Nur relevant wenn _authed==false → LoginPage wird angezeigt.
  final LoginMode initialMode;

  const LoginPage({
    super.key,
    required this.onLogin,
    required this.onRestoreSession,
    this.onLoginSuccess,
    this.initialMode = LoginMode.normal,
  });

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _userCtrl = TextEditingController();
  final _pwCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final AuthService _auth = AuthService();

  bool _busy = false;
  bool _checking = false;
  bool _pwVisible = false;
  ConnectionStatus _connStatus = ConnectionStatus.unknown;
  String? _healthDetail;
  String? _error;

  LoginMode _mode = LoginMode.normal;
  User? _sessionUser;

  @override
  void initState() {
    super.initState();
    // initialMode von AuthGate übernehmen, falls gesetzt.
    // _autoLogin() wurde entfernt – die Session-Initialisierung
    // erfolgt ausschließlich in AuthGate._bootstrap().
    if (widget.initialMode != null) {
      _mode = widget.initialMode;
    } else {
      _mode = LoginMode.normal;
    }
    _loadUrl();
  }

  Future<void> _loadUrl() async {
    final url = await AppConfigStorage.readUrl();
    if (url != null && mounted) {
      _urlCtrl.text = url;
    } else if (mounted) {
      _urlCtrl.text = 'http://192.168.66.10:8000';
    }
  }

  @override
  void dispose() {
    _userCtrl.dispose();
    _pwCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  /// Wiederverbinden: zuerst /health, dann /auth/me.
  Future<void> _reconnect() async {
    setState(() {
      _checking = true;
      _error = null;
      _healthDetail = null;
    });
    try {
      final online = await FoodStockApiClient().healthProbe();
      if (!mounted) return;
      if (!online) {
        setState(() {
          _mode = LoginMode.savedOffline;
          _connStatus = ConnectionStatus.disconnected;
          _healthDetail = 'Verbindung fehlgeschlagen. WLAN prüfen und erneut versuchen.';
        });
        return;
      }
      setState(() {
        _connStatus = ConnectionStatus.connected;
      });
      final user = await widget.onRestoreSession();
      if (!mounted) return;
      if (user != null) {
        setState(() {
          _sessionUser = user;
          _mode = LoginMode.savedOnline;
        });
        widget.onLoginSuccess?.call();
      } else {
        setState(() {
          _mode = LoginMode.savedOffline;
          _connStatus = ConnectionStatus.disconnected;
          _healthDetail = 'Anmeldung ungültig. Bitte neu anmelden.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _healthDetail = 'Fehler: ${_germanError(e)}';
        });
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  /// Abmelden: Token vollständig löschen, zurück in den normalen Login-Modus.
  Future<void> _logout() async {
    setState(() => _busy = true);
    try {
      await _auth.deleteToken();
      if (!mounted) return;
      setState(() {
        _mode = LoginMode.normal;
        _sessionUser = null;
        _connStatus = ConnectionStatus.unknown;
        _healthDetail = null;
        _error = null;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final url = _urlCtrl.text.trim();
      await AppConfigStorage.saveUrl(url);
      await ApiConfig.load();
      ApiConfig.setBaseUrl(url);
      final (ok, error) = await widget.onLogin(_userCtrl.text.trim(), _pwCtrl.text);
      if (!mounted) return;
      if (ok) {
        _pwCtrl.clear();
      } else {
        setState(() => _error = error ?? 'Anmeldung fehlgeschlagen.');
      }
    } catch (e) {
      if (mounted) setState(() => _error = _germanError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _germanError(Object e) {
    final s = e.toString();
    if (s.contains('401')) return 'Benutzername oder Passwort ist ungültig.';
    if (s.contains('4')) return 'Anfrage fehlgeschlagen. Bitte Eingaben prüfen.';
    if (s.contains('5')) return 'Server nicht erreichbar. Bitte später erneut versuchen.';
    return 'Verbindung fehlgeschlagen. Bitte Netzwerk prüfen.';
  }

  Future<void> _checkConnection() async {
    setState(() {
      _checking = true;
      _connStatus = ConnectionStatus.disconnected;
      _healthDetail = null;
      _error = null;
    });
    try {
      final url = _urlCtrl.text.trim();
      final client = FoodStockApiClient();
      final res = await client.healthCheck(url);
      if (mounted) {
        setState(() {
          _connStatus = ConnectionStatus.connected;
          _healthDetail = 'Backend erreichbar (${res.statusCode})';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _connStatus = ConnectionStatus.disconnected;
          _healthDetail = 'Fehler: ${_germanError(e)}';
        });
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Color _statusColor(ConnectionStatus s) {
    switch (s) {
      case ConnectionStatus.unknown:      return Colors.grey;
      case ConnectionStatus.disconnected: return Colors.red;
      case ConnectionStatus.connected:    return Colors.green;
    }
  }

  IconData _statusIcon(ConnectionStatus s) {
    switch (s) {
      case ConnectionStatus.unknown:      return Icons.help_outline;
      case ConnectionStatus.disconnected: return Icons.wifi_off;
      case ConnectionStatus.connected:    return Icons.wifi;
    }
  }

  String _statusLabel(ConnectionStatus s) {
    switch (s) {
      case ConnectionStatus.unknown:      return 'Status: Unbekannt';
      case ConnectionStatus.disconnected: return 'Status: Nicht verbunden';
      case ConnectionStatus.connected:    return 'Status: Verbunden';
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final statusColor = _statusColor(_connStatus);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Version oben links (nur zur Diagnose)
                    Align(
                      alignment: Alignment.topLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: kDebugMode ? Colors.orange : Colors.green,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          kDebugMode ? 'DEBUG 1.0.0' : 'RELEASE 1.0.0',
                          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    Icon(Icons.food_bank, size: 72, color: cs.primary),
                    const SizedBox(height: 16),
                    Text('FoodStock Mobile',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: 8),
                    Text('Haltbarkeit im Blick – einfach und schnell.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 24),

                    // -------- Fall 3: gespeicherte Anmeldung, Backend offline --------
                    if (_mode == LoginMode.savedOffline) ...[
                      Card(
                        color: cs.tertiaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.account_circle, color: cs.onTertiaryContainer),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Aktive Anmeldung vorhanden',
                                      style: TextStyle(
                                        color: cs.onTertiaryContainer,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _sessionUser != null
                                    ? 'Angemeldet als ${_sessionUser!.username}. Eine gespeicherte Anmeldung ist vorhanden, das Backend ist momentan nicht erreichbar.'
                                    : 'Eine gespeicherte Anmeldung ist vorhanden, das Backend ist momentan nicht erreichbar.',
                                style: TextStyle(color: cs.onTertiaryContainer),
                              ),
                              if (_error != null) ...[
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.red.shade50,
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(color: Colors.red.shade200),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(Icons.warning, color: Colors.red.shade700, size: 16),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(_error!, style: TextStyle(color: Colors.red.shade900, fontSize: 13)),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.copy, size: 16),
                                        tooltip: 'Kopieren',
                                        onPressed: () => Clipboard.setData(ClipboardData(text: _error!)),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: 16),
                              FilledButton.icon(
                                onPressed: _checking ? null : _reconnect,
                                icon: const Icon(Icons.refresh),
                                label: _checking
                                    ? const SizedBox(
                                        height: 18,
                                        width: 18,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      )
                                    : const Text('Wiederverbinden'),
                              ),
                              const SizedBox(height: 8),
                              OutlinedButton.icon(
                                onPressed: _busy ? null : _logout,
                                icon: const Icon(Icons.logout),
                                label: const Text('Abmelden'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],

                    // -------- Fall 1: normaler Login (kein Token ODER Abmeldung) --------
                    if (_mode == LoginMode.normal) ...[
                      // 1. FoodStock Home Adresse
                      TextFormField(
                        controller: _urlCtrl,
                        decoration: const InputDecoration(
                          labelText: 'FoodStock Home',
                          prefixIcon: Icon(Icons.home_outlined),
                          border: OutlineInputBorder(),
                        ),
                        keyboardType: TextInputType.url,
                        autocorrect: false,
                        textInputAction: TextInputAction.next,
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return 'Bitte URL eingeben';
                          final url = v.trim();
                          return (url.startsWith('http://') || url.startsWith('https://'))
                              ? null
                              : 'Nur http:// oder https:// erlaubt';
                        },
                      ),
                      // 2. Verbindung prüfen
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        onPressed: _checking ? null : _checkConnection,
                        icon: const Icon(Icons.network_check),
                        label: _checking
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Verbindung prüfen'),
                      ),
                      // 3. Status-Indikator (kopierbar)
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: () {
                          final msg = _statusLabel(_connStatus);
                          final text = _healthDetail != null ? '$msg — $_healthDetail' : msg;
                          Clipboard.setData(ClipboardData(text: text));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Status kopiert'),
                              duration: Duration(seconds: 1),
                            ),
                          );
                        },
                        child: Card(
                          color: statusColor.withAlpha(25),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            child: Row(
                              children: [
                                Icon(_statusIcon(_connStatus), color: statusColor, size: 22),
                                const SizedBox(width: 10),
                                Text(
                                  _statusLabel(_connStatus),
                                  style: TextStyle(color: statusColor, fontWeight: FontWeight.w500),
                                ),
                                if (_healthDetail != null) ...[
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '— $_healthDetail',
                                      style: TextStyle(color: statusColor.withAlpha(180)),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                      // 4. Benutzer
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _userCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Benutzername',
                          prefixIcon: Icon(Icons.person_outline),
                          border: OutlineInputBorder(),
                        ),
                        autocorrect: false,
                        enableSuggestions: false,
                        textInputAction: TextInputAction.next,
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Bitte Benutzername eingeben' : null,
                      ),
                      // 5. Passwort
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _pwCtrl,
                        obscureText: !_pwVisible,
                        decoration: InputDecoration(
                          labelText: 'Passwort',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(_pwVisible ? Icons.visibility_off : Icons.visibility, size: 20),
                            onPressed: () => setState(() => _pwVisible = !_pwVisible),
                          ),
                          border: const OutlineInputBorder(),
                        ),
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _submit(),
                        validator: (v) =>
                            (v == null || v.isEmpty) ? 'Bitte Passwort eingeben' : null,
                      ),
                    ],

                    // Fehler (kopierbar)
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      InkWell(
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: _error!));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Fehlermeldung kopiert'),
                              duration: Duration(seconds: 2),
                            ),
                          );
                        },
                        child: Card(
                          color: cs.errorContainer,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                Icon(Icons.error_outline, color: cs.onErrorContainer),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(_error!, style: TextStyle(color: cs.onErrorContainer)),
                                ),
                                Icon(Icons.content_copy, color: cs.onErrorContainer, size: 20),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],

                    // 6. Anmelden-Button (nur im normalen Modus)
                    if (_mode == LoginMode.normal) ...[
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: _busy ? null : _submit,
                        child: _busy
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Anmelden'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
