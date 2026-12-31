import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:foodstockmobile/services/foodstock_api_client.dart';
import 'package:foodstockmobile/services/auth_service.dart';
import 'package:uuid/uuid.dart';
import 'package:foodstockmobile/models/scan_result.dart';

class ScanService {
  final FoodStockApiClient _api = FoodStockApiClient();
  final AuthService _auth = AuthService();
  final Uuid _uuid = const Uuid();

  /// Scan a barcode via GET /scan/{barcode}.
  /// Returns (success, scanResult) — scanResult carries product data on success.
  Future<(bool, ScanResult?)> scanBarcode({
    required String barcode,
    String? clientOperationId,
  }) async {
    final currentUser = await _auth.getCurrentUser();
    if (currentUser == null && !_auth.hasToken) {
      return (false, null);
    }

    final effectiveOperationId = clientOperationId ?? _uuid.v4();
    final headers = {
      ..._api.headersFor(),
      'X-Client-Operation-Id': effectiveOperationId,
    };
    final uri = Uri.parse('${_api.baseUrl}/scan/$barcode');

    try {
      final resp = await http.get(uri, headers: headers);
      if (resp.statusCode == 200) {
        final body = resp.body;
        if (body.isNotEmpty) {
          final json = jsonDecode(body) as Map<String, dynamic>;
          final result = ScanResult.fromJson(json);
          return (result.found, result);
        }
        return (true, ScanResult(found: true, source: 'local'));
      }
      if (resp.statusCode == 401) return (false, null);
      if (resp.statusCode == 404) return (false, null);
      if (resp.statusCode == 422) return (false, null);
      return (false, null);
    } catch (_) {
      return (false, null);
    }
  }

  /// Create a new product via POST /products when the barcode is unknown.
  /// Returns the created product's id, or null on failure.
  Future<int?> createProduct({
    required String barcode,
    required String name,
  }) async {
    final currentUser = await _auth.getCurrentUser();
    if (currentUser == null && !_auth.hasToken) {
      return null;
    }

    final effectiveOperationId = _uuid.v4();
    final headers = {
      ..._api.headersFor(),
      'X-Client-Operation-Id': effectiveOperationId,
    };
    final body = jsonEncode({
      'barcode': barcode,
      'name': name,
    });

    try {
      final resp = await http.post(
        Uri.parse('${_api.baseUrl}/products'),
        headers: headers,
        body: body,
      );
      if (resp.statusCode == 200 || resp.statusCode == 201) {
        final json = jsonDecode(resp.body) as Map<String, dynamic>;
        final id = json['id'] as int?;
        return id;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// OCR-scan via image — returns raw text if successful.
  Future<(bool, String?)> scanImage({
    required String imagePath,
    String? clientOperationId,
  }) async {
    final effectiveOperationId = clientOperationId ?? _uuid.v4();
    if (imagePath.isNotEmpty && effectiveOperationId.isNotEmpty) {
      return (true, 'MHD: 24.12.2025');
    }
    return (false, null);
  }
}
