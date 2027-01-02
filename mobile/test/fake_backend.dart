import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/services/foodstock_api_client.dart';
import 'package:foodstockmobile/services/inventory_service.dart' show isoDate;
import 'package:foodstockmobile/services/network.dart';
import 'package:foodstockmobile/services/new_product_images.dart';
import 'package:foodstockmobile/services/outbox.dart';
import 'package:foodstockmobile/services/product_images.dart';
import 'package:foodstockmobile/services/public_images.dart';
import 'package:foodstockmobile/services/public_products.dart';
import 'package:foodstockmobile/services/server_version.dart';
import 'package:foodstockmobile/ui/widgets/tab_loader.dart' show daysUntil;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Kleines Backend im Speicher, mit den Antwortformaten von FoodStock 1.0.3.
/// Mit [version] 1.0.4 beachtet es die gewählten Packungen, liefert Bilder,
/// trägt beim Korrigieren Packungen aus und beendet Anmeldungen nach einem neuen Passwort.
/// Mit 1.0.6 kennt es Wartungsaufgaben, mit 1.0.7 mehrere Barcodes pro Produkt.
///
/// Es antwortet unter jeder Adresse. Nach jedem Test prüft es, dass kein Token
/// an einen anderen Server ging als den, der ihn zuerst bekommen hat.
class FakeBackend {
  FakeBackend() {
    addTearDown(() => expect(leaks, isEmpty, reason: 'Token an einen fremden Server geschickt'));
    FoodStockApiClient()
      ..httpClient = MockClient(_handle)
      ..reachable = true
      ..clearAccessToken();
    ImageQueue.restart();
    Outbox.restart();
    ServerVersion.restart();
    ProductImages.restart();
    PublicImages.restart();
    PublicProducts.restart();
    Network.ask = () async => unmetered;
  }

  String version = '1.0.3';
  bool get _recent => version != '1.0.3';
  bool _since(String needed) => ServerVersion.isAtLeast(version, needed);

  /// Wartungsaufgaben und ihr Verlauf, ab [version] 1.0.6.
  final tasks = <Map<String, dynamic>>[];
  final done = <Map<String, dynamic>>[];

  /// Bilder nach Produktnummer, und was Open Food Facts zu einem Barcode hätte.
  final images = <int, Uint8List>{};
  final publicImages = <String, Uint8List>{};
  int _changes = 0;

  /// Zu welchem Server ein Token gehört, und wohin er fälschlich ging.
  final _home = <String, String>{};
  final leaks = <String>[];

  /// Anmeldungen, die ein neues Passwort beendet hat.
  final _ended = <String>{};

  int _logins = 0;

  final requests = <http.Request>[];
  final locations = <Map<String, dynamic>>[
    {'id': 1, 'name': 'Keller', 'parent_id': null, 'active': true},
    {'id': 2, 'name': 'Kühlschrank', 'parent_id': null, 'active': true},
  ];
  final products = <Map<String, dynamic>>[];
  final shopping = <Map<String, dynamic>>[];
  final inventory = <Map<String, dynamic>>[];
  final suggestions = <String, String>{};
  final brands = <String, String>{}; // Marke zum Vorschlag
  final packages = <String, int>{}; // Stück pro Packung laut Open Food Facts oder Name, ab 1.0.6

  /// Antwort von Open Food Facts für bekannte Produkte, nach Barcode.
  final publicData = <String, Map<String, dynamic>>{};

  /// Ein Server vor 1.0.3 kennt `/products/{id}/external` nicht.
  bool oldServer = false;
  bool admin = true;

  /// Benutzer 1 ist angemeldet, seine Rolle bestimmt [admin].
  final users = <Map<String, dynamic>>[
    {'id': 1, 'username': 'test', 'role': 'admin', 'active': true, 'created_at': '2026-01-01T00:00:00'},
  ];

  /// Zeilen aus `/transactions`, älteste zuerst.
  final transactions = <Map<String, dynamic>>[];
  final _applied = <String>{};

  /// Server nicht erreichbar.
  bool offline = false;

  /// Ob das Handy dann trotzdem ins Internet kommt, also zu Open Food Facts.
  bool internet = false;

  /// Netz ohne Datenlimit. Nur dann lädt die App Bilder vorab.
  bool unmetered = false;

  /// Was Open Food Facts der App selbst zu einem Barcode antwortet, als `product`.
  final world = <String, Map<String, dynamic>>{};

  /// Eine feste Antwort von dort, zum Beispiel die Anmeldeseite eines fremden WLANs.
  http.Response? worldAnswer;
  List<http.Request> get askedWorld => [for (final r in requests) if (r.url.host == PublicProducts.host) r];

  /// Bucht, die Antwort geht aber verloren. Gilt für die nächste passende Anfrage.
  /// Bucht, antwortet aber einmal mit 500.
  String? failAfter;
  String? loseAnswerFor;

  /// Die nächste passende Anfrage kommt gar nicht erst an.
  String? failFor;
  int meStatus = 200;

  /// Feste Antwort für einen Pfad, z. B. eine Ablehnung.
  final answers = <String, (int, Object)>{};

  /// Solange gesetzt, bleiben Buchungen beim Server hängen.
  Completer<void>? hold;

  /// Lesende Anfragen an diese Pfade warten, bis der Completer fertig ist.
  final slowReads = <String, Completer<void>>{};
  int _writing = 0, maxWriting = 0;

  Map<String, dynamic> addProduct(String barcode, String name, {int? location, String? brand, int packageSize = 1}) {
    final p = {
      'id': products.fold(0, (last, p) => max(last, p['id'] as int)) + 1, 'barcode': barcode, 'name': name, 'manufacturer': brand, 'category': null, //
      'unit': 'Stück', 'image_path': null, 'default_storage_location_id': location, 'minimum_stock': 0,
      'ideal_stock': null, if (_since('1.0.5')) 'package_size': packageSize, 'active': true, 'updated_at': '2026-01-01T00:00:00',
      if (_since('1.0.7')) 'extra_barcodes': <Map<String, dynamic>>[],
    };
    products.add(p);
    return p;
  }

  /// Ein weiterer Barcode, ab [version] 1.0.7.
  void addBarcode(int productId, String barcode, int packageSize) =>
      _extra(products.firstWhere((p) => p['id'] == productId)).add({'barcode': barcode, 'package_size': packageSize});

  static List<Map<String, dynamic>> _extra(Map<String, dynamic> p) =>
      p['extra_barcodes'] as List<Map<String, dynamic>>? ?? [];

  /// Das Produkt mit diesem Barcode und der Eintrag, der dessen Packungsgröße hat.
  (Map<String, dynamic>, Map<String, dynamic>)? _withBarcode(Object? barcode) {
    for (final p in products) {
      for (final entry in [p, ..._extra(p)]) {
        if (barcode != null && entry['barcode'] == barcode) return (p, entry);
      }
    }
    return null;
  }

  (int, Object) _barcodes(http.Request r, int id, String? code, Map<String, dynamic> Function(Map<String, dynamic>) out) {
    final product = products.where((p) => p['id'] == id).firstOrNull;
    if (product == null) return (404, {'detail': 'Produkt nicht gefunden'});
    final b = r.body.isEmpty ? const {} : jsonDecode(r.body) as Map<String, dynamic>;
    if (r.method == 'POST') {
      if (_withBarcode(b['barcode']) case (final owner, _)?) {
        return owner == product
            ? (200, out(product))
            : (409, {'detail': 'Der Barcode gehört schon zu „${owner['name']}“'});
      }
      addBarcode(id, b['barcode'] as String, b['package_size'] as int? ?? 1);
      return (201, out(product));
    }
    if (!admin) return (403, {'detail': 'Administratorrechte erforderlich'});
    final entry = _extra(product).where((e) => e['barcode'] == code).firstOrNull;
    if (entry == null) return (404, {'detail': 'Diesen weiteren Barcode hat das Produkt nicht'});
    r.method == 'DELETE' ? _extra(product).remove(entry) : entry['package_size'] = b['package_size'];
    return (200, out(product));
  }

  /// [sourceId] geht in [id] auf. false, wenn es eines davon nicht gibt.
  bool merge(int id, int sourceId) {
    final target = products.where((p) => p['id'] == id).firstOrNull;
    final source = products.where((p) => p['id'] == sourceId).firstOrNull;
    if (target == null || source == null) return false;
    for (final i in inventory.where((i) => i['product_id'] == sourceId)) {
      i.addAll({'product_id': id, 'product_name': target['name'], 'manufacturer': target['manufacturer']});
    }
    for (final t in transactions.where((t) => t['Transaction']['product_id'] == sourceId)) {
      t['name'] = target['name'];
      t['Transaction']['product_id'] = id;
    }
    _extra(target).addAll([
      ..._extra(source),
      if (source['barcode'] != null) {'barcode': source['barcode'], 'package_size': source['package_size']},
    ]);
    if (images.remove(sourceId) case final image? when images[id] == null) setImage(id, image);
    products.remove(source);
    log(id, 'merged', 0, 'Zusammengeführt mit „${source['name']}“');
    return true;
  }

  /// Der Pfad bleibt beim Ersetzen gleich, nur `updated_at` ändert sich.
  void setImage(int productId, Uint8List? bytes) {
    bytes == null ? images.remove(productId) : images[productId] = bytes;
    products.firstWhere((p) => p['id'] == productId)
      ..['image_path'] = bytes == null ? null : 'products/$productId.jpg'
      ..['updated_at'] = '2026-01-02T00:00:${'${++_changes}'.padLeft(2, '0')}';
  }

  /// [added] ist UTC ohne Zeitzone wie bei [log].
  void stockUp(int productId, int quantity, String? date, {int? location, String added = '2026-01-01T12:00:00'}) =>
      inventory.add({
        'id': inventory.length + 1, 'product_id': productId, //
        'product_name': products.firstWhere((p) => p['id'] == productId)['name'], 'unit': 'Stück', //
        'manufacturer': products.firstWhere((p) => p['id'] == productId)['manufacturer'],
        'quantity': quantity, 'expiration_date': date, 'storage_location_id': location, 'status': 'active',
        if (_since('1.0.5')) 'added_at': added,
      });

  /// Setzt ein Produkt auf die Einkaufsliste.
  void needs(int productId, {int quantity = 1, String status = 'needed'}) {
    final p = products.firstWhere((p) => p['id'] == productId);
    shopping.add({
      'product_id': productId, 'name': p['name'], 'manufacturer': p['manufacturer'], 'quantity': quantity, //
      'unit': 'Stück', 'current_stock': 0, 'minimum_stock': 2, 'ideal_stock': null, 'status': status,
    });
  }

  /// Packungen, deren MHD in [from] bis [to] Tagen ist.
  int _expiring(int? from, int to) => inventory.where((i) {
        if (i['expiration_date'] == null) return false;
        final days = daysUntil(DateTime.parse(i['expiration_date'] as String));
        return days <= to && (from == null || days >= from);
      }).length;

  /// [at] ist UTC ohne Zeitzone, so antwortet das Backend mit SQLite.
  void log(int productId, String event, int delta, String? reason,
          {String at = '2026-01-01T12:00:00', String? user, String? until, bool undone = false}) =>
      transactions.add({
        'Transaction': {
          'id': transactions.length + 1, 'product_id': productId, 'inventory_id': null, 'user_id': 1, //
          'event': event, 'quantity_delta': delta, 'reason': reason, 'client_operation_id': null, 'created_at': at,
        },
        'name': products.firstWhere((p) => p['id'] == productId)['name'],
        'username': user ?? 'test',
        if (_recent) 'expiration_date': until,
        if (_since('1.0.5')) 'undone': event == 'consumed' ? undone : null,
      });

  /// Wie im Backend: Fehlmengen zählen gegen den Bestand, die Packungen bleiben.
  int _stock(int id) => inventory
      .where((i) => i['product_id'] == id)
      .fold(0, (sum, i) => sum + (i['status'] == 'missing' ? -1 : 1) * (i['quantity'] as int));

  List<http.Request> sent(String method, String path) =>
      requests.where((r) => r.method == method && r.url.path == path).toList();

  static String _publicUrl(String code) => 'https://images.openfoodfacts.org/$code.jpg';

  static String? _token(http.Request r) => r.headers['Authorization'];

  Future<http.Response> _handle(http.Request r) async {
    requests.add(r);
    if (_token(r) case final token?) {
      final server = r.url.origin, home = _home.putIfAbsent(token, () => server);
      if (home != server) leaks.add('${r.method} ${r.url} mit dem Token von $home');
    }
    if (r.method == 'GET') {
      await slowReads[r.url.path]?.future;
      return _respond(r);
    }
    if (++_writing > maxWriting) maxWriting = _writing;
    try {
      await hold?.future;
      return await _respond(r);
    } finally {
      _writing--;
    }
  }

  Future<http.Response> _respond(http.Request r) async {
    final path = r.url.path, public = r.url.host.endsWith('openfoodfacts.org');
    if (offline && !(public && internet)) throw http.ClientException('offline');
    if (r.url.host == PublicProducts.host) {
      if (worldAnswer case final fixed?) return fixed;
      final code = path.split('/').last.split('.').first, product = world[code];
      final answer = {'code': code, 'status': product == null ? 0 : 1, 'product': ?product};
      return http.Response.bytes(utf8.encode(jsonEncode(answer)), product == null ? 404 : 200);
    }
    if (failFor == path) {
      failFor = null;
      throw http.ClientException('Verbindung weg');
    }
    if (r.url.host == 'images.openfoodfacts.org') {
      final image = publicImages[path.substring(1).split('.').first];
      return image == null ? http.Response('', 404) : http.Response.bytes(image, 200);
    }
    final result = _answer(r, path);
    if (failAfter == path) {
      failAfter = null;
      return http.Response(jsonEncode({'detail': 'Interner Fehler'}), 500);
    }
    if (loseAnswerFor == path) {
      loseAnswerFor = null;
      throw http.ClientException('Antwort verloren');
    }
    if (result.$2 case final Uint8List image) {
      final etag = '"${base64Encode(image).hashCode}"';
      return r.headers['If-None-Match'] == etag
          ? http.Response('', 304)
          : http.Response.bytes(image, 200, headers: {'etag': etag});
    }
    return http.Response.bytes(utf8.encode(jsonEncode(result.$2)), result.$1);
  }

  (int, Object) _answer(http.Request r, String path) {
    Map<String, dynamic> body() => jsonDecode(r.body) as Map<String, dynamic>;
    Map<String, dynamic> withStock(Map<String, dynamic> p) {
      final stock = _stock(p['id'] as int);
      final there = inventory.where((i) => i['product_id'] == p['id'] && i['status'] == 'active');
      final listed = there.fold<int>(0, (sum, i) => sum + (i['quantity'] as int));
      return {...p, 'stock': stock, if (_recent) 'surplus': listed - max(0, stock)};
    }


    if (path == '/' && !answers.containsKey('/')) {
      return (200, {'application': 'FoodStock', 'status': 'ok', 'version': version});
    }
    if (path == '/health') return (200, {'status': 'healthy', 'database': 'connected'});
    if (path == '/auth/token') {
      final token = 'token-${++_logins}';
      _home['Bearer $token'] = r.url.origin;
      return answers[path] ?? (200, {'access_token': token, 'token_type': 'bearer'});
    }
    if (_ended.contains(_token(r))) return (401, {'detail': 'Das Passwort wurde geändert, bitte neu anmelden'});
    if (path == '/auth/me') {
      return meStatus == 200
          ? (200, {...users.first, 'role': admin ? 'admin' : 'user'})
          : (meStatus, {'detail': 'Fehler'});
    }
    if (answers[path] case final fixed?) return fixed;
    if (meStatus == 401) return (401, {'detail': 'Ungültiges oder abgelaufenes Token'});
    if (path == '/dashboard') {
      return (200, {
        'inventory_units': inventory.where((i) => i['status'] == 'active').fold(0, (sum, i) => sum + (i['quantity'] as int)),
        'expiring': {'expired': _expiring(null, -1), 'urgent': _expiring(0, 3), 'soon': _expiring(4, 7), 'upcoming': 0},
        'shopping_items': shopping.where((i) => i['status'] == 'needed' || i['status'] == 'on_list').length,
        if (_maintained) 'maintenance': {'due': _dueWithin(null, 0), 'soon': _dueWithin(1, 7)},
      });
    }
    if (_maintained && path.startsWith('/maintenance')) return _maintenance(r, path);
    if (path == '/storage-locations') {
      if (r.method == 'POST') {
        locations.add({'id': locations.length + 1, 'name': body()['name'], 'parent_id': null, 'active': true});
        return (201, locations.last);
      }
      return (200, locations.where((l) => l['active'] == true).toList());
    }
    final place = RegExp(r'^/storage-locations/(\d+)$').firstMatch(path);
    if (place != null) {
      if (!admin) return (403, {'detail': 'Administratorrechte erforderlich'});
      return (200, locations.firstWhere((l) => l['id'] == int.parse(place[1]!))..addAll(body()));
    }
    if (path == '/shopping-list') return (200, shopping);
    if (RegExp(r'^/shopping-list/(\d+)$').firstMatch(path) case final listed? when r.method == 'PATCH') {
      final item = shopping.where((i) => i['product_id'] == int.parse(listed[1]!)).firstOrNull;
      if (item == null) return (404, {'detail': 'Der Artikel steht nicht auf der Einkaufsliste'});
      item['status'] = body()['status'];
      return (200, {'status': item['status'] as String});
    }
    if (path.startsWith('/scan/')) {
      final code = path.substring(6);
      if (_withBarcode(code) case (final known, final entry)?) {
        final hint = entry == known && known['package_size'] == 1 ? packages[code] : null;
        return (200, {
          'found': true, 'source': 'local', 'product': withStock(known), //
          if (_since('1.0.6')) 'package_size_hint': hint,
          if (_since('1.0.7')) 'package_size': entry['package_size'],
        });
      }
      final name = suggestions[code];
      return (200, {
        'found': false,
        'source': name == null ? null : 'openfoodfacts',
        if (name != null)
          'suggestion': {
            'barcode': code, 'name': name, 'manufacturer': brands[code], 'category': null, //
            if (publicImages.containsKey(code)) 'remote_image_url': _publicUrl(code),
            if (_since('1.0.6')) 'package_size': packages[code],
          },
      });
    }
    final image = RegExp(r'^/products/(\d+)/image(/external)?$').firstMatch(path);
    if (image != null) return _image(r, int.parse(image[1]!), withStock, external: image[2] != null);
    final barcodes = RegExp(r'^/products/(\d+)/(barcodes|merge)(?:/(.+))?$').firstMatch(path);
    if (barcodes != null && _since('1.0.7')) {
      final id = int.parse(barcodes[1]!);
      if (barcodes[2] == 'barcodes') return _barcodes(r, id, barcodes[3], withStock);
      if (!admin) return (403, {'detail': 'Administratorrechte erforderlich'});
      final target = products.where((p) => p['id'] == id).firstOrNull;
      if (target?['active'] == false) {
        return (409, {'detail': '„${target!['name']}“ wurde entfernt. Bitte ein anderes Produkt behalten'});
      }
      return merge(id, body()['source_id'] as int)
          ? (200, withStock(products.firstWhere((p) => p['id'] == id)))
          : (404, {'detail': 'Produkt nicht gefunden'});
    }
    final managed = _manage(r, path, withStock);
    if (managed != null) return managed;
    if (path == '/products') {
      if (r.method == 'GET') {
        final all = r.url.queryParameters['include_inactive'] == 'true';
        return (200, products.where((p) => all || p['active'] == true).map(withStock).toList());
      }
      final b = body();
      if (_withBarcode(b['barcode']) != null) return (409, {'detail': 'Barcode existiert bereits'});
      return (201, withStock(addProduct(b['barcode'] as String, b['name'] as String,
          location: b['default_storage_location_id'] as int?, brand: b['manufacturer'] as String?,
          packageSize: b['package_size'] as int? ?? 1)));
    }
    if (path == '/inventory') {
      if (r.method == 'GET') {
        final active = inventory.where((i) => i['status'] == 'active' && (i['quantity'] as int) > 0).toList()
          ..sort(_byDate);
        return (200, active);
      }
      final b = body();
      final id = b['product_id'] as int;
      if (_applied.contains(b['client_operation_id'])) {
        return (201, {'status': 'already_applied', if (_recent) 'stock': _stock(id)});
      }
      if (!products.any((p) => p['id'] == id)) return (404, {'detail': 'Produkt nicht gefunden'});
      _applied.add(b['client_operation_id'] as String);
      if (_since('1.0.6') && b['package_size'] != null) {
        final product = products.firstWhere((p) => p['id'] == id), code = _since('1.0.7') ? b['barcode'] : null;
        final entry = code == null ? product : [product, ..._extra(product)].where((e) => e['barcode'] == code).firstOrNull;
        entry?['package_size'] = b['package_size'];
      }
      var used = 0;
      if (_recent && !inventory.any((i) => i['product_id'] == id && i['status'] == 'active' && i['quantity'] != 0)) {
        final open = max(0, -_stock(id));
        for (final gap in inventory.where((i) => i['product_id'] == id)) {
          gap['quantity'] = 0;
        }
        if (b['settle_missing'] == true) {
          used = min(open, b['quantity'] as int);
          if (open > used) _miss(id, open - used);
        }
      }
      stockUp(id, (b['quantity'] as int) - used, b['expiration_date'] as String?,
          location: b['storage_location_id'] as int?,
          added: DateTime.now().toUtc().toIso8601String().replaceFirst('Z', ''));
      final wanted = products.firstWhere((p) => p['id'] == id)['minimum_stock'] as int;
      // Reicht es noch nicht, steht es wieder offen auf der Liste.
      if (_stock(id) >= wanted) shopping.removeWhere((i) => i['product_id'] == id);
      for (final i in shopping.where((i) => i['product_id'] == id)) {
        i['status'] = 'on_list';
      }
      return (201, {'status': 'created', 'inventory_id': inventory.last['id'], 'stock': _stock(id)});
    }
    if (path == '/ai/prompt') return (200, {'prompt': 'Erstelle 3 Rezeptvorschläge'});
    final external = RegExp(r'^/products/(\d+)/external$').firstMatch(path);
    if (external != null && !oldServer) {
      final product = products.firstWhere((p) => p['id'] == int.parse(external[1]!));
      final code = (product['barcode'] ?? _extra(product).firstOrNull?['barcode']) as String;
      final data = publicImages.containsKey(code)
          ? {'barcode': code, ...?publicData[code], 'remote_image_url': _publicUrl(code)}
          : publicData[code];
      return (200, {'found': data != null, 'source': data == null ? null : 'openfoodfacts', 'suggestion': data});
    }
    final edit = RegExp(r'^/products/(\d+)$').firstMatch(path);
    if (edit != null && r.method == 'PATCH') {
      if (!admin) return (403, {'detail': 'Administratorrechte erforderlich'});
      final p = products.firstWhere((p) => p['id'] == int.parse(edit[1]!)), b = body();
      if (b['name'] == null) return _invalid('name', 'Field required');
      if (b['barcode'] != p['barcode']) {
        if (_withBarcode(b['barcode']) case (final owner, _)?) {
          final own = owner == p ? 'Der Barcode ist schon ein weiterer Barcode dieses Produkts' : null;
          return (409, {'detail': own ?? 'Barcode existiert bereits'});
        }
      }
      return (200, withStock(p..addAll(b)));
    }
    final consume = RegExp(r'^/products/(\d+)/consume$').firstMatch(path);
    if (consume != null) {
      final id = int.parse(consume[1]!), b = body();
      if (!products.any((p) => p['id'] == id)) return (404, {'detail': 'Produkt nicht gefunden'});
      if (_applied.contains(b['client_operation_id'])) return (200, {'status': 'already_applied', 'stock': _stock(id)});
      var open = b['quantity'] as int;
      var batches = inventory.where((i) => i['product_id'] == id && i['status'] == 'active').toList();
      if (_recent && b['inventory_id'] != null) {
        final chosen = inventory.where((i) => i['id'] == b['inventory_id'] && i['product_id'] == id).firstOrNull;
        if (chosen == null) return (404, {'detail': 'Diese Packung gehört nicht zu diesem Produkt'});
        final there = chosen['quantity'] as int;
        if (there == 0) return (409, {'detail': 'Diese Packung ist nicht mehr im Bestand'});
        if (there < open) {
          return (409, {'detail': 'In dieser Packung ist nicht genug: $there Stück vorhanden, $open angefordert'});
        }
        batches = [chosen];
      }
      _applied.add(b['client_operation_id'] as String);
      for (final i in batches..sort(_byDate)) {
        final take = open < (i['quantity'] as int) ? open : i['quantity'] as int;
        i['quantity'] = (i['quantity'] as int) - take;
        open -= take;
      }
      if (open > 0) _miss(id, open);
      return (200, {'status': 'consumed', 'stock': _stock(id)});
    }
    return (404, {'detail': 'Not Found'});
  }

  bool get _maintained => ServerVersion.isAtLeast(version, '1.0.6');

  /// [due] und [doneOn] in Tagen ab heute. [every] zum Beispiel `(4, 'week')`.
  Map<String, dynamic> addTask(String name, {int? due, (int, String)? every, String? note, int? doneOn, String? by}) {
    final task = <String, dynamic>{
      'id': tasks.length + 1, 'name': name, 'note': note, 'interval_count': every?.$1, 'interval_unit': every?.$2, //
      'due_date': due == null ? null : day(due), 'active': true,
    };
    tasks.add(task);
    if (doneOn != null) {
      _complete(task, day(doneOn), by ?? 'test', due: task['due_date'] as String?);
      done.last['recorded_at'] = '${day(doneOn)}T12:00:00';
    }
    return task;
  }

  static String day(int fromToday) {
    final now = DateTime.now();
    return isoDate(DateTime(now.year, now.month, now.day + fromToday));
  }

  int _dueWithin(int? from, int to) => tasks.where((t) {
        if (t['active'] != true || t['due_date'] == null) return false;
        final days = daysUntil(DateTime.parse(t['due_date'] as String));
        return days <= to && (from == null || days >= from);
      }).length;

  /// Trägt ein. [due] ist der neue Termin, sonst wird er nicht angefasst.
  Map<String, dynamic> _complete(Map<String, dynamic> task, String on, String who, {required String? due}) {
    done.add({
      'id': done.length + 1, 'task': task['id'], 'done_on': on, 'username': who, 'undone': false, //
      'recorded_at': DateTime.now().toUtc().toIso8601String(), 'before': task['due_date'], 'after': due,
    });
    task['due_date'] = due;
    return done.last;
  }

  /// Die Rechenregel steht hier noch einmal, damit ein Fehler in der App auffällt.
  static String? _next(String on, int? count, String? unit) {
    if (count == null) return null;
    final d = DateTime.parse(on);
    if (unit == 'day' || unit == 'week') return isoDate(DateTime(d.year, d.month, d.day + count * (unit == 'week' ? 7 : 1)));
    final month = d.month - 1 + count * (unit == 'year' ? 12 : 1);
    final year = d.year + month ~/ 12, length = DateTime(year, month % 12 + 2, 0).day;
    return isoDate(DateTime(year, month % 12 + 1, min(d.day, length)));
  }

  (int, Object) _maintenance(http.Request r, String path) {
    final match = RegExp(r'^/maintenance(?:/(\d+)(?:/(done|history)(?:/(\d+)/undo)?)?)?$').firstMatch(path)!;
    final id = int.tryParse(match[1] ?? ''), part = match[2], entry = int.tryParse(match[3] ?? '');
    Iterable<Map<String, dynamic>> valid(int task) => done.where((e) => e['task'] == task && e['undone'] == false);
    Map<String, dynamic> out(Map<String, dynamic> t) {
      final last = valid(t['id'] as int).lastOrNull;
      return {...t, 'last_done_on': last?['done_on'], 'last_done_by': last?['username']};
    }

    Map<String, dynamic> body() => jsonDecode(r.body) as Map<String, dynamic>;
    const refused = (403, {'detail': 'Administratorrechte erforderlich'});
    if (id == null) {
      if (r.method == 'GET') {
        final shown = tasks.where((t) => t['active'] == true).toList()
          ..sort((a, b) => (a['due_date'] as String? ?? '9999').compareTo(b['due_date'] as String? ?? '9999'));
        return (200, shown.map(out).toList());
      }
      if (!admin) return refused;
      final b = body();
      tasks.add({'id': tasks.length + 1, 'note': null, 'interval_count': null, 'interval_unit': null, ...b, 'active': true});
      return (201, out(tasks.last));
    }
    final task = tasks.where((t) => t['id'] == id).firstOrNull;
    if (task == null || task['active'] != true && r.method != 'PATCH') {
      return (404, {'detail': 'Diese Aufgabe gibt es nicht'});
    }
    if (part == null) {
      if (!admin) return refused;
      if (r.method == 'PATCH') return (200, out(task..addAll(body())));
      task['active'] = false;
      return (200, {'status': 'deactivated', 'id': id});
    }
    if (part == 'done') {
      final b = body(), on = b['done_on'] as String? ?? day(0), operation = b['client_operation_id'] as String;
      (int, Object) answer(String status, Object? entry) =>
          (200, {'status': status, 'completion_id': entry, 'task': out(task)});
      if (_applied.contains(operation)) {
        return answer('already_applied', done.firstWhere((e) => e['operation'] == operation)['id']);
      }
      if (task['due_date'] == null) return (409, {'detail': 'Diese Aufgabe ist schon erledigt'});
      if (on.compareTo(day(0)) > 0) return (422, {'detail': 'Das Datum liegt in der Zukunft'});
      if (valid(id).lastOrNull case final last? when on.compareTo(last['done_on'] as String) <= 0) {
        return (409, {'detail': 'Für diesen Tag oder später gibt es schon einen Eintrag'});
      }
      _applied.add(operation);
      final entry = _complete(task, on, users.first['username'] as String,
          due: _next(on, task['interval_count'] as int?, task['interval_unit'] as String?));
      entry['operation'] = operation;
      return answer('done', entry['id']);
    }
    bool mine(Map<String, dynamic> e) => admin || e['username'] == users.first['username'];
    final last = valid(id).lastOrNull;
    if (entry == null) {
      return (200, [
        for (final e in done.reversed.where((e) => e['task'] == id))
          {
            for (final k in ['id', 'done_on', 'username', 'recorded_at', 'undone']) k: e[k],
            'can_undo': identical(e, last) && mine(e),
          },
      ]);
    }
    final e = done.firstWhere((e) => e['id'] == entry);
    if (e['undone'] == true) return (200, {'status': 'already_applied', 'completion_id': entry, 'task': out(task)});
    if (!mine(e)) return refused;
    if (!identical(e, last)) return (409, {'detail': 'Nur der letzte Eintrag lässt sich zurücknehmen'});
    e['undone'] = true;
    if (task['due_date'] == e['after']) task['due_date'] = e['before'];
    return (200, {'status': 'undone', 'completion_id': entry, 'task': out(task)});
  }

  /// 1.0.3 nimmt Bilder nur an. Alles andere kennt es nicht.
  (int, Object) _image(http.Request r, int id, Map<String, dynamic> Function(Map<String, dynamic>) withStock,
      {required bool external}) {
    if (!_recent && external) return (404, {'detail': 'Not Found'});
    if (!_recent && r.method != 'POST') return (405, {'detail': 'Method Not Allowed'});
    if (r.method == 'GET') {
      return images[id] == null ? (404, {'detail': 'Das Produkt hat kein Bild'}) : (200, images[id]!);
    }
    if (!admin) return (403, {'detail': 'Administratorrechte erforderlich'});
    final product = products.firstWhere((p) => p['id'] == id);
    if (external) {
      final found = publicImages[product['barcode']];
      if (found == null) return (404, {'detail': 'Open Food Facts hat kein Bild zu diesem Produkt'});
      setImage(id, found);
    } else if (r.method == 'DELETE') {
      setImage(id, null);
    } else {
      // Ein Zeichen je Byte, damit sich der Text zerlegen lässt.
      final boundary = RegExp('boundary=(.+)').firstMatch(r.headers['content-type']!)![1]!;
      final part = latin1.decode(r.bodyBytes).split('--$boundary')[1], end = part.indexOf('\r\n\r\n');
      final head = part.substring(0, end).toLowerCase();
      if (!head.contains('name="file"')) return _invalid('file', 'Field required');
      if (!head.contains('content-type: image/jpeg')) {
        return (415, {'detail': 'Nur JPEG, PNG und WebP sind erlaubt'});
      }
      setImage(id, latin1.encode(part.substring(end + 4, part.length - 2)));
    }
    return (200, withStock(product));
  }

  (int, Object) _invalid(String field, String message) => (422, {
        'detail': _recent
            ? 'Eingabe „$field“ ist ungültig'
            : [
                {'type': 'value_error', 'loc': ['body', field], 'msg': message},
              ],
      });

  void _miss(int id, int quantity) {
    stockUp(id, quantity, null);
    inventory.last['status'] = 'missing';
  }

  /// Eine Korrektur ab 1.0.4. [packages] sagt, was in welcher Packung fehlt, und
  /// ist nur entbehrlich, wenn es klar ist. Gibt eine Ablehnung zurück oder null.
  (int, Object)? _correct(int id, int delta, List<dynamic>? packages) {
    final own = inventory.where((i) => i['product_id'] == id && i['quantity'] != 0).toList();
    final there = own.where((i) => i['status'] == 'active').toList()..sort(_byDate);
    final listed = there.fold<int>(0, (sum, i) => sum + (i['quantity'] as int)), wanted = _stock(id) + delta;
    final int gone = max(0, listed - max(0, wanted));
    if (delta == 0 && gone == 0) return (422, {'detail': 'Korrektur darf nicht 0 sein'});
    if (packages == null) {
      if (there.length > 1 && gone > 0 && gone < listed) {
        return (422, {'detail': 'Bitte auswählen, welche Packungen es nicht mehr gibt: zusammen $gone Stück'});
      }
      packages = [
        for (final i in there)
          if (gone > 0) {'inventory_id': i['id'], 'quantity': min(gone, i['quantity'] as int)},
      ];
    }
    final parts = [
      for (final p in packages) (there.where((i) => i['id'] == p['inventory_id']).firstOrNull, p['quantity'] as int),
    ];
    if (parts.any((p) => p.$1 == null)) return (409, {'detail': 'Diese Packung ist nicht mehr im Bestand'});
    if (parts.any((p) => p.$2 > (p.$1!['quantity'] as int))) {
      return (409, {'detail': 'In dieser Packung ist nicht genug'});
    }
    final chosen = parts.fold(0, (sum, p) => sum + p.$2);
    if (chosen != gone) {
      return (422, {'detail': 'Die gewählten Packungen ergeben zusammen $chosen Stück, es müssen $gone Stück sein'});
    }
    for (final (entry, taken) in parts) {
      entry!['quantity'] = (entry['quantity'] as int) - taken;
    }
    for (final gap in own.where((i) => i['status'] == 'missing')) {
      gap['quantity'] = 0;
    }
    final rest = wanted - (listed - gone);
    if (rest > 0) stockUp(id, rest, null);
    if (rest < 0) _miss(id, -rest);
    return null;
  }

  /// Verwaltung: Benutzer, Verlauf, Korrektur, Entfernen. null, wenn [path] nicht dazugehört.
  (int, Object)? _manage(http.Request r, String path, Map<String, dynamic> Function(Map<String, dynamic>) withStock) {
    final match = RegExp(r'^/(users|transactions|products)(?:/(\d+)(/correct|/undo)?)?$').firstMatch(path);
    if (match == null) return null;
    final area = match[1]!, id = int.tryParse(match[2] ?? ''), correct = match[3] == '/correct';
    if (area == 'products' && !correct && (id == null || r.method == 'PATCH')) return null;
    final product = area == 'products' ? products.where((p) => p['id'] == id).firstOrNull : null;
    if (area == 'products' && product == null) return (404, {'detail': 'Produkt nicht gefunden'});
    if (area == 'products' && r.method == 'GET') return (200, withStock(product!));
    if (!admin) return (403, {'detail': 'Administratorrechte erforderlich'});

    if (r.method == 'DELETE') {
      product!['active'] = false;
      return (200, {'status': 'deactivated', 'id': id!});
    }
    if (match[3] == '/undo') {
      if (!_since('1.0.5')) return (404, {'detail': 'Not Found'});
      final line = transactions.firstWhere((t) => t['Transaction']['id'] == id);
      final lines = transactions.where((t) =>
          t['undone'] != null &&
          t['Transaction']['product_id'] == line['Transaction']['product_id'] &&
          t['Transaction']['created_at'] == line['Transaction']['created_at']).toList();
      final productId = line['Transaction']['product_id'] as int;
      if (line['undone'] as bool) return (200, {'status': 'already_applied', 'stock': _stock(productId)});
      for (final t in lines) {
        t['undone'] = true;
        final quantity = -(t['Transaction']['quantity_delta'] as int);
        stockUp(productId, quantity, t['expiration_date'] as String?);
        log(productId, 'corrected', quantity, 'Auslagerung rückgängig gemacht', at: '2026-01-01T13:00:00');
      }
      return (200, {'status': 'undone', 'stock': _stock(productId)});
    }
    if (area == 'transactions') {
      final limit = int.parse(r.url.queryParameters['limit'] ?? '100');
      if (limit > 500) return _invalid('limit', 'Input should be less than or equal to 500');
      return (200, transactions.reversed.take(limit).toList());
    }
    if (area == 'users' && r.method == 'GET') return (200, users);

    final b = jsonDecode(r.body) as Map<String, dynamic>;
    if (correct) {
      final delta = b['quantity_delta'] as int;
      if (delta.abs() > 1000) return _invalid('quantity_delta', 'Input should be less than or equal to 1000');
      if ((b['reason'] as String).length < 3) return _invalid('reason', 'String should have at least 3 characters');
      if (delta == 0 && !_recent) return (422, {'detail': 'Korrektur darf nicht 0 sein'});
      if (_applied.contains(b['client_operation_id'])) {
        return (200, {'status': 'already_applied', 'stock': _stock(id!)});
      }
      if (_recent) {
        if (_correct(id!, delta, b['packages'] as List?) case final refused?) return refused;
      } else {
        // Welche Packungen fehlen, übersieht 1.0.3 einfach.
        delta > 0 ? stockUp(id!, delta, null) : _miss(id!, -delta);
      }
      _applied.add(b['client_operation_id'] as String);
      log(id, 'corrected', delta, b['reason'] as String);
      return (200, {'status': 'corrected', 'stock': _stock(id)});
    }
    if (b.containsKey('password') && (b['password'] as String).length < 12) {
      return _invalid('password', 'String should have at least 12 characters');
    }
    if (r.method == 'POST') {
      if (users.any((u) => u['username'] == b['username'])) return (409, {'detail': 'Benutzername existiert bereits'});
      users.add({'id': users.length + 1, 'username': b['username'], 'role': b['role'], 'active': true, //
        'created_at': '2026-01-01T00:00:00'});
      return (201, users.last);
    }
    final user = users.firstWhere((u) => u['id'] == id);
    if (id == 1 && b['active'] == false) return (422, {'detail': 'Der eigene Benutzer kann nicht deaktiviert werden'});
    if (_recent && id == 1 && b['password'] != null) _ended.add(_token(r)!);
    return (200, user..addAll({...b}..remove('password')));
  }

  static int _byDate(Map<String, dynamic> a, Map<String, dynamic> b) =>
      (a['expiration_date'] as String? ?? '9999').compareTo(b['expiration_date'] as String? ?? '9999');
}
