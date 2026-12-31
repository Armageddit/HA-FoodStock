import 'dart:async';
import 'dart:convert';

import 'package:foodstockmobile/services/foodstock_api_client.dart';
import 'package:foodstockmobile/services/outbox.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Kleines Backend im Speicher, mit den Antwortformaten von FoodStock 1.0.3.
class FakeBackend {
  FakeBackend() {
    FoodStockApiClient()
      ..httpClient = MockClient(_handle)
      ..reachable = true
      ..clearAccessToken();
    Outbox.restart();
  }

  final requests = <http.Request>[];
  final locations = <Map<String, dynamic>>[
    {'id': 1, 'name': 'Keller', 'parent_id': null, 'active': true},
    {'id': 2, 'name': 'Kühlschrank', 'parent_id': null, 'active': true},
  ];
  final products = <Map<String, dynamic>>[];
  final inventory = <Map<String, dynamic>>[];
  final suggestions = <String, String>{};
  final brands = <String, String>{}; // Marke zum Vorschlag

  /// Antwort von Open Food Facts für bekannte Produkte, nach Barcode.
  final publicData = <String, Map<String, dynamic>>{};

  /// Ein Server vor 1.0.3 kennt `/products/{id}/external` nicht.
  bool oldServer = false;
  bool admin = true;
  final _applied = <String>{};

  /// Server nicht erreichbar.
  bool offline = false;

  /// Bucht, die Antwort geht aber verloren. Gilt für die nächste passende Anfrage.
  String? loseAnswerFor;

  /// Die nächste passende Anfrage kommt gar nicht erst an.
  String? failFor;
  int meStatus = 200;

  /// Feste Antwort für einen Pfad, z. B. eine Ablehnung.
  final answers = <String, (int, Object)>{};

  /// Solange gesetzt, bleiben Buchungen beim Server hängen.
  Completer<void>? hold;
  int _writing = 0, maxWriting = 0;

  Map<String, dynamic> addProduct(String barcode, String name, {int? location, String? brand}) {
    final p = {
      'id': products.length + 1, 'barcode': barcode, 'name': name, 'manufacturer': brand, 'category': null, //
      'unit': 'Stück', 'image_path': null, 'default_storage_location_id': location, 'minimum_stock': 0,
      'ideal_stock': null, 'active': true,
    };
    products.add(p);
    return p;
  }

  void stockUp(int productId, int quantity, String? date, {int? location}) => inventory.add({
        'id': inventory.length + 1, 'product_id': productId, //
        'product_name': products.firstWhere((p) => p['id'] == productId)['name'], 'unit': 'Stück', //
        'manufacturer': products.firstWhere((p) => p['id'] == productId)['manufacturer'],
        'quantity': quantity, 'expiration_date': date, 'storage_location_id': location, 'status': 'active',
      });

  int _stock(int id) =>
      inventory.where((i) => i['product_id'] == id).fold(0, (sum, i) => sum + (i['quantity'] as int));

  List<http.Request> sent(String method, String path) =>
      requests.where((r) => r.method == method && r.url.path == path).toList();

  Future<http.Response> _handle(http.Request r) async {
    requests.add(r);
    if (r.method == 'GET') return _respond(r);
    if (++_writing > maxWriting) maxWriting = _writing;
    try {
      await hold?.future;
      return await _respond(r);
    } finally {
      _writing--;
    }
  }

  Future<http.Response> _respond(http.Request r) async {
    if (offline) throw http.ClientException('offline');
    final path = r.url.path;
    if (failFor == path) {
      failFor = null;
      throw http.ClientException('Verbindung weg');
    }
    final result = _answer(r, path);
    if (loseAnswerFor == path) {
      loseAnswerFor = null;
      throw http.ClientException('Antwort verloren');
    }
    return http.Response.bytes(utf8.encode(jsonEncode(result.$2)), result.$1);
  }

  (int, Object) _answer(http.Request r, String path) {
    Map<String, dynamic> body() => jsonDecode(r.body) as Map<String, dynamic>;
    Map<String, dynamic> withStock(Map<String, dynamic> p) => {...p, 'stock': _stock(p['id'] as int)};

    if (path == '/health') return (200, {'status': 'healthy', 'database': 'connected'});
    if (path == '/auth/token') return (200, {'access_token': 'token-1', 'token_type': 'bearer'});
    if (path == '/auth/me') {
      return meStatus == 200
          ? (200, {'id': 1, 'username': 'test', 'role': 'admin', 'active': true, 'created_at': '2026-01-01T00:00:00'})
          : (meStatus, {'detail': 'Fehler'});
    }
    if (answers[path] case final fixed?) return fixed;
    if (meStatus == 401) return (401, {'detail': 'Ungültiges oder abgelaufenes Token'});
    if (path == '/dashboard') {
      return (200, {
        'inventory_units': inventory.length,
        'expiring': {'expired': 0, 'urgent': 0, 'soon': 0, 'upcoming': 0},
        'shopping_items': 0,
      });
    }
    if (path == '/storage-locations') {
      if (r.method == 'POST') {
        locations.add({'id': locations.length + 1, 'name': body()['name'], 'parent_id': null, 'active': true});
        return (201, locations.last);
      }
      return (200, locations);
    }
    if (path == '/shopping-list') return (200, <Object>[]);
    if (path.startsWith('/scan/')) {
      final code = path.substring(6);
      final known = products.where((p) => p['barcode'] == code);
      if (known.isNotEmpty) return (200, {'found': true, 'source': 'local', 'product': withStock(known.first)});
      final name = suggestions[code];
      return (200, {
        'found': false,
        'source': name == null ? null : 'openfoodfacts',
        if (name != null) 'suggestion': {'barcode': code, 'name': name, 'manufacturer': brands[code], 'category': null},
      });
    }
    if (path == '/products') {
      if (r.method == 'GET') return (200, products.map(withStock).toList());
      final b = body();
      if (products.any((p) => p['barcode'] == b['barcode'])) return (409, {'detail': 'Barcode existiert bereits'});
      return (201, withStock(addProduct(b['barcode'] as String, b['name'] as String,
          location: b['default_storage_location_id'] as int?, brand: b['manufacturer'] as String?)));
    }
    if (path == '/inventory') {
      if (r.method == 'GET') {
        final active = inventory.where((i) => (i['quantity'] as int) > 0).toList()..sort(_byDate);
        return (200, active);
      }
      final b = body();
      if (_applied.contains(b['client_operation_id'])) return (201, {'status': 'already_applied'});
      if (!products.any((p) => p['id'] == b['product_id'])) return (404, {'detail': 'Produkt nicht gefunden'});
      _applied.add(b['client_operation_id'] as String);
      stockUp(b['product_id'] as int, b['quantity'] as int, b['expiration_date'] as String?,
          location: b['storage_location_id'] as int?);
      return (201, {'status': 'created'});
    }
    if (path == '/ai/prompt') return (200, {'prompt': 'Erstelle 3 Rezeptvorschläge'});
    final external = RegExp(r'^/products/(\d+)/external$').firstMatch(path);
    if (external != null && !oldServer) {
      final data = publicData[products.firstWhere((p) => p['id'] == int.parse(external[1]!))['barcode']];
      return (200, {'found': data != null, 'source': data == null ? null : 'openfoodfacts', 'suggestion': data});
    }
    final edit = RegExp(r'^/products/(\d+)$').firstMatch(path);
    if (edit != null && r.method == 'PATCH') {
      if (!admin) return (403, {'detail': 'Administratorrechte erforderlich'});
      final p = products.firstWhere((p) => p['id'] == int.parse(edit[1]!)), b = body();
      if (products.any((o) => o != p && b['barcode'] != null && o['barcode'] == b['barcode'])) {
        return (409, {'detail': 'Barcode existiert bereits'});
      }
      return (200, withStock(p..addAll(b)));
    }
    final consume = RegExp(r'^/products/(\d+)/consume$').firstMatch(path);
    if (consume != null) {
      final id = int.parse(consume[1]!), b = body();
      if (!_applied.add(b['client_operation_id'] as String)) return (200, {'status': 'already_applied', 'stock': 0});
      var open = b['quantity'] as int;
      for (final i in inventory.where((i) => i['product_id'] == id).toList()..sort(_byDate)) {
        final take = open < (i['quantity'] as int) ? open : i['quantity'] as int;
        i['quantity'] = (i['quantity'] as int) - take;
        open -= take;
      }
      return (200, {'status': 'consumed', 'stock': _stock(id)});
    }
    return (404, {'detail': 'Not Found'});
  }

  static int _byDate(Map<String, dynamic> a, Map<String, dynamic> b) =>
      (a['expiration_date'] as String? ?? '9999').compareTo(b['expiration_date'] as String? ?? '9999');
}
