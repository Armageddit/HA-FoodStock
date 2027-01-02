import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_language.dart';
import '../models/inventory_entry.dart';
import '../models/maintenance_task.dart';
import '../models/pending_booking.dart';
import '../models/product_barcode.dart';
import '../models/scan_result.dart';
import '../models/shopping_item.dart';
import '../models/storage_location.dart';
import '../scan/fefo.dart';
import 'api_config.dart';
import 'foodstock_api_client.dart';
import 'maintenance_setting.dart';
import 'server_version.dart';

/// Zuletzt geladene Produkte, Lagerorte, Bestände, Einkaufsliste und Wartungsaufgaben, für die Zeit
/// ohne Verbindung. Gespeichert ist nur der Stand des eingestellten Servers.
abstract final class OfflineCache {
  static const inventory = '/inventory', locations = '/storage-locations', maintenance = '/maintenance';
  static const shopping = '/shopping-list';

  /// Mit den entfernten, von denen noch etwas eingelagert sein kann.
  static const products = '/products?include_inactive=true';

  /// Lädt eine Liste vom Server und merkt sie sich.
  static Future<List<dynamic>> fetch(String path) async {
    final server = ApiConfig.baseUrl, changes = _changes;
    final list = await FoodStockApiClient().getJson(path);
    if (list is! List<dynamic> || list.any((e) => e is! Map<String, dynamic>)) {
      throw FoodStockApiException(200, l10n.unexpectedAnswer(app: ApiConfig.productName));
    }
    // Kam währenddessen ein Haken oder eine Buchung beim Server an, fehlt das in dieser Antwort
    // vielleicht noch. Nach einer Buchung wird die Einkaufsliste ohnehin neu geladen.
    final old = path == shopping && changes != _changes;
    if (server == ApiConfig.baseUrl && !old) await _write(path, server, DateTime.now(), list);
    return list;
  }

  /// Holt alles neu, solange der Server da ist.
  static Future<void> refresh() async {
    await ServerVersion.refresh();
    await MaintenanceSetting.load();
    final withTasks = MaintenanceSetting.enabled.value && ServerVersion.hasMaintenance;
    try {
      for (final path in [locations, products, inventory, shopping, if (withTasks) maintenance]) {
        await fetch(path);
      }
    } on FoodStockApiException catch (e) {
      debugPrint('Zwischenspeicher nicht aktualisiert: $e');
    }
  }

  static Future<(List<InventoryEntry>, DateTime)?> readInventory() async =>
      _parse(await _read(inventory), InventoryEntry.fromJson);

  static Future<(List<ShoppingItem>, DateTime)?> readShopping() async =>
      _parse(await _read(shopping), ShoppingItem.fromJson);

  static Future<(List<MaintenanceTask>, DateTime)?> readMaintenance() async =>
      _parse(await _read(maintenance), MaintenanceTask.fromJson);

  static Future<(List<StorageLocation>, DateTime)?> readLocations() async =>
      _parse(await _read(locations), StorageLocation.fromJson);

  /// [ProductSuggestion.imageVersion] der bekannten Produkte, die ein Bild haben.
  static Future<Map<int, String>> readImageVersions({bool onlyActive = false}) async {
    final known = _parse(await _read(products), ProductSuggestion.fromJson)?.$1 ?? const <ProductSuggestion>[];
    return {for (final p in known) if (p.active || !onlyActive) p.id!: ?p.imageVersion};
  }

  /// Bekanntes Produkt zu einem seiner Barcodes, mit seinen Chargen und deren Stand.
  static Future<(ProductSuggestion, List<InventoryEntry>, DateTime)?> find(String barcode) async {
    final known = _parse(await _read(products), ProductSuggestion.fromJson);
    final product = known?.$1.where((p) => p.barcodes.contains(barcode)).firstOrNull;
    if (product == null) return null;
    final stock = await readInventory();
    return (product, [...?stock?.$1.where((e) => e.productId == product.id)], stock?.$2 ?? known!.$2);
  }

  /// Ein Barcode des gemerkten Produkts [id].
  static Future<String?> barcodeOf(int id, String server) async {
    final known = _parse(await _read(products, server), ProductSuggestion.fromJson);
    return known?.$1.where((p) => p.id == id).firstOrNull?.barcodes.firstOrNull;
  }

  /// Ein Produkt, wie der Server es gerade genannt hat. Ein Barcode gehört immer nur zu
  /// einem. Steht er hier noch bei einem anderen, stimmt das nicht mehr: Meist ist es auf
  /// einem anderen Handy in diesem aufgegangen.
  static Future<void> remember(ProductSuggestion product, {String? server}) async {
    server ??= ApiConfig.baseUrl;
    final known = await _read(products, server);
    if (known == null) return;
    final now = product.toJson();
    bool same(Map<String, dynamic> p) =>
        p['id'] == product.id &&
        ['active', 'stock', 'surplus', 'barcode', 'package_size'].every((k) => p[k] == now[k]) &&
        jsonEncode(p['extra_barcodes']) == jsonEncode(now['extra_barcodes']) &&
        ProductSuggestion.fromJson(p).imageVersion == product.imageVersion;
    final others = known.$1.cast<Map<String, dynamic>>().where((p) => p['id'] != product.id).toList();
    final codes = product.barcodes.toSet();
    final left = others.where((p) => !ProductSuggestion.fromJson(p).barcodes.any(codes.contains)).toList();
    if (left.length == others.length && known.$1.any((p) => same(p as Map<String, dynamic>))) return;
    await _write(products, server, known.$2, [...left, now]);
    // Nebenher, denn nötig ist es selten: Zu wem die Packungen gehören und ob es das andere
    // mit anderen Barcodes noch gibt, weiß nur der Server.
    if (left.length < others.length) unawaited(_reload(server, [products, inventory]));
  }

  static Future<void> _reload(String server, List<String> paths) async {
    if (server != ApiConfig.baseUrl) return;
    try {
      for (final path in paths) {
        await fetch(path);
      }
    } on FoodStockApiException catch (e) {
      debugPrint('Nicht neu geladen: $e');
    }
  }

  /// Nach dem Zusammenführen: Das Produkt [gone] steckt jetzt in [product].
  static Future<void> merge(int gone, ProductSuggestion product, String server) async {
    if (await _read(products, server) case (final known, final time)?) {
      await _write(products, server, time, [
        for (final p in known) if (p['id'] != gone && p['id'] != product.id) p,
        product.toJson(),
      ]);
    }
    if (await _read(inventory, server) case (final known, final time)?) {
      final now = {'product_id': product.id, 'product_name': product.name, 'manufacturer': product.manufacturer};
      await _write(inventory, server, time, [
        for (final e in known) e['product_id'] == gone ? {...e as Map<String, dynamic>, ...now} : e,
      ]);
    }
  }

  /// Eine Wartungsaufgabe, wie der Server sie gerade genannt hat. Scheitert danach das
  /// Neuladen, steht sonst noch der alte Termin da. Entfernte fallen weg.
  static Future<void> rememberTask(Map<String, dynamic> task, String server) async {
    final known = await _read(maintenance, server);
    if (known == null) return;
    // Sortiert wie beim Server, nach Termin und mit den erledigten am Ende.
    String order(dynamic t) => '${t['due_date'] ?? '~'} ${t['name']}';
    await _write(maintenance, server, known.$2, [
      for (final t in known.$1) if (t['id'] != task['id']) t,
      if (task['active'] != false) task,
    ]..sort((a, b) => order(a).compareTo(order(b))));
  }

  /// Zählt die Haken und Buchungen, die der Server bestätigt hat.
  static int _changes = 0;

  /// Merkt sich einen bestätigten Haken auf der Einkaufsliste.
  static Future<void> rememberMark(int productId, String status, String server) async {
    _changes++;
    final known = await _read(shopping, server);
    if (known == null) return;
    await _write(shopping, server, known.$2, [
      for (final i in known.$1) i['product_id'] == productId ? {...i as Map<String, dynamic>, 'status': status} : i,
    ]);
  }

  /// Nach einer Buchung: Was eingekauft werden muss, rechnet nur der Server aus.
  static Future<void> reloadShopping(String server) => _reload(server, [shopping]);

  /// Merkt sich den Bestand nach einer bestätigten Buchung von [b]. [total] ist
  /// der Bestand des Produkts, den der Server nennt. Passt er nicht zu den
  /// Packungen, hat er sie anders verrechnet oder jemand anders etwas gebucht.
  /// Dann wird neu geladen.
  static Future<void> apply(PendingBooking b, int? total,
      List<InventoryEntry> Function(List<InventoryEntry>, PendingBooking) booking) async {
    _changes++;
    if (total != null) await _rememberStock(b, total);
    final known = _parse(await _read(inventory, b.server), InventoryEntry.fromJson);
    if (known == null) return;
    final stock = booking(known.$1, b);
    await _write(inventory, b.server, known.$2, [for (final e in stock) e.toJson()]);
    final counted = stock.where((e) => e.productId == b.stockId).fold(0, (sum, e) => sum + e.quantity);
    if (total == null || counted == max(0, total)) return;
    await _reload(b.server, [inventory]);
  }

  /// Ein Minus steht nur beim Produkt, in den Packungen ist es nicht zu sehen.
  /// Mit dem Einlagern kann sich auch die Packungsgröße geändert haben.
  static Future<void> _rememberStock(PendingBooking b, int total) async {
    final known = await _read(products, b.server);
    if (known == null) return;
    await _write(products, b.server, known.$2, [
      for (final p in known.$1)
        if (p['id'] == b.productId) {...p as Map<String, dynamic>, 'stock': total, ..._newSize(p, b)} else p,
    ]);
  }

  /// Der Server merkt sich die Größe bei dem Barcode, der gescannt wurde. Gehört er
  /// nicht zum Produkt, ändert er nichts.
  static Map<String, dynamic> _newSize(Map<String, dynamic> product, PendingBooking b) {
    final size = ServerVersion.canChangePackageSize ? b.packageSize : null, code = b.barcode;
    if (size == null) return const {};
    if (!ServerVersion.hasSeveralBarcodes || code == null || code == product['barcode']) return {'package_size': size};
    return {
      'extra_barcodes': [
        for (final e in product['extra_barcodes'] as List<dynamic>? ?? const [])
          e['barcode'] == code ? ProductBarcode(code, size).toJson() : e,
      ],
    };
  }

  static (List<T>, DateTime)? _parse<T>((List<dynamic>, DateTime)? saved, T Function(Map<String, dynamic>) fromJson) =>
      saved == null ? null : ([for (final e in saved.$1) fromJson(e as Map<String, dynamic>)], saved.$2);

  static Future<(List<dynamic>, DateTime)?> _read(String path, [String? server]) async {
    server ??= ApiConfig.baseUrl;
    try {
      final text = (await SharedPreferences.getInstance()).getString('cache$path');
      if (text == null) return null;
      final saved = jsonDecode(text) as Map<String, dynamic>;
      if (saved['server'] != server) return null;
      return (saved['data'] as List<dynamic>, DateTime.parse(saved['time'] as String));
    } catch (e) {
      debugPrint('Zwischenspeicher nicht lesbar: $e');
      return null;
    }
  }

  static Future<void> _write(String path, String server, DateTime time, List<dynamic> data) async {
    try {
      final text = jsonEncode({'server': server, 'time': time.toIso8601String(), 'data': data});
      await (await SharedPreferences.getInstance()).setString('cache$path', text);
    } catch (e) {
      debugPrint('Zwischenspeicher nicht geschrieben: $e');
    }
  }
}

/// Bestand, wie er nach den [bookings] aussieht. Abgelehnte zählen nicht mit.
List<InventoryEntry> stockAfter(List<InventoryEntry> stock, Iterable<PendingBooking> bookings) {
  for (final b in bookings.where((b) => !b.rejected)) {
    if (b.takeId != null && !b.taken) stock = stockAfterTaking(stock, b);
    if (b.addId != null) stock = stockAfterAdding(stock, b);
  }
  return stock;
}

/// Das Backend entnimmt das früheste MHD zuerst oder aus der gewählten Packung.
List<InventoryEntry> stockAfterTaking(List<InventoryEntry> stock, PendingBooking b) {
  final from = stock.where((e) => e.productId == b.stockId && (b.inventoryId == null || e.id == b.inventoryId));
  final taken = Map.fromEntries(fefoPlan(from.toList(), b.quantity).map((p) => MapEntry(p.$1, p.$2)));
  return [
    for (final e in stock)
      if (!taken.containsKey(e))
        e
      else if (e.quantity > taken[e]!)
        InventoryEntry.fromJson({...e.toJson(), 'quantity': e.quantity - taken[e]!}),
  ];
}

/// Neue Chargen reihen sich wie beim Backend nach MHD ein. Was davon schon
/// entnommen war, steht nicht mehr darin.
List<InventoryEntry> stockAfterAdding(List<InventoryEntry> stock, PendingBooking b) {
  final left = b.quantity - (b.alreadyTaken ?? 0);
  if (left == 0) return stock;
  final date = b.expirationDate;
  final next = date == null ? -1 : stock.indexWhere((e) => e.expirationDate?.isAfter(date) ?? true);
  return [...stock]..insert(
      next < 0 ? stock.length : next,
      InventoryEntry(
        id: 0,
        productId: b.stockId,
        productName: b.name,
        manufacturer: b.brand,
        unit: stock.where((e) => e.productId == b.stockId).firstOrNull?.unit ?? defaultUnit,
        quantity: left,
        expirationDate: date,
        storageLocationId: b.locationId,
        addedAt: b.createdAt.toUtc().toIso8601String(),
        status: 'active',
      ),
    );
}
