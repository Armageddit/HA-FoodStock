import '../models/dashboard_metrics.dart';
import 'foodstock_api_client.dart';

class DashboardService {
  final FoodStockApiClient _api = FoodStockApiClient();

  Future<DashboardMetrics> loadMetrics() async =>
      DashboardMetrics.fromJson(await _api.getJson('/dashboard') as Map<String, dynamic>);
}
