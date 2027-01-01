import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ob dieses Handy die Wartungsaufgaben zeigt. Wer sie nicht eingeschaltet hat,
/// sieht außer dem Schalter in den Optionen nichts davon.
abstract final class MaintenanceSetting {
  static const _key = 'show_maintenance';

  static final enabled = ValueNotifier(false);

  static Future<void> load() async =>
      enabled.value = (await SharedPreferences.getInstance()).getBool(_key) ?? false;

  static Future<void> save(bool value) async {
    enabled.value = value;
    await (await SharedPreferences.getInstance()).setBool(_key, value);
  }
}
