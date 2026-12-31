import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/models/user.dart';
import 'package:foodstockmobile/models/inventory_entry.dart';
import 'package:foodstockmobile/models/scan_result.dart';
import 'package:foodstockmobile/models/consume_result.dart';
import 'package:foodstockmobile/models/dashboard_metrics.dart';
import 'package:foodstockmobile/models/ai_prompt.dart';

void main() {
  group('User model', () {
    test('fromJson with full data', () {
      final json = {
        'id': 1,
        'username': 'testuser',
        'role': 'admin',
        'active': true,
        'created_at': '2024-01-15T10:00:00',
      };
      final user = User.fromJson(json);
      expect(user.id, 1);
      expect(user.username, 'testuser');
      expect(user.role, 'admin');
      expect(user.active, true);
    });

    test('fromJson with user role', () {
      final json = {
        'id': 2,
        'username': 'normaluser',
        'role': 'user',
        'active': true,
        'created_at': '2024-01-15T10:00:00',
      };
      final user = User.fromJson(json);
      expect(user.role, 'user');
      expect(user.active, true);
    });
  });

  group('InventoryEntry', () {
    test('all status values accepted', () {
      const statuses = ['active', 'consumed', 'missing', 'deleted'];
      for (final s in statuses) {
        final entry = InventoryEntry(
          id: 1,
          productId: 42,
          quantity: 3,
          status: s,
          addedBy: 1,
          addedAt: '2024-01-01',
        );
        expect(entry.status, s);
      }
    });
  });

  group('DashboardMetrics', () {
    test('fromJson', () {
      final json = {
        'inventory_units': 42,
        'expiring': {'expired': 0, 'urgent': 2, 'soon': 3, 'upcoming': 8},
        'shopping_items': 5,
      };
      final metrics = DashboardMetrics.fromJson(json);
      expect(metrics.inventoryUnits, 42);
      expect(metrics.expiring.urgent, 2);
      expect(metrics.shoppingItems, 5);
    });
  });

  group('ScanResult', () {
    test('local product found', () {
      final result = ScanResult(
        found: true,
        source: 'local',
        product: ProductSuggestion(id: 1, name: 'Milch'),
      );
      expect(result.found, true);
      expect(result.source, 'local');
    });

    test('openfoodfacts suggestion', () {
      final result = ScanResult(
        found: false,
        source: 'openfoodfacts',
        suggestion: ProductSuggestion(barcode: '123', name: 'Apfel'),
      );
      expect(result.found, false);
      expect(result.source, 'openfoodfacts');
    });
  });

  group('ConsumeResult', () {
    test('fromJson consumed', () {
      final res = ConsumeResult.fromJson({'status': 'consumed', 'stock': 5});
      expect(res.status, 'consumed');
      expect(res.stock, 5);
    });

    test('fromJson already_applied', () {
      final res = ConsumeResult.fromJson({'status': 'already_applied', 'stock': 3});
      expect(res.status, 'already_applied');
    });
  });

  group('CorrectResult', () {
    test('fromJson corrected', () {
      final res = CorrectResult.fromJson({'status': 'corrected', 'stock': 10});
      expect(res.status, 'corrected');
    });
  });

  group('AiPrompt', () {
    test('fromJson', () {
      final res = AiPrompt.fromJson({'prompt': 'Erstelle 3 Rezepte...'});
      expect(res.prompt, 'Erstelle 3 Rezepte...');
    });
  });
}
