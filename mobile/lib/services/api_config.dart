import 'dart:io';

import 'app_config_storage.dart';

/// Adresse des FoodStock-Backends. Wird dauerhaft gespeichert und beim
/// App-Start über [load] wieder eingelesen.
class ApiConfig {
  static const defaultBaseUrl = 'http://192.168.66.10:8002';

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
      if (ip.type == InternetAddressType.IPv6) return !ip.isLoopback && a != 0xfd;
      return !(a == 10 ||
          a == 127 ||
          a == 172 && b >= 16 && b < 32 ||
          a == 192 && b == 168 ||
          a == 100 && b >= 64 && b < 128);
    }
    // Einfache Rechnernamen und die üblichen Endungen gibt es nur im Heimnetz.
    final host = uri.host.toLowerCase().replaceFirst(RegExp(r'\.$'), '');
    return !RegExp(r'^(?!\d+$)[^.]+$|\.(?:local|home|lan)$|(?:^|\.)fritz\.box$').hasMatch(host);
  }

  /// Fehlermeldung für ein Eingabefeld, oder null wenn die Adresse brauchbar ist.
  static String? validate(String? url) {
    if (url == null || url.trim().isEmpty) return 'Bitte Adresse eingeben';
    final uri = Uri.tryParse(normalize(url));
    if (uri == null || uri.host.isEmpty || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return 'Ungültige Adresse, z. B. 192.168.1.10:8000';
    }
    return null;
  }
}
