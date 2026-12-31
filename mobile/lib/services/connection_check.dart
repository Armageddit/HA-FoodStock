import 'dart:convert';

import 'api_config.dart';
import 'foodstock_api_client.dart';

class ConnectionReport {
  final bool ok;
  final String message;
  const ConnectionReport(this.ok, this.message);
}

/// Prüft eine Backend-Adresse, ohne sie zu speichern oder die Anmeldung zu verändern.
/// Zugangsdaten bekommt dabei nur der Server, bei dem man angemeldet ist.
Future<ConnectionReport> checkConnection(String url) async {
  final report = await _check(url);
  if (!report.ok || !ApiConfig.isUnprotected(url)) return report;
  return ConnectionReport(
      true, '${report.message}\nOhne https könnten andere im Internet das Passwort mitlesen.');
}

Future<ConnectionReport> _check(String url) async {
  final invalid = ApiConfig.validate(url);
  if (invalid != null) return ConnectionReport(false, invalid);
  final base = ApiConfig.normalize(url);
  final api = FoodStockApiClient();
  try {
    final health = await api.send('GET', '/health', baseUrl: base, timeout: const Duration(seconds: 6));
    if (health.statusCode == 503) {
      return const ConnectionReport(false, 'Server läuft, erreicht aber seine Datenbank nicht.');
    }
    if (health.statusCode != 200 || !_isFoodStock(health.body)) {
      return ConnectionReport(false, 'Unter dieser Adresse antwortet kein FoodStock (HTTP ${health.statusCode}).');
    }
    if (!api.hasToken || base != ApiConfig.baseUrl) return const ConnectionReport(true, 'Verbunden. Server und Datenbank antworten.');

    final me = await api.send('GET', '/auth/me', baseUrl: base, timeout: const Duration(seconds: 6));
    return switch (me.statusCode) {
      200 => const ConnectionReport(true, 'Verbunden. Die gespeicherte Anmeldung ist gültig.'),
      401 => const ConnectionReport(true, 'Verbunden, aber die gespeicherte Anmeldung ist abgelaufen.'),
      _ => ConnectionReport(true, 'Verbunden. Anmeldung nicht prüfbar (HTTP ${me.statusCode}).'),
    };
  } on FoodStockApiException catch (e) {
    return ConnectionReport(false, e.message);
  }
}

bool _isFoodStock(String body) {
  try {
    final data = jsonDecode(body);
    return data is Map && data['status'] == 'healthy';
  } catch (_) {
    return false;
  }
}
