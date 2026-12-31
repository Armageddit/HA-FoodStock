import 'dart:convert';
import 'dart:developer' as developer;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:foodstockmobile/services/foodstock_api_client.dart';
import 'package:foodstockmobile/models/user.dart';

/// Persistenter, verschlüsselter Token-Speicher.
/// Benutzername/Passwort werden NIEMALS gespeichert.
class AuthService {
  static const _tokenKey = 'foodstock_access_token';

  final FlutterSecureStorage _secure;
  final FoodStockApiClient _api;

  AuthService({FlutterSecureStorage? secure, FoodStockApiClient? api})
      : _secure = secure ?? const FlutterSecureStorage(
            aOptions: AndroidOptions(encryptedSharedPreferences: true),
          ),
        _api = api ?? FoodStockApiClient();

  // --- Token Persistenz (nur Token, NIE Benutzername/Passwort) ---

  Future<void> saveToken(String token) async {
    await _secure.write(key: _tokenKey, value: token);
    _api.setAccessToken(token);
  }

  Future<String?> loadToken() async {
    final token = await _secure.read(key: _tokenKey);
    if (token != null && token.isNotEmpty) {
      _api.setAccessToken(token);
    }
    return token;
  }

  Future<void> deleteToken() async {
    await _secure.delete(key: _tokenKey);
    _api.clearAccessToken();
  }

  bool get hasToken => _api.accessToken != null && _api.accessToken!.isNotEmpty;

  // --- Login mit echtem HTTP-Status (keine Credentials loggen) ---
  /// Führt /auth/token aus, speichert bei 200 den Token, gibt Status zurück.
  /// Token/Passwort werden nicht ausgegeben — nur Status-Code & Länge.
  /// Gibt (success, errorMessage) zurück. Error-Message enthält nur Status/Typ, nie Token oder Credentials.
  Future<(bool, String?)> login(String username, String password) async {
    try {
      final url = '${_api.baseUrl.endsWith('/') ? _api.baseUrl : _api.baseUrl}/auth/token';
      developer.log('AUTH_REQ url=${url.replaceAll('http://', 'http://')} method=POST contentType=application/x-www-form-urlencoded usernameLength=${username.length} passwordLength=${password.length}', name: 'FoodStock.Auth');
      final resp = await _api.loginToken(username, password);
      final status = resp.statusCode;
      if (status == 200) {
        String? token;
        try { final body = jsonDecode(resp.body) as Map<String, dynamic>; token = body['access_token']?.toString() ?? body['token']?.toString(); } catch (_) {}
        if (token != null && token.isNotEmpty) { await saveToken(token); developer.log('AUTH_DIAG status=200 tokenPresent=true tokenLength=${token.length}', name: 'FoodStock.Auth'); return (true, null); }
        else { developer.log('AUTH_DIAG status=200 tokenPresent=false tokenLength=0', name: 'FoodStock.Auth'); return (true, null); }
      }
      final msg = status == 401 ? 'Ungültige Zugangsdaten' : status == 400 ? 'Ungültige Anfrage' : status == 404 ? 'Dienst nicht gefunden' : status == 403 ? 'Zugriff verweigert' : (status >= 500 ? 'Server-Fehler' : 'Anmeldung fehlgeschlagen');
      developer.log('AUTH_DIAG status=$status tokenPresent=false message=${msg.replaceAll(' ', '_')}', name: 'FoodStock.Auth');
      return (false, 'Anmeldung fehlgeschlagen (HTTP $status): $msg');
    } on FoodStockApiException catch (e) {
      final msg = e.statusCode == 401 ? 'Ungültige Zugangsdaten' : e.statusCode == 400 ? 'Ungültige Anfrage' : e.statusCode == 404 ? 'Dienst nicht gefunden' : e.statusCode == 403 ? 'Zugriff verweigert' : (e.statusCode >= 500 ? 'Server-Fehler' : 'Netzwerk-/Verbindungsfehler');
      developer.log('AUTH_DIAG exception type=${e.runtimeType} code=${e.statusCode} message=${msg.replaceAll(' ', '_')}', name: 'FoodStock.Auth');
      return (false, 'Anmeldung fehlgeschlagen (HTTP ${e.statusCode}): $msg');
    } catch (e) {
      developer.log('AUTH_DIAG exception type=${e.runtimeType}', name: 'FoodStock.Auth');
      return (false, 'Anmeldung fehlgeschlagen (Netzwerk-/Verbindungsfehler)');
    }
  }

  // --- /auth/me : Token gegen Backend prüfen ---

  Future<User?> verifyStoredToken() async {
    try {
      final resp = await _api.authMe();
      if (resp.statusCode == 200) {
        try {
          final user = User.fromJson(jsonDecode(resp.body));
          return user;
        } catch (e) {
          return null;
        }
      }
      developer.log('AUTH_DEBUG verifyStoredToken: /auth/me status=${resp.statusCode}', name: 'FoodStock.Auth');
      await deleteToken();
      return null;
    } catch (_) {
      return null;
    }
  }

  // --- /auth/me : Token + Reconnect ---

  Future<User?> reconnect() async {
    developer.log('AUTH_DEBUG reconnect: start (will call verifyStoredToken)', name: 'FoodStock.Auth');
    final result = await verifyStoredToken();
    developer.log('AUTH_DEBUG reconnect: done result=${result != null ? 'user_found' : 'null'}', name: 'FoodStock.Auth');
    return result;
  }

  // --- Aliase für main.dart ---

  Future<User?> restoreSession() => verifyStoredToken();
  Future<User?> getCurrentUser() => verifyStoredToken();

  /// Alias — jetzt echte Login-Implementierung (oben)
  /// Diese Methode bleibt als Fallback erhalten.
  @Deprecated('Verwende login(username, password) für echte Auth')
  Future<bool> hasValidSession() async => hasToken;

  Future<void> logout() => deleteToken();
}
