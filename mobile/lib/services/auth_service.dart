import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/user.dart';
import 'foodstock_api_client.dart';

enum SessionState { none, valid, expired, unreachable }

class SessionCheck {
  final SessionState state;
  final User? user;
  final String? message;
  const SessionCheck(this.state, {this.user, this.message});
}

/// Anmeldung am Backend. Gespeichert wird nur der Token, nie das Passwort.
class AuthService {
  static const _tokenKey = 'foodstock_access_token';
  static const _secure = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  /// Wer angemeldet ist, null solange unbekannt.
  static final user = ValueNotifier<User?>(null);
  static bool get isAdmin => user.value?.role == 'admin';

  final FoodStockApiClient _api = FoodStockApiClient();

  bool get hasToken => _api.hasToken;

  Future<void> loadToken() async {
    final token = await _secure.read(key: _tokenKey);
    if (token != null && token.isNotEmpty) _api.setAccessToken(token);
  }

  Future<void> logout() async {
    _api.clearAccessToken();
    user.value = null;
    await _secure.delete(key: _tokenKey);
  }

  /// Meldet an und speichert den Token. Wirft [FoodStockApiException].
  Future<void> login(String username, String password) async {
    _api.clearAccessToken();
    user.value = null;
    final data = await _api.login(username, password);
    final token = data is Map ? data['access_token'] : null;
    if (token is! String || token.isEmpty) {
      throw const FoodStockApiException(200, 'Der Server hat keinen Anmelde-Token geliefert.');
    }
    await _secure.write(key: _tokenKey, value: token);
    _api.setAccessToken(token);
    try {
      await loadUser();
    } on FoodStockApiException catch (_) {
      // Die Anmeldung gilt trotzdem. „Optionen“ lädt den Benutzer später nach.
    }
  }

  /// Fragt den Server, wer angemeldet ist und mit welcher Rolle.
  Future<void> loadUser() async =>
      user.value = User.fromJson(await _api.getJson('/auth/me') as Map<String, dynamic>);

  /// Für alles, was nur Administratoren dürfen. Lehnt der Server es ab, stimmt
  /// die gemerkte Rolle nicht mehr und wird neu geladen.
  Future<T> asAdmin<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FoodStockApiException catch (e) {
      if (e.statusCode != 403) rethrow;
      loadUser().ignore();
      throw const FoodStockApiException(403, 'Das dürfen nur Administratoren.');
    }
  }

  /// Prüft den gespeicherten Token. Er wird nur verworfen, wenn der Server ihn
  /// ausdrücklich ablehnt (401), nicht bei Netz- oder Serverfehlern.
  Future<SessionCheck> checkSession() async {
    if (!hasToken) return const SessionCheck(SessionState.none);
    try {
      final data = await _api.getJson('/auth/me') as Map<String, dynamic>;
      user.value = User.fromJson(data);
      return SessionCheck(SessionState.valid, user: user.value);
    } on FoodStockApiException catch (e) {
      if (e.isUnauthorized) {
        await logout();
        return const SessionCheck(SessionState.expired, message: 'Anmeldung abgelaufen. Bitte neu anmelden.');
      }
      return SessionCheck(SessionState.unreachable, message: e.message);
    }
  }
}
