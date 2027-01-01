import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'api_config.dart';
import 'foodstock_api_client.dart';
import 'product_service.dart';

/// Das Bild zu einem beim Einlagern angelegten Produkt.
class ImageJob {
  /// Kennung der Buchung, zu der es gehört.
  final String id;
  final String server;
  final int productId;
  final String title;

  /// Datei mit dem eigenen Foto. null: Der Server holt es bei Open Food Facts.
  final String? photo;

  /// Warum der Server es nicht angenommen hat. Dann entscheidet der Nutzer.
  String? error;

  ImageJob(
      {required this.id,
      required this.server,
      required this.productId,
      required this.title,
      this.photo,
      this.error});

  factory ImageJob.fromJson(Map<String, dynamic> json) => ImageJob(
        id: json['id'] as String,
        server: json['server'] as String,
        productId: json['product_id'] as int,
        title: json['title'] as String,
        photo: json['photo'] as String?,
        error: json['error'] as String?,
      );

  Map<String, dynamic> toJson() =>
      {'id': id, 'server': server, 'product_id': productId, 'title': title, 'photo': photo, 'error': error};
}

/// Bilder zu neuen Produkten (Singleton).
///
/// Sie kommen erst nach der bestätigten Buchung dran, im Hintergrund und mit
/// einer eigenen Liste auf dem Handy. So hält ein Bild nie eine Buchung auf.
class ImageQueue extends ChangeNotifier {
  static const _key = 'new_product_images';

  static ImageQueue _instance = ImageQueue._();
  factory ImageQueue() => _instance;
  ImageQueue._() {
    _api.successes.addListener(flush);
  }

  /// Wie ein Neustart der App: Im Speicher bleibt nichts.
  @visibleForTesting
  static void restart() {
    _instance._api.successes.removeListener(_instance.flush);
    _instance = ImageQueue._();
  }

  final _api = FoodStockApiClient();
  final _products = ProductService();
  final _all = <ImageJob>[];
  Future<void>? _loading, _running, _saving;

  List<ImageJob> get _here => [for (final j in _all) if (j.server == ApiConfig.baseUrl) j];

  /// Was der Server abgelehnt hat.
  List<ImageJob> get failed => [for (final j in _here) if (j.error != null) j];

  /// Was noch auf eine Verbindung wartet. Leer, solange gesendet wird.
  List<ImageJob> get waiting => [if (_running == null) for (final j in _here) if (j.error == null) j];

  // ─── Eigene Fotos ────────────────────────────────────────────────────

  /// Ordner der Fotos, die der Server noch nicht hat. Nur Tests setzen ihn.
  @visibleForTesting
  static Directory? folder;

  static Future<File> _file(String name) async =>
      File('${folder?.path ?? '${(await getApplicationSupportDirectory()).path}/fotos'}/$name');

  /// Legt ein Foto ab und gibt den Dateinamen zurück. Geht das schief, fällt es
  /// beim Hochladen auf, die Buchung läuft trotzdem.
  static Future<String> keepPhoto(Uint8List bytes) async {
    final name = const Uuid().v4();
    try {
      final file = await _file(name);
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes, flush: true);
    } catch (e) {
      debugPrint('Foto nicht gespeichert: $e');
    }
    return name;
  }

  static Future<void> dropPhoto(String? name) async {
    if (name == null) return;
    try {
      await (await _file(name)).delete();
    } catch (e) {
      debugPrint('Foto nicht gelöscht: $e');
    }
  }

  // ─── Liste ───────────────────────────────────────────────────────────

  /// Merkt sich ein Bild und fängt gleich damit an. Wirft nie.
  Future<void> add(ImageJob job) async {
    await _load();
    if (_all.any((j) => j.id == job.id)) return; // Die App endete genau zwischen Buchung und Bild.
    _all.add(job);
    await _save();
    unawaited(flush());
  }

  Future<void> retry(ImageJob job) async {
    job.error = null;
    await _save();
    await flush();
  }

  /// Der Nutzer verzichtet auf das Bild.
  Future<void> dismiss(ImageJob job) => _remove(job);

  Future<void> _remove(ImageJob job) async {
    _all.remove(job);
    await _save();
    await dropPhoto(job.photo);
    notifyListeners();
  }

  /// Setzt alle wartenden Bilder nacheinander. Läuft nie zweimal gleichzeitig.
  Future<void> flush() => _running ??= _run();

  Future<void> _run() async {
    try {
      await _load(); // Gibt immer erst ab, deshalb ist _running unten schon gesetzt.
      for (;;) {
        final job = _here.where((j) => j.error == null).firstOrNull;
        if (job == null) break;
        notifyListeners();
        try {
          await _send(job);
          await _remove(job);
        } on FoodStockApiException catch (e) {
          // Keine Antwort, keine Anmeldung oder gar kein FoodStock: mit der nächsten gelungenen Anfrage.
          if (e.statusCode < 400 || e.isUnauthorized) break;
          job.error = e.message;
          await _save();
        } catch (e) {
          debugPrint('Bild nicht gesendet: $e');
          job.error = 'Das Foto ist auf dem Handy nicht lesbar.';
          await _save();
        }
      }
    } finally {
      _running = null;
      notifyListeners();
    }
  }

  Future<void> _send(ImageJob job) async {
    final product = await _products.getProduct(job.productId);
    if (product.imageVersion != null) return; // Jemand anders war schneller, oder nur die Antwort ging verloren.
    final photo = job.photo, bytes = photo == null ? null : await (await _file(photo)).readAsBytes();
    // Die Adresse kann sich inzwischen geändert haben.
    if (job.server != ApiConfig.baseUrl) throw const FoodStockApiException(0, 'Die Serveradresse wurde geändert.');
    bytes == null ? await _products.fetchImage(job.productId) : await _products.uploadImage(job.productId, bytes);
  }

  // ─── Speichern ───────────────────────────────────────────────────────

  Future<void> _load() => _loading ??= () async {
        try {
          final text = (await SharedPreferences.getInstance()).getString(_key);
          if (text == null) return;
          _all.addAll([for (final j in jsonDecode(text) as List) ImageJob.fromJson(j as Map<String, dynamic>)]);
        } catch (e) {
          debugPrint('Wartende Bilder nicht lesbar: $e');
        }
      }();

  /// Schreibt immer den neuesten Stand und einen nach dem anderen.
  Future<void> _save() => _saving = _write(_saving);

  Future<void> _write(Future<void>? before) async {
    await before;
    try {
      await (await SharedPreferences.getInstance()).setString(_key, jsonEncode(_all));
    } catch (e) {
      debugPrint('Wartende Bilder nicht gespeichert: $e');
    }
  }
}
