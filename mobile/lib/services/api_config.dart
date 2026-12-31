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
