import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import 'api_config.dart';
import 'foodstock_api_client.dart';

/// Produktbilder vom Server, auf dem Handy zwischengespeichert.
///
/// Je Serveradresse gibt es einen Ordner und darin je Produkt eine Datei: erst
/// eine Zeile JSON mit ETag und Bildstand (`imageVersion`), dahinter das Bild.
/// Stimmt der Stand, wird der Server nicht gefragt. Sonst schickt er das Bild
/// nur, wenn es sich wirklich geändert hat.
abstract final class ProductImages {
  /// Unter Android der Ordner `code_cache` der App. Das System leert ihn beim
  /// Aktualisieren der App, danach lädt sie die Bilder neu.
  @visibleForTesting
  static Directory root = Directory('${Directory.systemTemp.path}/produktbilder');

  /// Darüber verschwindet, was am längsten nicht zu sehen war.
  @visibleForTesting
  static int maxBytes = 50 * 1024 * 1024;

  /// Ein Bild darf 10 MB groß sein, und Open Food Facts bekommt vom Server 20 s.
  static const timeout = Duration(seconds: 30);
  static const _parallel = 4, _pause = Duration(minutes: 1);

  static final _api = FoodStockApiClient();

  /// Wann ein Bild zuletzt nicht zu bekommen war, damit nicht jedes Blättern neu fragt.
  static final _failed = <(String, int, String), DateTime>{};

  /// Liefert das Bild und ob es zu [version] gehört. Ohne Verbindung kann es ein
  /// älteres sein. Wirft [FoodStockApiException], wenn keins zu bekommen ist.
  static Future<(Uint8List, bool current)> load(String server, int id, String version) async {
    final file = _file(server, id), key = (server, id, version);
    final saved = await _read(file);
    if (saved != null && version.isNotEmpty && saved.version == version) {
      file.setLastModified(DateTime.now()).ignore();
      return (saved.bytes, true);
    }
    final failed = _failed[key];
    if (failed == null || clock.now().difference(failed) > _pause) {
      try {
        final fresh = await _inTurn(() => _download(server, id, saved));
        _failed.remove(key);
        await _write(file, fresh.$2, version, fresh.$1);
        return (fresh.$1, true);
      } on FoodStockApiException catch (e) {
        debugPrint('Bild von Produkt $id nicht geladen: $e');
        if (!e.isOffline) _failed[key] = clock.now();
        if (e.statusCode == 404) {
          await forget(id);
          rethrow;
        }
      }
    }
    if (saved != null) return (saved.bytes, false);
    throw const FoodStockApiException(0, 'Kein Bild.');
  }

  static Future<(Uint8List, String? etag)> _download(String server, int id, _Saved? saved) async {
    // Beides kann sich geändert haben, während andere Bilder an der Reihe waren.
    if (server != ApiConfig.baseUrl || !_api.reachable) throw const FoodStockApiException(0, 'Keine Verbindung.');
    final (bytes, etag) = await _api.getFile('/products/$id/image', etag: saved?.etag, timeout: timeout);
    if (bytes == null) return (saved!.bytes, etag);
    // Ein fremdes WLAN antwortet auf alles mit seiner Anmeldeseite.
    if (imageType(bytes) == null) throw const FoodStockApiException(200, 'Die Antwort ist kein Bild.');
    return (bytes, etag);
  }

  /// Verwirft das gemerkte Bild eines Produkts beim eingestellten Server.
  static Future<void> forget(int id) async {
    try {
      await _file(ApiConfig.baseUrl, id).delete();
    } on FileSystemException {
      // Es war keins da.
    }
  }

  // ─── Reihenfolge ─────────────────────────────────────────────────────

  static int _loading = 0;
  static final _waiting = <Completer<void>>[];

  /// Höchstens [_parallel] zugleich. Das zuletzt verlangte kommt zuerst dran,
  /// beim Blättern ist es das, was gerade zu sehen ist.
  static Future<T> _inTurn<T>(Future<T> Function() job) async {
    if (_loading < _parallel) {
      _loading++;
    } else {
      final turn = Completer<void>();
      _waiting.add(turn);
      await turn.future;
    }
    try {
      return await job();
    } finally {
      _waiting.isEmpty ? _loading-- : _waiting.removeLast().complete();
    }
  }

  // ─── Dateien ─────────────────────────────────────────────────────────

  static File _file(String server, int id) => File('${root.path}/${Uri.encodeComponent(server)}/$id');

  static Future<_Saved?> _read(File file) async {
    try {
      final all = await file.readAsBytes();
      final end = all.indexOf(10);
      final head = jsonDecode(utf8.decode(all.sublist(0, end))) as Map<String, dynamic>;
      return (
        etag: head['etag'] as String?,
        version: head['version'] as String,
        bytes: Uint8List.sublistView(all, end + 1),
      );
    } on PathNotFoundException {
      return null;
    } catch (e) {
      debugPrint('Gemerktes Bild nicht lesbar: $e');
      return null;
    }
  }

  /// Schreibt erst daneben und benennt dann um, damit nie ein halbes Bild dasteht.
  static Future<void> _write(File file, String? etag, String version, Uint8List bytes) async {
    try {
      await file.parent.create(recursive: true);
      final part = File('${file.path}.${Random().nextInt(1 << 32)}');
      final head = utf8.encode('${jsonEncode({'etag': etag, 'version': version})}\n');
      await part.writeAsBytes((BytesBuilder(copy: false)..add(head)..add(bytes)).takeBytes());
      await part.rename(file.path);
      await _trim(head.length + bytes.length);
    } on FileSystemException catch (e) {
      debugPrint('Bild nicht gemerkt: $e');
    }
  }

  /// Belegter Platz. null, bis er zum ersten Mal gezählt ist.
  static int? _size;

  static Future<void> _trim(int added) async {
    final size = _size;
    if (size != null && (_size = size + added) <= maxBytes) return;
    final files = [
      await for (final f in root.list(recursive: true))
        if (f is File) (f, await f.stat()),
    ]..sort((a, b) => b.$2.modified.compareTo(a.$2.modified));
    final total = files.fold(0, (sum, f) => sum + f.$2.size);
    // Beim Aufräumen etwas Luft schaffen, sonst wäre es beim nächsten Bild wieder nötig.
    final limit = total > maxBytes ? maxBytes * 0.8 : maxBytes;
    var kept = 0;
    for (final (file, stat) in files) {
      if (kept + stat.size > limit) {
        await file.delete();
      } else {
        kept += stat.size;
      }
    }
    _size = kept;
  }

  /// Wie ein Neustart der App.
  @visibleForTesting
  static void restart() {
    _failed.clear();
    _size = null;
  }
}

typedef _Saved = ({String? etag, String version, Uint8List bytes});

/// Inhaltstyp nach den ersten Bytes. null, wenn FoodStock die Art nicht kennt.
String? imageType(Uint8List bytes) {
  final start = latin1.decode(bytes.take(12).toList());
  bool has(String text, [int at = 0]) => start.length >= at && start.startsWith(text, at);
  if (has('\xFF\xD8\xFF')) return 'image/jpeg';
  if (has('\x89PNG')) return 'image/png';
  if (has('RIFF') && has('WEBP', 8)) return 'image/webp';
  return null;
}
