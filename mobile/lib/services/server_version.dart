import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_language.dart';
import 'api_config.dart';
import 'foodstock_api_client.dart';

/// Welche FoodStock-Version auf dem eingestellten Server läuft.
///
/// Packungswahl und Produktbilder brauchen [needed]. Ein älterer Server übersieht
/// die gewählte Packung stillschweigend und bucht dann womöglich eine andere.
abstract final class ServerVersion {
  static const needed = '1.0.4', maintenance = '1.0.6', severalBarcodes = '1.0.7';
  static const _key = 'server_version';

  static String? _server, _version;

  /// Ob der Server nach dem zuletzt bekannten Stand neu genug ist.
  static bool get isRecent => _server == ApiConfig.baseUrl && isAtLeast(_version, needed);

  /// Ob der Server sich „Stück pro Packung“ merkt.
  static bool get hasPackageSize => _server == ApiConfig.baseUrl && isAtLeast(_version, '1.0.5');

  /// Ob der Server Wartungsaufgaben kennt.
  static bool get hasMaintenance => _server == ApiConfig.baseUrl && isAtLeast(_version, maintenance);

  /// Ob sie sich bei einem bekannten Produkt mit dem Einlagern ändern lässt.
  static bool get canChangePackageSize => _server == ApiConfig.baseUrl && isAtLeast(_version, '1.0.6');

  /// Ob ein Produkt mehrere Barcodes haben kann, jeder mit eigener Packungsgröße.
  static bool get hasSeveralBarcodes => _server == ApiConfig.baseUrl && isAtLeast(_version, severalBarcodes);

  /// Liest, was für die Zeit ohne Verbindung gemerkt ist.
  static Future<void> load() async {
    if (_server == ApiConfig.baseUrl) return;
    try {
      final text = (await SharedPreferences.getInstance()).getString(_key);
      if (text == null) return;
      final saved = jsonDecode(text) as Map<String, dynamic>;
      _server = saved['server'] as String;
      _version = saved['version'] as String?;
    } catch (e) {
      debugPrint('Serverversion nicht lesbar: $e');
    }
  }

  /// Fragt den Server. Antwortet er nicht, bleibt der gemerkte Stand.
  static Future<void> refresh() async {
    try {
      await _fetch();
    } on FoodStockApiException catch (e) {
      debugPrint('Serverversion nicht abgerufen: $e');
      await load();
    }
  }

  /// Fragt den Server und wirft [FoodStockApiException], wenn er nicht antwortet
  /// oder älter als [minimum] ist. [what] nennt in der Meldung, wofür.
  static Future<void> require([String? what, String minimum = needed]) async {
    final server = ApiConfig.baseUrl, version = await _fetch();
    // Was jetzt folgt, war für den gefragten Server gedacht.
    if (server != ApiConfig.baseUrl) throw FoodStockApiException(0, l10n.serverChanged);
    if (!isAtLeast(version, minimum)) {
      throw FoodStockApiException(409, tooOld(what ?? l10n.forThis, minimum));
    }
  }

  /// Hinweis, wenn der Server für [what] zu alt ist.
  static String tooOld(String what, [String version = needed]) =>
      l10n.serverTooOld(what: what, app: ApiConfig.productName, version: version);

  static Future<String?> _fetch() async {
    final server = ApiConfig.baseUrl;
    final data = await FoodStockApiClient().getJson('/');
    if (data is! Map || data['application'] != 'FoodStock') {
      throw FoodStockApiException(200, l10n.unexpectedAnswer(app: ApiConfig.productName));
    }
    final version = data['version']?.toString();
    if (server == ApiConfig.baseUrl && (server != _server || version != _version)) {
      _server = server;
      _version = version;
      try {
        await (await SharedPreferences.getInstance())
            .setString(_key, jsonEncode({'server': server, 'version': version}));
      } catch (e) {
        debugPrint('Serverversion nicht gespeichert: $e');
      }
    }
    return version;
  }

  @visibleForTesting
  static bool isAtLeast(String? version, String minimum) => _rank(version) >= _rank(minimum);

  /// Eine Zahl zum Vergleichen, denn als Text wäre 1.0.10 kleiner als 1.0.4.
  static int _rank(String? version) {
    final parts = RegExp(r'^(\d+)\.(\d+)\.(\d+)').firstMatch(version ?? '');
    return parts == null ? -1 : [1, 2, 3].fold(0, (rank, i) => rank * 1000 + int.parse(parts[i]!));
  }

  /// Wie ein Neustart der App.
  @visibleForTesting
  static void restart() => _server = _version = null;
}
