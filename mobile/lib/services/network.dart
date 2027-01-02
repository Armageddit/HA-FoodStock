import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Was Android über das Netz weiß, in dem das Handy gerade ist. Die Gegenseite steht in
/// `MainActivity.kt`.
abstract final class Network {
  static const _channel = MethodChannel('foodstock/network');

  /// Ob Daten hier nichts kosten, zum Beispiel im WLAN zu Hause. Mit einem VPN zählt das Netz
  /// darunter, sofern die VPN-App das nicht anders meldet. Im Zweifel false.
  static Future<bool> isUnmetered() => ask();

  /// In Tests ersetzbar.
  @visibleForTesting
  static Future<bool> Function() ask = askAndroid;

  static Future<bool> askAndroid() async {
    try {
      return await _channel.invokeMethod<bool>('isMetered') == false;
    } catch (e) {
      debugPrint('Netz nicht bekannt: $e');
      return false;
    }
  }
}
