import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../core/app_version.dart';
import '../models/package_size.dart';
import '../models/scan_result.dart';
import 'api_config.dart';
import 'foodstock_api_client.dart';
import 'public_images.dart';

/// Angaben zu einem Barcode direkt von Open Food Facts, wenn der eigene Server nicht erreichbar
/// ist. Sonst fragt der Server.
///
/// Dort kommt nur der Barcode an, dazu Name und Version der App: nichts über den Nutzer, den
/// Server oder die Anmeldung, auch nicht die Sprache.
abstract final class PublicProducts {
  static const host = 'world.openfoodfacts.org';
  static const timeout = Duration(seconds: 8);
  static const maxBytes = 256 * 1024;

  /// Dieselben wie beim Server.
  static const _fields = 'product_name,brands,categories,image_url,quantity';

  /// Das zuletzt gefundene, damit eine Rückkehr in die App nicht noch einmal fragt.
  static (String, ProductSuggestion?)? _last;

  /// Wie ein Neustart der App.
  @visibleForTesting
  static void restart() => _last = null;

  /// Ob die Prüfziffer stimmt. Anderes als einen Barcode erfährt Open Food Facts nicht.
  static bool isBarcode(String code) {
    if (!RegExp(r'^(\d{8}|\d{12,14})$').hasMatch(code)) return false;
    var sum = 0;
    for (var i = 0; i < code.length; i++) {
      sum += int.parse(code[code.length - 1 - i]) * (i.isOdd ? 3 : 1);
    }
    return sum % 10 == 0;
  }

  /// null, wenn Open Food Facts den Barcode nicht kennt. Wirft, wenn von dort keine brauchbare
  /// Antwort kommt.
  static Future<ProductSuggestion?> find(String barcode) async {
    if (_last case (final code, final known) when code == barcode) return known;
    final found = await _find(barcode);
    _last = (barcode, found);
    return found;
  }

  static Future<ProductSuggestion?> _find(String barcode) async {
    if (!isBarcode(barcode)) throw const FormatException('Kein Barcode');
    final url = Uri.https(host, '/api/v2/product/$barcode.json', {'fields': _fields});
    final data = jsonDecode(utf8.decode(await _load(url), allowMalformed: true));
    // Ein fremdes WLAN antwortet auf alles mit seiner Anmeldeseite.
    if (data is! Map || data['status'] is! int) throw const FormatException('Keine Antwort von Open Food Facts');
    final item = data['product'];
    if (data['status'] != 1 || item is! Map) return null;
    String? text(String key) => publicText(item[key]);
    final name = text('product_name'), brand = text('brands');
    final image = Uri.tryParse(publicText(item['image_url'], max: 2000) ?? '');
    if ((name ?? '').isEmpty && (brand ?? '').isEmpty) return null;
    return ProductSuggestion(
      barcode: barcode,
      name: name,
      manufacturer: brand,
      category: text('categories'),
      packageSize: piecesIn([text('quantity'), name]),
      remoteImageUrl: image != null && PublicImages.isAllowed(image) ? '$image' : null,
    );
  }

  static Future<Uint8List> _load(Uri url) async {
    final end = clock.now().add(timeout);
    Duration left() => end.difference(clock.now());
    // Nicht über `FoodStockApiClient.send`, dort kämen Anmeldung und Sprache dazu.
    final request = http.Request('GET', url)
      ..followRedirects = false
      ..headers['User-Agent'] = '${ApiConfig.productName}/${appVersion.split('+').first}'
      // Ungepackt, sonst kann aus einer kleinen Antwort eine riesige werden.
      ..headers['Accept-Encoding'] = 'identity';
    final response = await FoodStockApiClient().httpClient.send(request).timeout(left());
    // Einen unbekannten Barcode beantwortet Open Food Facts mit 404. Eine Weiterleitung führt
    // woandershin, ihr folgt die App nicht.
    if (response.statusCode != 200 && response.statusCode != 404) {
      response.stream.listen(null).cancel().ignore();
      throw http.ClientException('HTTP ${response.statusCode}', url);
    }
    final bytes = BytesBuilder(copy: false), all = Completer<void>();
    final reading = response.stream.listen((part) {
      bytes.add(part);
      if (bytes.length > maxBytes && !all.isCompleted) {
        all.completeError(http.ClientException('Die Antwort ist zu groß', url));
      }
    }, onError: all.completeError, onDone: all.complete, cancelOnError: true);
    try {
      await all.future.timeout(left());
    } finally {
      reading.cancel().ignore();
    }
    return bytes.takeBytes();
  }
}
