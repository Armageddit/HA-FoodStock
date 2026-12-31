import 'dart:convert';
import 'package:http/http.dart' as http;
import 'foodstock_api_client.dart';
import '../models/inventory_entry.dart';

class InventoryService {
  final FoodStockApiClient _client = FoodStockApiClient();
  String? _lastErrorCode;
  String? _lastErrorMessage;

  /// POST /products/{id}/consume — consume a quantity of a product (FIFO).
  Future<Map<String, dynamic>?> consume(int productId, int quantity, String reason) async {
    final res = await _client.post('/products/$productId/consume', body: jsonEncode({'quantity': quantity, 'reason': reason}));
    if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    return null;
  }

  /// GET /inventory?product_id={id}&status=active — fetch active inventory entries for a product.
  Future<List<InventoryEntry>> getInventoryForProduct(int productId) async {
    final res = await _client.get('/inventory?product_id=$productId&status=active');
    if (res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((e) => InventoryEntry.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  /// POST /inventory — create a new inventory entry.
  /// Returns the created entry as a map, or null on failure.
  Future<Map<String, dynamic>?> createInventoryEntry({
    required int productId,
    required int quantity,
    required String expirationDate,   // YYYY-MM-DD
    required int storageLocationId,
    required int addedBy,
  }) async {
    final body = jsonEncode({
      'product_id': productId,
      'quantity': quantity,
      'expiration_date': expirationDate,
      'storage_location_id': storageLocationId,
      'status': 'active',
      'added_by': addedBy,
    });
    final res = await _client.post('/inventory', body: body);
    if (res.statusCode == 200 || res.statusCode == 201) {
      return jsonDecode(res.body) as Map<String, dynamic>;
    }
    _lastErrorCode = res.statusCode.toString();
    _lastErrorMessage = _extractErrorMessage(res);
    return null;
  }

  /// Extract a human-readable error message from an HTTP response.
  String _extractErrorMessage(http.Response res) {
    try {
      final body = res.body;
      if (body.isEmpty) return 'HTTP ${res.statusCode}';
      final json = jsonDecode(body) as Map<String, dynamic>?;
      if (json == null) return 'HTTP ${res.statusCode}: ${body}';
      final msg = json['message'] ?? json['error'] ?? json['detail'];
      if (msg is String && msg.isNotEmpty) return 'HTTP ${res.statusCode}: $msg';
      final errors = json['errors'];
      if (errors is List && errors.isNotEmpty) {
        return 'HTTP ${res.statusCode}: ${errors.first}';
      }
      return 'HTTP ${res.statusCode}: Anfrage fehlgeschlagen';
    } catch (_) {
      return 'HTTP ${res.statusCode}: Unbekannter Fehler';
    }
  }

  /// Get the HTTP status code of the last failed request.
  String getLastErrorCode() {
    if (_lastErrorCode != null && _lastErrorMessage != null) {
      return '$_lastErrorCode ($_lastErrorMessage)';
    }
    if (_lastErrorCode != null) return _lastErrorCode!;
    return 'Unbekannter Fehler';
  }
}
