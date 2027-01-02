import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/models/brand.dart';
import 'package:foodstockmobile/models/user.dart';
import 'package:foodstockmobile/models/inventory_entry.dart';
import 'package:foodstockmobile/models/scan_result.dart';
import 'package:foodstockmobile/models/consume_result.dart';
import 'package:foodstockmobile/models/dashboard_metrics.dart';
import 'package:foodstockmobile/models/ai_prompt.dart';

void main() {
  test('Marke steht vor dem Namen, aber nie doppelt', () {
    for (final (name, brand, shown) in [
      ('Cold Tea Apfel', 'Meßmer', 'Meßmer Cold Tea Apfel'),
      ('Meßmer Cold Tea Apfel', 'Meßmer', 'Meßmer Cold Tea Apfel'),
      ('DM Bio Doppelkeks', 'dmBio', 'DM Bio Doppelkeks'),
      ('Jalapeños', 'Ja!', 'Ja! Jalapeños'),
      ('JA! CREAMY CHEESE', 'ja!', 'JA! CREAMY CHEESE'),
      ('Bananen Chips', 'K-Bio Organic, Kaufland', 'K-Bio Organic Bananen Chips'),
      ('Reis', null, 'Reis'),
      ('Reis', ' , ', 'Reis'),
    ]) {
      expect(brandedName(name, brand), shown);
    }
  });

  test('ein überlanger Name hält die App nicht auf', () {
    final long = List.filled(1500, 'Tee').join(' '), letters = List.filled(30000, 'a').join(' ');
    final time = Stopwatch()..start();
    void inTime() => expect(time.elapsed, lessThan(const Duration(seconds: 3)));
    expect(brandedName(long, 'Hof'), startsWith('Hof Tee'));
    inTime(); // Gleich hier, denn das nächste dauerte sonst Stunden.
    expect(brandedName('$long Hof', 'Hof'), startsWith('Tee'), reason: 'die Marke steht ganz hinten');
    expect(brandedName(letters, '${'a' * 15000}b'), endsWith('b $letters'));
    inTime();
  });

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
    test('liest das Format des Backends', () {
      final entry = InventoryEntry.fromJson({
        'id': 1,
        'product_id': 42,
        'product_name': 'Milch',
        'unit': 'Stück',
        'quantity': 3,
        'expiration_date': '2027-05-12',
        'storage_location_id': null,
        'status': 'active',
      });
      expect(entry.productId, 42);
      expect(entry.productName, 'Milch');
      expect(entry.expirationDate, DateTime(2027, 5, 12));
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
    test('ein Vorschlag von Open Food Facts ist so kurz und sauber, wie ihn der Server annimmt', () {
      final found = ScanResult.fromJson({
        'found': false,
        'suggestion': {'name': 'Tee\u0000\n ${'sehr ' * 20000}', 'manufacturer': '${'H' * 254}\u{1F36F}', 'category': 7},
      }).suggestion!;
      expect(found.name, allOf(startsWith('Tee sehr sehr'), hasLength(lessThanOrEqualTo(255))));
      expect((found.manufacturer, found.category), ('H' * 254, null));
    });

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
