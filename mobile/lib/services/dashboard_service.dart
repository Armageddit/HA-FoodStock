import '../models/dashboard_metrics.dart';
import 'foodstock_api_client.dart';
import 'dart:convert';

class DashboardService {
  final FoodStockApiClient _client;
  DashboardService() : _client = FoodStockApiClient();

  Future<DashboardMetrics?> loadMetrics() async {
    final res = await _client.get('/dashboard');
    if (res.statusCode == 200) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      return DashboardMetrics.fromJson(data);
    }
    return null;
  }
}
