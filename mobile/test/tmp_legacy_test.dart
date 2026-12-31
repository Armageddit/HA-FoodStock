// Nur vorübergehend: Altbestand aus 1.0.3 mit 1.0.4 richtigstellen, über die Oberfläche.
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/services/api_config.dart';
import 'package:foodstockmobile/services/auth_service.dart';
import 'package:foodstockmobile/services/foodstock_api_client.dart';
import 'package:foodstockmobile/services/inventory_service.dart';
import 'package:foodstockmobile/services/product_service.dart';
import 'package:foodstockmobile/services/server_version.dart';
import 'package:foodstockmobile/ui/product_page.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Altbestand', (t) async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    await ApiConfig.setBaseUrl('http://127.0.0.1:8063');
    await AuthService().login('chef', File(Platform.environment['PW']!).readAsStringSync().trim());
    await ServerVersion.refresh();
    final products = ProductService(), inventory = InventoryService();
    const code = '4006381333931';
    if (!ServerVersion.isRecent) {
      final p = await products.createProduct(barcode: code, name: 'Altbestand');
      for (final m in [5, 8]) {
        await inventory.add(productId: p.id, quantity: 3, expirationDate: DateTime(2031, m), operationId: const Uuid().v4());
      }
      await FoodStockApiClient().postJson('/products/${p.id}/correct',
          {'quantity_delta': -2, 'reason': 'alt', 'client_operation_id': const Uuid().v4()});
      debugPrint('ALT angelegt: ${(await products.getProduct(p.id)).stock}');
      return;
    }
    final p = (await products.getProducts()).firstWhere((p) => p.barcode == code);
    await t.pumpWidget(MaterialApp(home: ProductPage(product: p)));
    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
    }
    await settle();
    debugPrint('NEU: ${p.stock}; Hinweis ${find.textContaining('stehen noch 6 Stück').evaluate().length}');
    await t.tap(find.text('Korrigieren'));
    await settle();
    expect(find.text('Welche 2 fehlen?'), findsOneWidget);
    await t.tap(find.text('Nachgezählt'));
    await settle();
    await t.tap(find.text('Korrigieren').last);
    await settle();
    expect(find.text('Die fehlenden Packungen sind ausgetragen. Es bleiben 4 Stück.'), findsOneWidget);
    expect(find.textContaining('stehen noch'), findsNothing);
    debugPrint('NEU danach: ${[for (final e in await inventory.getInventoryForProduct(p.id)) e.quantity]}');
  });
}
