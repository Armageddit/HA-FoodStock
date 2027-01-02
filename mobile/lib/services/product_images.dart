import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import '../core/app_language.dart';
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
  static Future<(Uint8List, bool current)> load(String server, int id, String version) => _load(server, id, version);

  static Future<(Uint8List, bool)> _load(String server, int id, String version, {bool ahead = false}) async {
    final file = _file(server, id), key = (server, id, version);
    final saved = await _read(file);
    if (saved != null && version.isNotEmpty && saved.version == version) {
      file.setLastModified(DateTime.now()).ignore();
      return (saved.bytes, true);
    }
    final failed = _failed[key];
    if (failed == null || clock.now().difference(failed) > _pause) {
      try {
        final fresh = await _inTurn(() => _download(server, id, saved), ahead: ahead);
        _failed.remove(key);
        await _write(file, fresh.$2, version, fresh.$1);
        return (fresh.$1, true);
      } on FoodStockApiException catch (e) {
        debugPrint('Bild von Produkt $id nicht geladen: $e');
        if (!e.isOffline) _failed[key] = clock.now();
        if (e.statusCode == 404) {
          await forget(server, id);
          rethrow;
        }
      }
    }
    if (saved != null) return (saved.bytes, false);
    throw FoodStockApiException(0, l10n.noPicture);
  }

  static Future<(Uint8List, String? etag)> _download(String server, int id, _Saved? saved) async {
    // Beides kann sich geändert haben, während andere Bilder an der Reihe waren.
    if (server != ApiConfig.baseUrl || !_api.reachable) throw FoodStockApiException(0, l10n.noConnection);
    final (bytes, etag) = await _api.getFile('/products/$id/image', etag: saved?.etag, timeout: timeout);
    if (bytes == null) return (saved!.bytes, etag);
    // Ein fremdes WLAN antwortet auf alles mit seiner Anmeldeseite.
    if (imageType(bytes) == null) throw FoodStockApiException(200, l10n.notAPicture);
    return (bytes, etag);
  }

  /// Verwirft das gemerkte Bild eines Produkts.
  static Future<void> forget(String server, int id) async {
    try {
      await _file(server, id).delete();
    } on FileSystemException {
      // Es war keins da.
    }
  }

  // ─── Vorab laden ─────────────────────────────────────────────────────

  /// So weit füllt [preload] den Platz. Darüber passt noch das größte erlaubte Bild hinein,
  /// ohne dass dafür ein anderes verschwindet.
  static int get _full => maxBytes * 4 ~/ 5;

  /// Dateien, die beim Aufräumen zuletzt verschwinden.
  static Set<String> _needed = const {};

  /// Lädt nacheinander, was fehlt oder veraltet ist, erst [first] und dann [then]. Was zu sehen
  /// ist, geht immer vor. Für [first] verschwinden andere Bilder, für [then] keins. Hört auf,
  /// sobald [mayLoad] nein sagt oder der Server nicht mitmacht.
  static Future<void> preload(String server,
      {required Map<int, String> first,
      required Map<int, String> then,
      required Future<bool> Function() mayLoad}) async {
    _needed = {for (final id in first.keys) _file(server, id).path};
    var failures = 0;
    try {
      for (final MapEntry(key: id, value: version) in [...first.entries, ...then.entries]) {
        final saved = await _savedVersion(_file(server, id));
        if (saved == version || saved != null && version.isEmpty) continue;
        if (!await _hasRoom(makeIt: first.containsKey(id))) return;
        if (!await mayLoad() || server != ApiConfig.baseUrl || !_api.hasToken || !_api.reachable) return;
        try {
          final (_, current) = await _load(server, id, version, ahead: true);
          failures = current ? 0 : failures + 1;
        } on FoodStockApiException catch (e) {
          // Fehlt nur dieses eine Bild, geht es mit den übrigen weiter.
          if (e.statusCode != 404) failures++;
        }
        if (failures == 3) return;
      }
    } on FileSystemException catch (e) {
      debugPrint('Bilder nicht vorab geladen: $e');
    }
  }

  static Future<bool> _hasRoom({required bool makeIt}) async {
    if (_size case final size? when size <= _full) return true;
    final files = await _files();
    var total = files.fold(0, (sum, f) => sum + f.$2.size);
    for (final (file, stat) in files.reversed) {
      if (!makeIt || total <= _full) break;
      if (_needed.contains(file.path)) continue;
      await file.delete();
      total -= stat.size;
    }
    _size = total;
    return total <= _full;
  }

  /// Der Bildstand einer gemerkten Datei, ohne das Bild zu lesen. null, wenn es keine gibt.
  static Future<String?> _savedVersion(File file) async {
    try {
      final head = await file.openRead(0, 1024).expand((part) => part).takeWhile((byte) => byte != 10).toList();
      return (jsonDecode(utf8.decode(head)) as Map<String, dynamic>)['version'] as String;
    } catch (_) {
      return null; // Auch eine kaputte wird neu geladen.
    }
  }

  // ─── Reihenfolge ─────────────────────────────────────────────────────

  static int _loading = 0;
  static final _waiting = <Completer<void>>[];
  static Completer<void>? _ahead;

  /// Höchstens [_parallel] zugleich. Das zuletzt verlangte kommt zuerst dran,
  /// beim Blättern ist es das, was gerade zu sehen ist. Eins, das [ahead] vorab lädt, wartet,
  /// bis gar nichts anderes mehr lädt.
  static Future<T> _inTurn<T>(Future<T> Function() job, {bool ahead = false}) async {
    if (ahead && _loading > 0) {
      await (_ahead = Completer<void>()).future;
    } else if (_loading < _parallel) {
      _loading++;
    } else {
      final turn = Completer<void>();
      _waiting.add(turn);
      await turn.future;
    }
    try {
      return await job();
    } finally {
      if (_waiting.isNotEmpty) {
        _waiting.removeLast().complete();
      } else if (_loading == 1 && _ahead != null) {
        _ahead!.complete();
        _ahead = null;
      } else {
        _loading--;
      }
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
      await _trim(head.length + bytes.length, file);
    } on FileSystemException catch (e) {
      debugPrint('Bild nicht gemerkt: $e');
    }
  }

  /// Belegter Platz. null, bis er zum ersten Mal gezählt ist.
  static int? _size;

  /// Alle gemerkten Bilder, das zuletzt gezeigte zuerst.
  static Future<List<(File, FileStat)>> _files() async => !await root.exists()
      ? []
      : [
          await for (final f in root.list(recursive: true))
            if (f is File) (f, await f.stat()),
        ]..sort((a, b) => b.$2.modified.compareTo(a.$2.modified));

  /// Räumt auf, wenn nach [written] der Platz nicht mehr reicht.
  static Future<void> _trim(int added, File written) async {
    final size = _size;
    if (size != null && (_size = size + added) <= maxBytes) return;
    final all = await _files();
    bool shown((File, FileStat) f) => f.$1.path == written.path;
    bool needed((File, FileStat) f) => _needed.contains(f.$1.path);
    final files = [
      ...all.where(needed),
      ...all.where((f) => shown(f) && !needed(f)),
      ...all.where((f) => !shown(f) && !needed(f)),
    ];
    final total = files.fold(0, (sum, f) => sum + f.$2.size);
    // Beim Aufräumen etwas Luft schaffen, sonst wäre es beim nächsten Bild wieder nötig.
    final limit = total > maxBytes ? maxBytes * 0.8 : maxBytes;
    var kept = 0;
    for (final (file, stat) in files) {
      // Das gerade gezeigte darf die Luft nutzen. Sonst ginge dafür eins, das unterwegs gebraucht wird.
      if (kept + stat.size > (file.path == written.path ? maxBytes : limit)) {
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
    _needed = const {};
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
