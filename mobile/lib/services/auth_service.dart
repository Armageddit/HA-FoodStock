import 'package:flutter/foundation.dart';

import '../core/app_language.dart';
import '../models/user.dart';
import 'api_config.dart';
import 'app_config_storage.dart';
import 'foodstock_api_client.dart';
import 'secure_storage.dart';

enum SessionState { none, valid, expired, unreachable }

class SessionCheck {
  final SessionState state;
  final User? user;

  /// Meldung für die Anmeldung. Gebildet wird sie erst beim Anzeigen, denn dort lässt sich die
  /// Sprache umschalten.
  final String Function()? message;
  const SessionCheck(this.state, {this.user, this.message});
}

/// Anmeldung am Backend. Gespeichert werden der Token und die Adresse, bei der
/// er ausgestellt wurde, nie das Passwort.
class AuthService {
  static const _tokenKey = 'foodstock_access_token';
  static const _serverKey = 'foodstock_token_server';
  static const _roleKey = 'foodstock_last_role';
  static String get otherServer => l10n.otherServerLogin;

  /// Wer angemeldet ist, null solange unbekannt.
  static final user = ValueNotifier<User?>(null);
  static bool get isAdmin => user.value?.role == 'admin';

  /// Rolle, die der Server zur gespeicherten Anmeldung zuletzt genannt hat.
  static String? _lastRole;

  /// Ob angemeldet ist, wer zuletzt Administrator war. Gilt auch nach einem Start
  /// ohne Verbindung, aber nur für die Bildauswahl beim Einlagern: Was daraus
  /// wird, entscheidet ohnehin erst der Server. Für alles andere zählt [isAdmin].
  static bool get isProbablyAdmin =>
      user.value == null ? _lastRole == 'admin' && FoodStockApiClient().hasToken : isAdmin;

  final FoodStockApiClient _api = FoodStockApiClient();

  bool get hasToken => _api.hasToken;

  /// Lädt die gespeicherte Anmeldung. Vorher muss [ApiConfig.load] gelaufen sein.
  Future<void> loadToken() async {
    final token = await secureStorage.read(key: _tokenKey);
    if (token == null || token.isEmpty) return;
    var server = await secureStorage.read(key: _serverKey);
    if (server == null) {
      // Bis Version 0.2.3 fehlte diese Angabe. Der Token gehört dann zur
      // gespeicherten Adresse, auf keinen Fall zur Vorgabe.
      if (await AppConfigStorage.readUrl() == null) return;
      server = ApiConfig.baseUrl;
      await secureStorage.write(key: _serverKey, value: server);
    }
    _lastRole = await secureStorage.read(key: _roleKey);
    _api.setAccessToken(token, server: server);
  }

  Future<void> logout() async {
    _api.clearAccessToken();
    user.value = _lastRole = null;
    await secureStorage.delete(key: _roleKey);
    await secureStorage.delete(key: _tokenKey);
    await secureStorage.delete(key: _serverKey);
  }

  /// Meldet an und speichert den Token. Wirft [FoodStockApiException].
  Future<void> login(String username, String password) async {
    _api.clearAccessToken();
    user.value = _lastRole = null;
    final server = ApiConfig.baseUrl; // Kann sich ändern, bis die Antwort da ist.
    final data = await _api.login(username, password);
    final token = data is Map ? data['access_token'] : null;
    if (token is! String || token.isEmpty) {
      throw FoodStockApiException(200, l10n.noLoginToken);
    }
    // In dieser Reihenfolge gehört auch nach einem Abbruch nie ein Token zur falschen Adresse.
    await secureStorage.delete(key: _tokenKey);
    await secureStorage.delete(key: _roleKey);
    await secureStorage.write(key: _serverKey, value: server);
    await secureStorage.write(key: _tokenKey, value: token);
    _api.setAccessToken(token, server: server);
    try {
      await loadUser();
    } on FoodStockApiException catch (_) {
      // Die Anmeldung gilt trotzdem. „Optionen“ lädt den Benutzer später nach.
    }
  }

  /// Fragt den Server, wer angemeldet ist und mit welcher Rolle.
  Future<User> loadUser() async {
    final token = _api.accessToken;
    final loaded = User.fromJson(await _api.getJson('/auth/me') as Map<String, dynamic>);
    // Nach dem Abmelden oder einem Serverwechsel gilt die Rolle von vorhin nicht mehr.
    if (!hasToken || token != _api.accessToken) throw FoodStockApiException(401, l10n.pleaseLogIn);
    user.value = loaded;
    if (loaded.role != _lastRole) {
      _lastRole = loaded.role;
      // Nebenher, darauf muss die Anmeldung nicht warten.
      secureStorage
          .write(key: _roleKey, value: loaded.role)
          .catchError((Object e) => debugPrint('Rolle nicht gespeichert: $e'));
    }
    return loaded;
  }

  /// Für alles, was nur Administratoren dürfen. Lehnt der Server es ab, stimmt
  /// die gemerkte Rolle nicht mehr und wird neu geladen.
  Future<T> asAdmin<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FoodStockApiException catch (e) {
      if (e.statusCode != 403) rethrow;
      loadUser().ignore();
      throw FoodStockApiException(403, l10n.adminsOnly);
    }
  }

  /// Prüft den gespeicherten Token. Er wird nur verworfen, wenn der Server ihn
  /// ausdrücklich ablehnt (401), nicht bei Netz- oder Serverfehlern.
  Future<SessionCheck> checkSession() async {
    if (!hasToken) {
      return _api.accessToken == null
          ? const SessionCheck(SessionState.none)
          : SessionCheck(SessionState.expired, message: () => otherServer);
    }
    try {
      return SessionCheck(SessionState.valid, user: await loadUser());
    } on FoodStockApiException catch (e) {
      if (e.isUnauthorized) {
        await logout();
        return SessionCheck(SessionState.expired, message: () => l10n.sessionExpired);
      }
      return SessionCheck(SessionState.unreachable, message: () => e.message);
    }
  }
}
