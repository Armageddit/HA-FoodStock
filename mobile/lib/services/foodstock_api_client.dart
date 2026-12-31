import 'package:http/http.dart' as http;
import 'package:foodstockmobile/services/api_config.dart';

class FoodStockApiException implements Exception {
  final int statusCode;
  final String message;
  FoodStockApiException(this.statusCode, this.message);

  @override
  String toString() => 'FoodStockApiException($statusCode): $message';
}

class FoodStockApiClient {
  static final FoodStockApiClient _instance = FoodStockApiClient._internal();
  factory FoodStockApiClient() => _instance;
  FoodStockApiClient._internal();
  String? _accessToken;
  String get baseUrl => ApiConfig.baseUrl;
  String? get accessToken => _accessToken;

  void setAccessToken(String token) => _accessToken = token;
  void clearAccessToken() => _accessToken = null;

  Map<String, String> headersFor() => _headers();

  Map<String, String> _headers() {
    final h = <String, String>{'Content-Type': 'application/json'};
    if (_accessToken != null && _accessToken!.isNotEmpty) {
      h['Authorization'] = 'Bearer $_accessToken';
    }
    return h;
  }

  Future<http.Response> handleErrors(Future<http.Response> Function() call) async {
    try {
      return await call();
    } catch (e) {
      if (e.toString().contains('401')) {
        throw FoodStockApiException(401, 'Nicht autorisiert');
      }
      if (e.toString().contains('4')) {
        throw FoodStockApiException(400, 'Client-Fehler');
      }
      if (e.toString().contains('5')) {
        throw FoodStockApiException(500, 'Server-Fehler');
      }
      throw FoodStockApiException(0, e.toString());
    }
  }

  Future<bool> healthProbe({Duration timeout = const Duration(seconds: 4)}) async {
    try {
      final url = baseUrl.endsWith('/') ? '${baseUrl}health' : '$baseUrl/health';
      final uri = Uri.parse(url);
      final resp = await http.get(uri, headers: _headers()).timeout(timeout);
      return resp.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<http.Response> healthCheck(String baseUrl) async {
    final url = baseUrl.endsWith('/') ? '${baseUrl}health' : '$baseUrl/health';
    final uri = Uri.parse(url);
    return await handleErrors(() => http.get(uri, headers: _headers()));
  }

  Future<http.Response> get(String url) async {
    final path = url.startsWith('/') ? url.substring(1) : url;
    final fullUrl = baseUrl.endsWith('/') ? '${baseUrl}$path' : '$baseUrl/$path';
    final uri = Uri.parse(fullUrl);
    return await handleErrors(() => http.get(uri, headers: _headers()));
  }

  Future<http.Response> post(
    String path, {
    String? body,
    Map<String, String>? additionalHeaders,
  }) async {
    final fullPath = path.startsWith('/') ? path.substring(1) : path;
    final fullUrl = baseUrl.endsWith('/') ? '${baseUrl}$fullPath' : '$baseUrl/$fullPath';
    final uri = Uri.parse(fullUrl);
    final headers = {..._headers(), ...(additionalHeaders ?? {})};
    return await handleErrors(() => http.post(uri, headers: headers, body: body));
  }

  Future<http.Response> authMe() async {
    final path = 'auth/me';
    final fullUrl = baseUrl.endsWith('/') ? '${baseUrl}$path' : '$baseUrl/$path';
    final uri = Uri.parse(fullUrl);
    return await handleErrors(() => http.get(uri, headers: _headers()));
  }

  Future<http.Response> loginToken(String username, String password) async {
    final path = 'auth/token';
    final fullUrl = baseUrl.endsWith('/') ? '${baseUrl}$path' : '$baseUrl/$path';
    final uri = Uri.parse(fullUrl);
    return await handleErrors(() => http.post(
      uri,
      headers: {..._headers(), 'Content-Type': 'application/x-www-form-urlencoded'},
      body: 'username=${Uri.encodeQueryComponent(username)}&password=${Uri.encodeQueryComponent(password)}',
    ));
  }

  Future<http.Response> put(String path, {String? body, Map<String, String>? additionalHeaders}) async {
    final fullPath = path.startsWith('/') ? path.substring(1) : path;
    final fullUrl = baseUrl.endsWith('/') ? '${baseUrl}$fullPath' : '$baseUrl/$fullPath';
    final uri = Uri.parse(fullUrl);
    final headers = {..._headers(), ...(additionalHeaders ?? {})};
    return await handleErrors(() => http.put(uri, headers: headers, body: body));
  }

  Future<http.Response> delete(String path) async {
    final fullPath = path.startsWith('/') ? path.substring(1) : path;
    final fullUrl = baseUrl.endsWith('/') ? '${baseUrl}$fullPath' : '$baseUrl/$fullPath';
    final uri = Uri.parse(fullUrl);
    return await handleErrors(() => http.delete(uri, headers: _headers()));
  }
}
