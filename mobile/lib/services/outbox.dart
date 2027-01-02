import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_language.dart';
import '../models/inventory_entry.dart';
import '../models/pending_booking.dart';
import '../models/scan_result.dart';
import '../models/shopping_item.dart';
import 'api_config.dart';
import 'auth_service.dart';
import 'foodstock_api_client.dart';
import 'inventory_service.dart';
import 'new_product_images.dart';
import 'offline_cache.dart';
import 'product_service.dart';
import 'scan_service.dart';
import 'server_version.dart';
import 'shopping_service.dart';

enum BookingResult { sent, queued }

/// Alle Buchungen und die Haken auf der Einkaufsliste gehen über diese Warteschlange (Singleton).
///
/// Jede Buchung wird erst auf dem Handy gespeichert, dann gesendet und erst
/// nach der Bestätigung des Servers entfernt. Weil sie ihre
/// `client_operation_id` behält, bucht der Server sie auch dann nur einmal,
/// wenn die Antwort verloren geht oder die App mittendrin beendet wird.
class Outbox extends ChangeNotifier {
  static const _key = 'outbox', _damaged = '${_key}_beschaedigt';

  static Outbox _instance = Outbox._();
  factory Outbox() => _instance;
  Outbox._() {
    _api.successes.addListener(flush);
  }

  /// Wie ein Neustart der App: Im Speicher bleibt nichts.
  @visibleForTesting
  static void restart() {
    _instance._api.successes.removeListener(_instance.flush);
    _instance = Outbox._();
  }

  final _api = FoodStockApiClient();
  final _products = ProductService();
  final _inventory = InventoryService();
  final _scan = ScanService();
  final _shopping = ShoppingService();
  final _images = ImageQueue();

  final _all = <PendingBooking>[];

  /// Buchungen, auf deren Ergebnis die Oberfläche gerade wartet.
  final _direct = <PendingBooking>{};
  final _failures = <PendingBooking, FoodStockApiException>{};

  Future<void>? _loading, _running;
  Future<bool>? _saving;

  /// Zählt hoch, wenn Wartendes angekommen, abgelehnt oder verworfen ist oder
  /// erneut gesendet wird. Dann stimmt ein angezeigter Bestand nicht mehr.
  final changed = ValueNotifier(0);

  /// Wird gerade gesendet.
  PendingBooking? current;

  /// Warum der letzte Versuch abgebrochen ist.
  FoodStockApiException? stopped;

  /// Was für den eingestellten Server wartet, auch Abgelehntes.
  List<PendingBooking> get waiting =>
      [for (final b in _all) if (b.server == ApiConfig.baseUrl && !_direct.contains(b)) b];

  /// Was zu einer anderen Serveradresse gehört.
  List<PendingBooking> get elsewhere => [for (final b in _all) if (b.server != ApiConfig.baseUrl) b];

  /// Was für ein Produkt noch nicht gebucht ist, auch Abgelehntes.
  List<PendingBooking> about(int productId, List<String> barcodes) =>
      [for (final b in _all) if (b.server == ApiConfig.baseUrl && !b.isMark && b.isFor(productId, barcodes)) b];

  /// Haken auf der Einkaufsliste, die der Server noch nicht hat, nach Produktnummer. Auch der,
  /// der gerade gesendet wird, aber kein abgelehnter.
  Map<int, PendingBooking> get marks => {
        for (final b in _all)
          if (b.isMark && !b.rejected && b.server == ApiConfig.baseUrl) b.productId!: b,
      };

  /// Ob es sich lohnt, das Senden noch einmal zu versuchen.
  bool get canSend => _sendable().any(waiting.contains);

  /// Wartet auf eine abgelehnte Buchung desselben Artikels.
  bool isBlocked(PendingBooking b) => !b.rejected && b.server == ApiConfig.baseUrl && !_sendable().contains(b);

  /// Was gesendet werden darf. Nach einer gescheiterten Buchung warten nur die
  /// späteren desselben Artikels, sonst stimmt dessen Reihenfolge nicht mehr.
  List<PendingBooking> _sendable([Set<PendingBooking> failed = const {}]) {
    final free = <PendingBooking>[], stuck = <PendingBooking>[];
    for (final b in _all.where((b) => b.server == ApiConfig.baseUrl)) {
      final stays = b.rejected || failed.contains(b) || stuck.any(b.sameProduct);
      (stays ? stuck : free).add(b);
    }
    return free;
  }

  // ─── Buchen ──────────────────────────────────────────────────────────

  /// Speichert die Buchung und sendet sie. Ohne Verbindung wartet sie, auch
  /// nach einem Fehler des Servers (5xx): Er kann trotzdem gebucht haben, und
  /// nur mit derselben Kennung bucht er nicht doppelt.
  ///
  /// Lehnt der Server sie sofort ab, wird sie nicht aufbewahrt und die
  /// Ausnahme geht an den Aufrufer, der die Eingaben noch hat.
  Future<BookingResult> book(PendingBooking b) async {
    try {
      await load();
    } catch (_) {
      throw FoodStockApiException(0, l10n.queueUnreadable);
    }
    if (b.photoBytes case final bytes?) b.photo ??= await ImageQueue.keepPhoto(bytes);
    b.user ??= AuthService.user.value?.username;
    _all.add(b);
    // Was an einem Fehler hängt, hält nur denselben Artikel auf.
    bool passes(PendingBooking o) => o == b || _direct.contains(o) || o.error != null && !o.sameProduct(b);
    final direct = _api.reachable && _sendable().every(passes) && !isBlocked(b);
    if (direct) _direct.add(b);
    final saved = await _save();
    if (direct) {
      await flush();
      _direct.remove(b);
      final failure = _failures.remove(b);
      if (!_all.contains(b)) return BookingResult.sent;
      if (failure != null && b.rejected && !b.taken) {
        _all.remove(b);
        await _save();
        await ImageQueue.dropPhoto(b.photo);
        notifyListeners();
        throw failure;
      }
    }
    if (!saved) {
      _all.remove(b);
      await ImageQueue.dropPhoto(b.photo);
      throw FoodStockApiException(0, l10n.queueNotSaved);
    }
    notifyListeners();
    if (!direct) unawaited(flush());
    return BookingResult.queued;
  }

  /// Hakt [item] ab oder nimmt den Haken zurück. Von jedem Produkt zählt nur der letzte Stand,
  /// ein früherer, der noch wartet, ist damit erledigt. Sonst gilt alles wie bei [book].
  Future<BookingResult> mark(ShoppingItem item, String status) async {
    try {
      await load();
    } catch (_) {
      throw FoodStockApiException(0, l10n.queueUnreadable);
    }
    final server = ApiConfig.baseUrl;
    final old = [for (final b in _all) if (b.isMark && b.server == server && b.productId == item.productId) b];
    _all.removeWhere(old.contains);
    try {
      return await book(PendingBooking.mark(
          server: server,
          createdAt: DateTime.now(),
          productId: item.productId,
          name: item.name,
          brand: item.manufacturer,
          listStatus: status));
    } on FoodStockApiException catch (e) {
      // Der neue ließ sich nicht speichern. Auf dem Handy liegt also noch der alte.
      if (e.statusCode == 0) _all.insertAll(0, old);
      notifyListeners();
      rethrow;
    }
  }

  /// Sendet eine abgelehnte Buchung noch einmal.
  Future<void> retry(PendingBooking b) async {
    b
      ..rejected = false
      ..error = null;
    await _save();
    changed.value++;
    await _running;
    await flush();
  }

  Future<void> discard(PendingBooking b) async {
    _all.remove(b);
    await _save();
    await ImageQueue.dropPhoto(b.photo);
    notifyListeners();
    changed.value++;
  }

  /// Beim Start der App: löscht Fotos, die zu keiner Buchung und keinem Bild mehr gehören.
  Future<void> cleanUp() async {
    try {
      await load();
    } catch (_) {
      return;
    }
    await _images.removeLostPhotos(() => {for (final b in _all) b.photo}, damaged: _damaged);
  }

  // ─── Senden ──────────────────────────────────────────────────────────

  /// Sendet alles Wartende der Reihe nach. Läuft nie zweimal gleichzeitig.
  Future<void> flush() => _running ??= _run();

  Future<void> _run() async {
    var late = false;
    String? booked; // Der Server, bei dem sich der Bestand geändert hat.
    final failed = <PendingBooking>{};
    try {
      await load(); // Gibt immer erst ab, deshalb ist _running unten schon gesetzt.
      stopped = null;
      _before = null;
      for (;;) {
        final b = _sendable(failed).firstOrNull;
        if (b == null) break;
        current = b;
        notifyListeners();
        try {
          if (!await _send(b)) {
            await _save();
            continue;
          }
          if (b.publicImage || b.photo != null) {
            // Erst merken, dann die Buchung entfernen, sonst ginge es dazwischen verloren.
            await _images.add(ImageJob(
                id: b.addId!, server: b.server, productId: b.productId!, title: b.title, photo: b.photo));
          }
          b.sent = true;
          if (!b.isMark) booked = b.server;
          if (b.addId != null) _noteStored(b);
          _all.remove(b);
          late |= !_direct.contains(b);
        } on FoodStockApiException catch (e) {
          _failures[b] = e;
          // Keine Antwort, keine Anmeldung oder gar kein FoodStock: später alles.
          if (e.statusCode < 400 || e.isUnauthorized) {
            stopped = e;
            break;
          }
          failed.add(b);
          b
            ..error = e.message
            ..rejected = e.statusCode < 500;
          late |= b.rejected && !_direct.contains(b);
        } catch (e) {
          debugPrint('Buchung nicht gesendet: $e');
          failed.add(b);
          b.error = l10n.appError;
        }
        await _save();
      }
    } catch (e) {
      debugPrint('Warteschlange nicht lesbar: $e');
    } finally {
      _failures.removeWhere((b, _) => !_direct.contains(b));
      current = null;
      _running = null;
      notifyListeners();
      if (booked != null) unawaited(OfflineCache.reloadShopping(booked));
      if (late) changed.value++;
    }
  }

  /// false, wenn erst etwas Älteres für dasselbe Produkt dran ist.
  Future<bool> _send(PendingBooking b) async {
    if (b.isMark) {
      await _sendMark(b);
      return true;
    }
    try {
      final known = b.productId, id = known ?? await _findProduct(b);
      if (known == null && _isBehind(b)) return false;
      await _sendTo(id, b);
    } on FoodStockApiException catch (e) {
      final id = e.statusCode == 404 ? await _mergedInto(b) : null;
      if (id == null) rethrow;
      if (_isBehind(b)) return false;
      await _sendTo(id, b);
    }
    return true;
  }

  /// Zu welchem Produkt ein Barcode gehört, sagt manchmal erst der Server. Hängt davor schon
  /// etwas für dieses Produkt fest, stimmt sonst die Reihenfolge nicht.
  bool _isBehind(PendingBooking b) =>
      _all.takeWhile((o) => o != b).any((o) => o.server == b.server && o.sameProduct(b));

  // ─── Haken auf der Einkaufsliste ─────────────────────────────────────

  /// Packungen beim Server, bevor in diesem Durchgang der erste wartende Haken gesendet wurde.
  (String server, List<InventoryEntry>)? _before;

  Future<void> _sendMark(PendingBooking b) async {
    _sameServer(b);
    if (!_direct.contains(b) && await _isOutdated(b)) return;
    _sameServer(b);
    final id = b.productId!, status = b.listStatus!;
    try {
      await _shopping.setStatus(id, status);
    } on FoodStockApiException catch (e) {
      if (e.statusCode != 404) rethrow;
      // Es steht nicht mehr auf der Liste. Das muss FoodStock selbst sagen, denn mit 404
      // antwortet auch ein fremder Server.
      _sameServer(b);
      final list = await OfflineCache.fetch(OfflineCache.shopping);
      if (list.any((i) => i['product_id'] == id)) rethrow;
      return;
    }
    await OfflineCache.rememberMark(id, status, b.server);
  }

  /// Ob das Produkt nach dem Abhaken eingelagert wurde, meist von einem anderen Handy. Dann ist
  /// der Einkauf erledigt. Steht es jetzt wieder auf der Liste, gälte der alte Haken sonst für
  /// den nächsten. Vor 1.0.5 nennt der Server den Tag des Einlagerns nicht.
  Future<bool> _isOutdated(PendingBooking b) async {
    if (_before?.$1 != b.server) _before = (b.server, await _inventory.getInventory());
    final own = b.storedAt, since = own != null && own.isAfter(b.createdAt) ? own : b.createdAt;
    // Etwas Spielraum, falls die Uhren nicht gleich gehen.
    final limit = since.add(const Duration(minutes: 2));
    return _before!.$2.any((e) => e.productId == b.productId && (e.added?.isAfter(limit) ?? false));
  }

  /// Was auf diesem Handy vor dem Abhaken eingelagert war und erst jetzt ankommt, macht den
  /// Haken nicht ungültig.
  void _noteStored(PendingBooking b) {
    for (final o in _all.skipWhile((o) => o != b)) {
      if (o.isMark && o.server == b.server && o.sameProduct(b)) o.storedAt = DateTime.now();
    }
  }

  Future<void> _sendTo(int id, PendingBooking b) async {
    if (b.takeId != null && !b.taken) {
      _sameServer(b);
      if (b.inventoryId != null) {
        await ServerVersion.require(l10n.forChosenPackage);
        _sameServer(b);
      }
      final total = await _inventory.consume(
        productId: id,
        quantity: b.quantity,
        operationId: b.takeId!,
        inventoryId: b.inventoryId,
        reason: b.isOpening ? 'geöffnet' : 'verbraucht',
      );
      b.taken = true;
      await _save();
      await OfflineCache.apply(b, total, stockAfterTaking);
    }
    if (b.addId != null) {
      _sameServer(b);
      if (b.alreadyTaken != null) {
        await ServerVersion.require(l10n.forSettling);
        _sameServer(b);
      }
      final total = await _inventory.add(
        productId: id,
        quantity: b.quantity,
        expirationDate: b.expirationDate,
        storageLocationId: b.locationId,
        settleMissing: b.alreadyTaken == null ? null : b.alreadyTaken! > 0,
        barcode: b.barcode,
        packageSize: b.packageSize,
        operationId: b.addId!,
      );
      b.stock = total;
      await OfflineCache.apply(b, total, stockAfterAdding);
    }
  }

  /// Legt ein neues Produkt an. Gibt es den Barcode schon, gilt das vorhandene.
  /// Auf ein entferntes wird nicht stillschweigend eingelagert.
  Future<int> _findProduct(PendingBooking b) async {
    final barcode = b.barcode;
    if (barcode == null) {
      throw FoodStockApiException(422, l10n.entryWithoutProduct);
    }
    ProductSuggestion? product;
    if (b.takeId == null) {
      try {
        _sameServer(b);
        final created = await _products.createProduct(
          barcode: barcode,
          name: b.name,
          manufacturer: b.brand,
          category: b.category,
          defaultStorageLocationId: b.locationId,
          packageSize: b.packageSize,
        );
        product = ProductSuggestion.fromJson(created.toJson());
      } on FoodStockApiException catch (e) {
        if (e.statusCode != 409) rethrow;
      }
    }
    _sameServer(b);
    final found = product == null ? await _scan.lookup(barcode) : null;
    product ??= found?.product;
    final id = product?.id;
    if (id == null) throw FoodStockApiException(404, l10n.productMissing);
    _refuseRemoved(b, product!);
    // Gebucht wurde ohne zu wissen, dass es das Produkt schon gibt. Hat es eine Packungsgröße,
    // gilt sie. Die gewählte sollte sie nicht ersetzen, und die Menge ist in Stück richtig.
    final size = found?.packageSize ?? product.sizeOf(barcode) ?? 1, keepSize = size != 1 && size != b.packageSize;
    for (final other in _all) {
      if (other.server != b.server || other.barcode != b.barcode || other.productId != null) continue;
      other.productId = id;
      if (keepSize) other.packageSize = null;
    }
    await _save();
    await OfflineCache.remember(product, server: b.server);
    return id;
  }

  /// Ein Produkt, das es nicht mehr gibt, kann in einem anderen aufgegangen sein. Sein
  /// Barcode ist dann mitgegangen. null, wenn die Ablehnung einen anderen Grund hat.
  Future<int?> _mergedInto(PendingBooking b) async {
    final old = b.productId;
    if (old == null) return null;
    final barcode = b.barcode ?? await OfflineCache.barcodeOf(old, b.server);
    await ServerVersion.refresh();
    if (barcode == null || !ServerVersion.hasSeveralBarcodes) return null; // Davor gibt es kein Zusammenführen.
    _sameServer(b);
    final product = (await _scan.lookup(barcode)).product, id = product?.id;
    if (id == null || id == old) return null;
    try {
      await _products.getProduct(old);
      return null; // Es gibt beide, nur der Barcode hat das Produkt gewechselt.
    } on FoodStockApiException catch (e) {
      if (e.statusCode != 404) rethrow;
    }
    _refuseRemoved(b, product!);
    for (final other in _all) {
      if (other.server == b.server && other.productId == old) other.productId = id;
    }
    await _save();
    await OfflineCache.merge(old, product, b.server);
    await _images.moveTo(id, gone: old);
    return id;
  }

  static void _refuseRemoved(PendingBooking b, ProductSuggestion product) {
    if (b.takeId != null || product.active) return;
    throw FoodStockApiException(
        409,
        l10n.productRemovedStore);
  }

  /// Steht vor jeder Anfrage: Die Adresse kann sich zwischendurch ändern.
  void _sameServer(PendingBooking b) {
    if (b.server != ApiConfig.baseUrl) {
      throw FoodStockApiException(0, l10n.serverChanged);
    }
  }

  // ─── Speichern ───────────────────────────────────────────────────────

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final text = prefs.getString(_key);
      if (text == null) return;
      try {
        _all.addAll([for (final b in jsonDecode(text) as List) PendingBooking.fromJson(b as Map<String, dynamic>)]);
      } catch (e) {
        // Beiseitelegen statt überschreiben, damit neue Buchungen möglich bleiben.
        debugPrint('Warteschlange beschädigt: $e');
        await prefs.setString(_damaged, text);
      }
      notifyListeners();
    } catch (_) {
      _loading = null; // Beim nächsten Mal neu versuchen, sonst ginge die gespeicherte Liste verloren.
      rethrow;
    }
  }

  /// Schreibt immer den neuesten Stand und einen nach dem anderen.
  /// false heißt, dass er nicht sicher auf dem Handy liegt.
  Future<bool> _save() => _saving = _write(_saving);

  Future<bool> _write(Future<bool>? before) async {
    try {
      await before;
      // Unter Android kehrt `setString` erst zurück, wenn die Datei geschrieben
      // ist. Bei `SharedPreferencesAsync` wäre das nicht so.
      return await (await SharedPreferences.getInstance()).setString(_key, jsonEncode(_all));
    } catch (e) {
      debugPrint('Warteschlange nicht gespeichert: $e');
      return false;
    }
  }
}
