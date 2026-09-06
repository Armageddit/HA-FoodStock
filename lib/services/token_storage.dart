import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class TokenStorage {
  static const _ks = FlutterSecureStorage();

  static const _key = 'foodstock_access_token';

  static Future<void> save(String token) async => await _ks.write(key: _key, value: token);

  static Future<String?> read() async => await _ks.read(key: _key);

  static Future<void> delete() async => await _ks.delete(key: _key);
}
