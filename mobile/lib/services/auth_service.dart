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

  final FoodStockApiClient _api = FoodStockApiClient();

  bool get hasToken => _api.hasToken;

  Future<void> loadToken() async {
    final token = await _secure.read(key: _tokenKey);
    if (token != null && token.isNotEmpty) _api.setAccessToken(token);
  }

  Future<void> logout() async {
    _api.clearAccessToken();
    await _secure.delete(key: _tokenKey);
  }

  /// Meldet an und speichert den Token. Wirft [FoodStockApiException].
  Future<void> login(String username, String password) async {
    _api.clearAccessToken();
    final data = await _api.login(username, password);
    final token = data is Map ? data['access_token'] : null;
    if (token is! String || token.isEmpty) {
      throw const FoodStockApiException(200, 'Der Server hat keinen Anmelde-Token geliefert.');
    }
    await _secure.write(key: _tokenKey, value: token);
    _api.setAccessToken(token);
  }

  /// Prüft den gespeicherten Token. Er wird nur verworfen, wenn der Server ihn
  /// ausdrücklich ablehnt (401), nicht bei Netz- oder Serverfehlern.
  Future<SessionCheck> checkSession() async {
    if (!hasToken) return const SessionCheck(SessionState.none);
    try {
      final data = await _api.getJson('/auth/me') as Map<String, dynamic>;
      return SessionCheck(SessionState.valid, user: User.fromJson(data));
    } on FoodStockApiException catch (e) {
      if (e.isUnauthorized) {
        await logout();
        return const SessionCheck(SessionState.expired, message: 'Anmeldung abgelaufen. Bitte neu anmelden.');
      }
      return SessionCheck(SessionState.unreachable, message: e.message);
    }
  }
}
