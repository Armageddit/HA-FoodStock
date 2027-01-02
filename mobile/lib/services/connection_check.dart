import 'dart:convert';

import '../core/app_language.dart';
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
      true, l10n.checkNoHttps(message: report.message));
}

Future<ConnectionReport> _check(String url) async {
  final invalid = ApiConfig.validate(url);
  if (invalid != null) return ConnectionReport(false, invalid);
  final base = ApiConfig.normalize(url);
  final api = FoodStockApiClient();
  try {
    final health = await api.send('GET', '/health', baseUrl: base, timeout: const Duration(seconds: 6));
    if (health.statusCode == 503) {
      return ConnectionReport(false, l10n.checkNoDatabase);
    }
    if (health.statusCode != 200 || !_isFoodStock(health.body)) {
      return ConnectionReport(false, l10n.checkNotOurs(app: ApiConfig.productName, status: health.statusCode));
    }
    if (!api.hasToken || base != ApiConfig.baseUrl) return ConnectionReport(true, l10n.checkOk);

    final me = await api.send('GET', '/auth/me', baseUrl: base, timeout: const Duration(seconds: 6));
    return switch (me.statusCode) {
      200 => ConnectionReport(true, l10n.checkLoginValid),
      401 => ConnectionReport(true, l10n.checkLoginExpired),
      _ => ConnectionReport(true, l10n.checkLoginUnknown(status: me.statusCode)),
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
