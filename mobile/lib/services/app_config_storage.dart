import 'secure_storage.dart';

class AppConfigStorage {
  static const _key = 'foodstock_home_url';

  static Future<void> saveUrl(String url) async => await secureStorage.write(key: _key, value: url);

  static Future<String?> readUrl() async => await secureStorage.read(key: _key);

  static Future<void> deleteUrl() async => await secureStorage.delete(key: _key);
}
