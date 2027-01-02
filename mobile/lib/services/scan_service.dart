import '../models/scan_result.dart';
import 'foodstock_api_client.dart';

class ScanService {
  final FoodStockApiClient _api = FoodStockApiClient();

  /// Sucht den Barcode im eigenen Bestand, sonst bei Open Food Facts.
  Future<ScanResult> lookup(String barcode) async {
    final data = await _api.getJson('/scan/${Uri.encodeComponent(barcode)}');
    return ScanResult.fromJson(data as Map<String, dynamic>);
  }
}
