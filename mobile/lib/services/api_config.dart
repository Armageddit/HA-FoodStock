import 'dart:io';

import '../core/app_language.dart';
import 'app_config_storage.dart';

/// Adresse des FoodStock-Backends. Wird dauerhaft gespeichert und beim
/// App-Start über [load] wieder eingelesen.
class ApiConfig {
  /// Name von App und Server. Er steht nur hier, in den Texten der App heißt er `{app}`.
  static const productName = 'FoodStock';

  /// So nennt sich die App auf Startseite und Anmeldung. Die Testversion wird mit eigenem
  /// Namen und der Adresse des Test-Servers gebaut.
  static const appName = String.fromEnvironment('FOODSTOCK_NAME', defaultValue: productName);

  /// Vorgabe beim ersten Start.
  static const defaultBaseUrl = String.fromEnvironment('FOODSTOCK_URL', defaultValue: 'http://192.168.66.10:8002');

  static String _baseUrl = defaultBaseUrl;
  static String get baseUrl => _baseUrl;

  static Future<void> load() async {
    final saved = await AppConfigStorage.readUrl();
    if (saved != null && saved.trim().isNotEmpty) _baseUrl = normalize(saved);
  }

  static Future<void> setBaseUrl(String url) async {
    _baseUrl = normalize(url);
    await AppConfigStorage.saveUrl(_baseUrl);
  }

  /// Ergänzt ein fehlendes `http://` und entfernt Schrägstriche am Ende.
  static String normalize(String url) {
    var value = url.trim();
    if (value.isEmpty) return value;
    if (!value.contains('://')) value = 'http://$value';
    return value.replaceFirst(RegExp(r'/+$'), '');
  }

  /// Ob ein Passwort auf dem Weg zu [url] unverschlüsselt durchs Internet ginge:
  /// ohne https und weder im Heimnetz noch in einem VPN wie Tailscale (100.64.x).
  static bool isUnprotected(String url) {
    final uri = Uri.tryParse(normalize(url));
    if (uri == null || uri.host.isEmpty || uri.scheme != 'http') return false;
    final ip = InternetAddress.tryParse(uri.host);
    if (ip != null) {
      final [a, b, ...] = ip.rawAddress;
      if (ip.type == InternetAddressType.IPv6) return !(ip.isLoopback || a == 0xfd || a == 0xfe && b >> 6 == 2);
      return !(a == 10 ||
          a == 127 ||
          a == 169 && b == 254 ||
          a == 172 && b >= 16 && b < 32 ||
          a == 192 && b == 168 ||
          a == 100 && b >= 64 && b < 128);
    }
    // Einfache Rechnernamen und die üblichen Endungen gibt es nur im Heimnetz,
    // „ts.net“ nur in Tailscale. „3232235786“ und „0x5db8d822“ sind IP-Adressen.
    final host = uri.host.toLowerCase().replaceFirst(RegExp(r'\.$'), '');
    return !RegExp(r'^(?!\d+$|0x)[^.]+$|\.(?:local|localdomain|home|home\.arpa|lan|internal|ts\.net)$|'
            r'(?:^|\.)(?:fritz\.box|speedport\.ip)$')
        .hasMatch(host);
  }

  /// Fehlermeldung für ein Eingabefeld, oder null wenn die Adresse brauchbar ist.
  static String? validate(String? url) {
    if (url == null || url.trim().isEmpty) return l10n.enterAddress;
    final uri = Uri.tryParse(normalize(url));
    if (uri == null || uri.host.isEmpty || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return l10n.invalidAddress;
    }
    return null;
  }
}
