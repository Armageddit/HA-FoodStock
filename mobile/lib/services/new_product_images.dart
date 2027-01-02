import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/product.dart';
import '../models/scan_result.dart';
import 'api_config.dart';
import 'auth_service.dart';
import 'foodstock_api_client.dart';
import 'offline_cache.dart';
import 'product_service.dart';

/// Das Bild zu einem beim Einlagern angelegten Produkt.
class ImageJob {
  /// Kennung der Buchung, zu der es gehört.
  final String id;
  final String server;
  int productId;
  final String title;

  /// Datei mit dem eigenen Foto. null: Der Server holt es bei Open Food Facts.
  final String? photo;

  /// Warum der Server es nicht angenommen hat. Dann entscheidet der Nutzer.
  String? error;

  /// Abgelehnt, weil kein Administrator angemeldet war.
  bool denied;

  ImageJob(
      {required this.id,
      required this.server,
      required this.productId,
      required this.title,
      this.photo,
      this.error,
      this.denied = false});

  factory ImageJob.fromJson(Map<String, dynamic> json) => ImageJob(
        id: json['id'] as String,
        server: json['server'] as String,
        productId: json['product_id'] as int,
        title: json['title'] as String,
        photo: json['photo'] as String?,
        error: json['error'] as String?,
        denied: json['denied'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'server': server,
        'product_id': productId,
        'title': title,
        'photo': photo,
        'error': error,
        'denied': denied,
      };
}

/// Bilder zu neuen Produkten (Singleton).
///
/// Sie kommen erst nach der bestätigten Buchung dran, im Hintergrund und mit
/// einer eigenen Liste auf dem Handy. So hält ein Bild nie eine Buchung auf.
class ImageQueue extends ChangeNotifier {
  static const _key = 'new_product_images', _damaged = '${_key}_beschaedigt';

  static ImageQueue _instance = ImageQueue._();
  factory ImageQueue() => _instance;
  ImageQueue._() {
    _api.successes.addListener(flush);
    AuthService.user.addListener(_userChanged);
  }

  /// Wie ein Neustart der App: Im Speicher bleibt nichts.
  @visibleForTesting
  static void restart() {
    _instance._api.successes.removeListener(_instance.flush);
    AuthService.user.removeListener(_instance._userChanged);
    _instance = ImageQueue._();
    _new.clear();
  }

  final _api = FoodStockApiClient();
  final _products = ProductService();
  final _all = <ImageJob>[];
  Future<void>? _loading, _running, _saving;

  /// Zählt hoch, wenn ein Produkt sein Bild hat. Eine offene Liste zeigt dann noch keins.
  final changed = ValueNotifier(0);

  /// Ob der nächste Administrator noch einmal versuchen soll, was anderen verboten war.
  bool _retryDenied = true;

  void _userChanged() {
    if (!AuthService.isAdmin) {
      _retryDenied = true;
    } else if (_retryDenied) {
      flush();
    }
  }

  List<ImageJob> get _here => [for (final j in _all) if (j.server == ApiConfig.baseUrl) j];

  /// Was der Server abgelehnt hat.
  List<ImageJob> get failed => [for (final j in _here) if (j.error != null) j];

  /// Was zu einer anderen Serveradresse gehört.
  List<ImageJob> get elsewhere => [for (final j in _all) if (j.server != ApiConfig.baseUrl) j];

  /// Was noch auf eine Verbindung wartet. Leer, solange gesendet wird.
  List<ImageJob> get waiting => [if (_running == null) for (final j in _here) if (j.error == null) j];

  // ─── Eigene Fotos ────────────────────────────────────────────────────

  /// Ordner der Fotos, die der Server noch nicht hat. Nur Tests setzen ihn.
  @visibleForTesting
  static Directory? folder;

  static Future<Directory> _photos() async =>
      folder ?? Directory('${(await getApplicationSupportDirectory()).path}/fotos');
  static Future<File> _file(String name) async => File('${(await _photos()).path}/$name');

  /// Seit dem Start der App abgelegt. Die Buchung dazu kann noch im Entstehen sein.
  static final _new = <String>{};

  /// Legt ein Foto ab und gibt den Dateinamen zurück. Geht das schief, fällt es
  /// beim Hochladen auf, die Buchung läuft trotzdem.
  static Future<String> keepPhoto(Uint8List bytes) async {
    final name = const Uuid().v4();
    _new.add(name);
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

  /// Löscht Fotos, zu denen es weder ein Bild hier noch eine Buchung in [booked]
  /// gibt, etwa weil die App dazwischen beendet wurde. War eine der beiden Listen
  /// nicht lesbar, bleibt alles liegen. Wirft nie.
  Future<void> removeLostPhotos(Set<String?> Function() booked, {required String damaged}) async {
    try {
      await _load();
      final prefs = await SharedPreferences.getInstance();
      if (prefs.containsKey(_damaged) || prefs.containsKey(damaged)) return;
      final photos = await _photos();
      if (!await photos.exists()) return;
      await for (final file in photos.list()) {
        final name = file.uri.pathSegments.last;
        if (_new.contains(name) || booked().contains(name) || _all.any((j) => j.photo == name)) continue;
        await file.delete();
      }
    } catch (e) {
      debugPrint('Alte Fotos nicht aufgeräumt: $e');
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
    job
      ..error = null
      ..denied = false;
    await _save();
    await flush();
  }

  /// Nach dem Zusammenführen: Das Bild zu [gone] gehört jetzt zu [id]. Abgelehnt wurde
  /// es vielleicht nur, weil es [gone] nicht mehr gibt, also noch einmal versuchen.
  Future<void> moveTo(int id, {required int gone}) async {
    await _load();
    final moved = [for (final j in _here) if (j.productId == gone) j];
    if (moved.isEmpty) return;
    for (final job in moved) {
      job.productId = id;
      if (!job.denied) job.error = null;
    }
    await _save();
    unawaited(flush());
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
    final skipped = <ImageJob>{};
    try {
      await _load(); // Gibt immer erst ab, deshalb ist _running unten schon gesetzt.
      if (_retryDenied && AuthService.isAdmin) {
        _retryDenied = false;
        for (final job in _here.where((j) => j.denied)) {
          job
            ..error = null
            ..denied = false;
        }
      }
      for (;;) {
        final job = _here.where((j) => j.error == null && !skipped.contains(j)).firstOrNull;
        if (job == null) break;
        notifyListeners();
        final id = job.productId;
        Product? product;
        try {
          product = await _products.getProduct(id);
          // Hat es schon eins, war jemand anders schneller, oder nur die Antwort ging verloren.
          if (product.imageVersion == null) product = await _send(job);
          await OfflineCache.remember(ProductSuggestion.fromJson(product.toJson()), server: job.server);
          await _remove(job);
          changed.value++;
        } on FoodStockApiException catch (e) {
          // Dauert nur dieses Bild zu lange, kommen die übrigen trotzdem dran. Alles Weitere
          // mit der nächsten gelungenen Anfrage: ohne Antwort, ohne Anmeldung, ohne FoodStock.
          if (e.isOffline && product != null) {
            skipped.add(job);
            continue;
          }
          if (e.statusCode < 400 || e.isUnauthorized) break;
          if (job.productId != id) continue; // Inzwischen umgezogen, die Ablehnung galt dem alten.
          job
            ..error = e.message
            ..denied = e.statusCode == 403;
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

  Future<Product> _send(ImageJob job) async {
    final photo = job.photo, bytes = photo == null ? null : await (await _file(photo)).readAsBytes();
    // Die Adresse kann sich inzwischen geändert haben.
    if (job.server != ApiConfig.baseUrl) throw const FoodStockApiException(0, 'Die Serveradresse wurde geändert.');
    return bytes == null ? _products.fetchImage(job.productId) : _products.uploadImage(job.productId, bytes);
  }

  // ─── Speichern ───────────────────────────────────────────────────────

  Future<void> _load() => _loading ??= () async {
        try {
          final prefs = await SharedPreferences.getInstance(), text = prefs.getString(_key);
          if (text == null) return;
          try {
            _all.addAll([for (final j in jsonDecode(text) as List) ImageJob.fromJson(j as Map<String, dynamic>)]);
            notifyListeners();
          } catch (e) {
            // Beiseitelegen statt überschreiben, auch damit die Fotos dazu nicht als übrig gelten.
            debugPrint('Wartende Bilder beschädigt: $e');
            await prefs.setString(_damaged, text);
          }
        } catch (e) {
          debugPrint('Wartende Bilder nicht lesbar: $e');
          _loading = null; // Beim nächsten Mal neu versuchen.
        }
      }();

  /// Schreibt immer den neuesten Stand und einen nach dem anderen.
  Future<void> _save() => _saving = _write(_saving);

  Future<void> _write(Future<void>? before) async {
    await before;
    if (_loading == null) return; // Nichts überschreiben, was noch nicht gelesen ist.
    try {
      await (await SharedPreferences.getInstance()).setString(_key, jsonEncode(_all));
    } catch (e) {
      debugPrint('Wartende Bilder nicht gespeichert: $e');
    }
  }
}
