import 'dart:async';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'foodstock_api_client.dart';
import 'product_images.dart' show imageType;

/// Bilder von Open Food Facts, nur zum Ansehen vor der Wahl. Dem Produkt gibt sie
/// der Server, er holt sie selbst.
abstract final class PublicImages {
  static const timeout = Duration(seconds: 20);
  static const maxBytes = 10 * 1024 * 1024;

  /// Das zuletzt verlangte. So ist es schon da, wenn die Auswahl erscheint, und
  /// wird beim Zurückkehren nicht noch einmal geladen.
  static (String, Future<Uint8List>)? _last;

  /// Wie ein Neustart der App.
  @visibleForTesting
  static void restart() => _last = null;

  /// Die Adresse kommt von außen. Gefragt wird nur Open Food Facts selbst, und nur über https.
  static bool isAllowed(Uri url) =>
      url.scheme == 'https' &&
      url.port == 443 &&
      url.userInfo.isEmpty &&
      (url.host == 'openfoodfacts.org' || url.host.endsWith('.openfoodfacts.org'));

  /// Lädt das Bild. Wirft, wenn es nicht zu bekommen ist, der nächste Aufruf versucht
  /// es dann neu. Mit [again] auch, wenn es zwar da ist, sich aber nicht anzeigen lässt.
  static Future<Uint8List> load(String url, {bool again = false}) {
    if (_last case (final known, final image) when known == url && !again) return image;
    final image = _load(url);
    _last = (url, image);
    image.then((_) {}, onError: (_) {
      if (identical(_last?.$2, image)) _last = null;
    });
    return image;
  }

  static Future<Uint8List> _load(String text) async {
    final end = clock.now().add(timeout);
    Duration left() => end.difference(clock.now());
    var url = Uri.parse(text);
    // Weiterleitungen einzeln: Auch ihr Ziel muss bei Open Food Facts liegen.
    for (var i = 0; i < 4; i++) {
      if (!isAllowed(url)) throw const FormatException('Keine Adresse von Open Food Facts');
      // Am gemeinsamen Zugang vorbei an `send`, denn dort käme die Anmeldung des eigenen Servers dazu.
      final response =
          await FoodStockApiClient().httpClient.send(http.Request('GET', url)..followRedirects = false).timeout(left());
      final parts = response.stream.timeout(left());
      final target = response.headers['location'];
      if (response.statusCode ~/ 100 == 3 && target != null) {
        await parts.listen(null).cancel();
        url = url.resolve(target);
        continue;
      }
      if (response.statusCode != 200) {
        await parts.listen(null).cancel();
        throw http.ClientException('HTTP ${response.statusCode}', url);
      }
      final bytes = BytesBuilder(copy: false);
      await for (final part in parts) {
        bytes.add(part);
        if (bytes.length > maxBytes) throw http.ClientException('Das Bild ist zu groß', url);
        if (left() <= Duration.zero) throw TimeoutException('Das Bild braucht zu lange', timeout);
      }
      final image = bytes.takeBytes();
      // Ein fremdes WLAN antwortet auf alles mit seiner Anmeldeseite.
      if (imageType(image) == null) throw http.ClientException('Die Antwort ist kein Bild', url);
      return image;
    }
    throw const FormatException('Zu viele Weiterleitungen');
  }
}
