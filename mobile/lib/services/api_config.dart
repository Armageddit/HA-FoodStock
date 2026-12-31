class ApiConfig {
  static String _baseUrl = 'http://192.168.66.10:8002';
  static String get baseUrl => _baseUrl;
  static bool get isConfigured => _baseUrl.isNotEmpty;
  static Future<void> load() async {}
  static Future<void> setBaseUrl(String url) async => _baseUrl = url;
}
