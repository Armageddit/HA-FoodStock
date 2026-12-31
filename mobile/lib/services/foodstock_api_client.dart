import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'api_config.dart';

/// Fehler beim Zugriff auf das Backend. [message] ist für die Anzeige gedacht.
class FoodStockApiException implements Exception {
  /// HTTP-Status, oder 0 wenn keine Antwort kam.
  final int statusCode;
  final String message;
  const FoodStockApiException(this.statusCode, this.message);

  bool get isOffline => statusCode == 0;
  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}

/// Gemeinsamer HTTP-Zugang aller Services (Singleton).
class FoodStockApiClient {
  static final FoodStockApiClient _instance = FoodStockApiClient._();
  factory FoodStockApiClient() => _instance;
  FoodStockApiClient._();

  /// In Tests durch einen MockClient ersetzbar.
  http.Client httpClient = http.Client();
  Duration timeout = const Duration(seconds: 10);

  /// Wird aufgerufen, wenn der Server eine laufende Anmeldung ablehnt.
  void Function()? onUnauthorized;

  String? _accessToken;
  String? get accessToken => _accessToken;

  /// Adresse, bei der der Token ausgestellt wurde. Nur dorthin wird er geschickt.
  String? _tokenServer;

  /// Ob es für den eingestellten Server eine Anmeldung gibt.
  bool get hasToken => _accessToken != null && _accessToken!.isNotEmpty && _tokenServer == ApiConfig.baseUrl;
  void setAccessToken(String token, {String? server}) {
    _accessToken = token;
    _tokenServer = server ?? ApiConfig.baseUrl;
  }

  void clearAccessToken() => _accessToken = _tokenServer = null;

  Future<dynamic> getJson(String path) => _json('GET', path);
  Future<dynamic> postJson(String path, Map<String, dynamic> body) => _json('POST', path, body: body);
  Future<dynamic> patchJson(String path, Map<String, dynamic> body) => _json('PATCH', path, body: body);

  /// `POST /auth/token` erwartet Formulardaten statt JSON.
  Future<dynamic> login(String username, String password) async =>
      _decode(await send('POST', '/auth/token', form: {'username': username, 'password': password}));

  Future<dynamic> _json(String method, String path, {Map<String, dynamic>? body}) async {
    final token = _accessToken;
    final response = await send(method, path, json: body);
    // Eine späte Ablehnung gilt nicht für eine Anmeldung, die es erst seitdem gibt.
    if (response.statusCode == 401 && hasToken && token == _accessToken) onUnauthorized?.call();
    return _decode(response);
  }

  dynamic _decode(http.Response response) {
    final text = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (text.isEmpty) return null;
      try {
        return jsonDecode(text);
      } on FormatException {
        throw FoodStockApiException(response.statusCode, 'Unerwartete Antwort. Ist das die FoodStock-Adresse?');
      }
    }
    throw FoodStockApiException(response.statusCode, _errorText(response.statusCode, text));
  }

  /// Schickt eine Anfrage. Verbindungsfehler werden zu [FoodStockApiException]
  /// mit Status 0, HTTP-Fehler kommen als normale Antwort zurück.
  Future<http.Response> send(
    String method,
    String path, {
    Map<String, dynamic>? json,
    Map<String, String>? form,
    String? baseUrl,
    Duration? timeout,
  }) async {
    final server = baseUrl ?? ApiConfig.baseUrl;
    final uri = Uri.parse('$server$path');
    Future<http.Response> attempt() async {
      final request = http.Request(method, uri);
      // Der Token geht nur an den Server, der ihn ausgestellt hat, nie an eine
      // Adresse, die gerade erst geprüft wird.
      if (hasToken && server == _tokenServer) {
        request.headers['Authorization'] = 'Bearer $_accessToken';
      }
      if (json != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(json);
      } else if (form != null) {
        request.bodyFields = form;
      }
      return http.Response.fromStream(await httpClient.send(request));
    }

    final limit = timeout ?? this.timeout;
    try {
      try {
        return await attempt().timeout(limit);
      } on http.ClientException {
        // Nach einem WLAN-Wechsel ist die alte Verbindung tot. Nur Lesezugriffe
        // dürfen gefahrlos wiederholt werden.
        if (method != 'GET') rethrow;
        return await attempt().timeout(limit);
      }
    } on TimeoutException {
      throw FoodStockApiException(0, 'Der Server antwortet nicht (${limit.inSeconds} s gewartet).');
    } on SocketException {
      throw const FoodStockApiException(0, 'Server nicht erreichbar. WLAN oder VPN prüfen.');
    } on http.ClientException {
      throw const FoodStockApiException(0, 'Server nicht erreichbar. WLAN oder VPN prüfen.');
    } on HandshakeException {
      throw const FoodStockApiException(0, 'Sichere Verbindung fehlgeschlagen (Zertifikat prüfen).');
    }
  }

  static String _errorText(int status, String body) {
    String? detail;
    try {
      final data = jsonDecode(body);
      final raw = data is Map ? data['detail'] : null;
      if (raw is String) detail = raw;
      if (raw is List) {
        detail = raw
            .whereType<Map>()
            .map((e) => '${(e['loc'] as List?)?.last ?? ''}: ${e['msg'] ?? ''}')
            .join('; ');
      }
    } catch (_) {}
    if (detail != null && detail.isNotEmpty) return detail;
    return switch (status) {
      401 => 'Anmeldung abgelaufen. Bitte neu anmelden.',
      403 => 'Dafür fehlt die Berechtigung.',
      404 => 'Nicht gefunden.',
      >= 500 => 'Serverfehler (HTTP $status).',
      _ => 'Anfrage fehlgeschlagen (HTTP $status).',
    };
  }
}
