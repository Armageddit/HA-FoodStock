import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AppConfigStorage {
  static const _ks = FlutterSecureStorage();
  static const _key = 'foodstock_home_url';

  static Future<void> saveUrl(String url) async => await _ks.write(key: _key, value: url);

  static Future<String?> readUrl() async => await _ks.read(key: _key);

  static Future<void> deleteUrl() async => await _ks.delete(key: _key);
}
