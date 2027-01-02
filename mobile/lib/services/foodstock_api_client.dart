import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../core/app_language.dart';
import 'api_config.dart';

/// Fehler beim Zugriff auf das Backend. [message] ist für die Anzeige gedacht.
class FoodStockApiException implements Exception {
  /// HTTP-Status, oder 0 wenn keine Antwort kam.
  final int statusCode;
  final String message;

  /// Kürzel des Fehlers, gleich in jeder Sprache. Server vor 1.0.8 schicken keins.
  final String? code;
  const FoodStockApiException(this.statusCode, this.message, {this.code});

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

  /// Zählt erfolgreiche Anfragen. Wer auf den Server wartet, hört hier zu.
  final successes = ValueNotifier(0);

  /// Ob der eingestellte Server zuletzt geantwortet hat.
  bool reachable = true;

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
  Future<dynamic> postJson(String path, Map<String, dynamic> body, {Duration? timeout}) =>
      _json('POST', path, body: body, timeout: timeout);
  Future<dynamic> patchJson(String path, Map<String, dynamic> body) => _json('PATCH', path, body: body);
  Future<dynamic> deleteJson(String path) => _json('DELETE', path);

  /// Schickt eine Datei als Formularfeld `file`. [type] ist z. B. `image/jpeg`.
  Future<dynamic> postFile(String path, Uint8List bytes, String type, {Duration? timeout}) =>
      _json('POST', path, file: (bytes, type), timeout: timeout);

  /// Lädt eine Datei. Ist die mit [etag] noch aktuell, sind die Bytes null.
  Future<(Uint8List? bytes, String? etag)> getFile(String path, {String? etag, Duration? timeout}) async {
    final response = await send('GET', path, headers: {'If-None-Match': ?etag}, timeout: timeout);
    if (response.statusCode == 304) return (null, etag);
    if (response.statusCode != 200) _decode(response);
    return (response.bodyBytes, response.headers['etag']);
  }

  /// `POST /auth/token` erwartet Formulardaten statt JSON.
  Future<dynamic> login(String username, String password) async =>
      _decode(await send('POST', '/auth/token', form: {'username': username, 'password': password}));

  Future<dynamic> _json(String method, String path,
      {Map<String, dynamic>? body, (Uint8List, String)? file, Duration? timeout}) async {
    final server = ApiConfig.baseUrl, token = _accessToken;
    final response = await send(method, path, json: body, file: file, timeout: timeout);
    // Eine späte Ablehnung gilt nicht für eine Anmeldung, die es erst seitdem gibt.
    if (response.statusCode == 401 && hasToken && token == _accessToken) onUnauthorized?.call();
    final data = _decode(response);
    if (server == ApiConfig.baseUrl) successes.value++;
    return data;
  }

  dynamic _decode(http.Response response) {
    final text = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (text.isEmpty) return null;
      try {
        return jsonDecode(text);
      } on FormatException {
        throw FoodStockApiException(response.statusCode, l10n.unexpectedAnswer(app: ApiConfig.productName));
      }
    }
    throw FoodStockApiException(response.statusCode, _errorText(response, text), code: _errorCode(text));
  }

  /// Schickt eine Anfrage. Verbindungsfehler werden zu [FoodStockApiException]
  /// mit Status 0, HTTP-Fehler kommen als normale Antwort zurück.
  Future<http.Response> send(
    String method,
    String path, {
    Map<String, dynamic>? json,
    Map<String, String>? form,
    (Uint8List bytes, String type)? file,
    Map<String, String> headers = const {},
    String? baseUrl,
    Duration? timeout,
  }) async {
    final server = baseUrl ?? ApiConfig.baseUrl;
    final uri = Uri.parse('$server$path');
    // Die Adresse kann sich ändern, während die Anfrage läuft.
    void note(bool answered) {
      if (server == ApiConfig.baseUrl) reachable = answered;
    }

    FoodStockApiException noAnswer(String message) {
      note(false);
      return FoodStockApiException(0, message);
    }

    Future<http.Response> attempt() async {
      final request = file == null ? http.Request(method, uri) : http.MultipartRequest(method, uri);
      // In dieser Sprache antwortet der Server. Ein älterer übersieht es und antwortet deutsch.
      request.headers['Accept-Language'] = l10n.localeName;
      request.headers.addAll(headers);
      // Der Token geht nur an den Server, der ihn ausgestellt hat, nie an eine
      // Adresse, die gerade erst geprüft wird.
      if (hasToken && server == _tokenServer) {
        request.headers['Authorization'] = 'Bearer $_accessToken';
      }
      if (request is http.MultipartRequest) {
        final (bytes, type) = file!;
        // Ohne ausdrücklichen Typ lehnt das Backend die Datei ab.
        request.files.add(
            http.MultipartFile.fromBytes('file', bytes, filename: 'bild', contentType: http.MediaType.parse(type)));
      } else if (request is http.Request && json != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(json);
      } else if (request is http.Request && form != null) {
        request.bodyFields = form;
      }
      final response = await http.Response.fromStream(await httpClient.send(request));
      note(true);
      return response;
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
      // Nur Bilder werden mit eigenem Zeitlimit gesendet. Der Server sucht dann womöglich noch
      // bei Open Food Facts, und die nächste Buchung soll deshalb nicht warten.
      if (timeout != null && method == 'POST') {
        throw FoodStockApiException(0, l10n.serverStillBusy(seconds: limit.inSeconds));
      }
      throw noAnswer(l10n.serverNoAnswer(seconds: limit.inSeconds));
    } on SocketException {
      throw noAnswer(l10n.serverOffline);
    } on http.ClientException {
      throw noAnswer(l10n.serverOffline);
    } on HandshakeException {
      throw noAnswer(l10n.tlsFailed);
    }
  }

  static String? _errorCode(String body) {
    try {
      final data = jsonDecode(body);
      return data is Map && data['code'] is String ? data['code'] as String : null;
    } on FormatException {
      return null;
    }
  }

  static String _errorText(http.Response response, String body) {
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
    final status = response.statusCode, wait = int.tryParse(response.headers['retry-after'] ?? '');
    return switch (status) {
      401 => l10n.sessionExpired,
      403 => l10n.notAllowed,
      404 => l10n.notFound,
      429 when wait != null => l10n.tooManyAttempts(n: wait),
      429 => l10n.tooManyAttemptsLater,
      >= 500 => l10n.serverError(status: status),
      _ => l10n.requestFailed(status: status),
    };
  }
}
