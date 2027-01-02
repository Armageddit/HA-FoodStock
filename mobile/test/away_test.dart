import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/main.dart';
import 'package:foodstockmobile/models/pending_booking.dart';
import 'package:foodstockmobile/services/auth_service.dart';
import 'package:foodstockmobile/services/maintenance_setting.dart';
import 'package:foodstockmobile/services/offline_cache.dart';
import 'package:foodstockmobile/services/outbox.dart';
import 'package:foodstockmobile/ui/widgets/waiting_bookings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_backend.dart';

/// Ohne Verbindung nach Hause: „Start“, Einkaufs- und Ablaufliste aus dem, was das Handy weiß.
void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  late FakeBackend backend;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues(
        {'foodstock_home_url': 'http://zuhause:8002', 'foodstock_access_token': 'alt'});
    AuthService.user.value = null;
    MaintenanceSetting.enabled.value = false;
    backend = FakeBackend()
      ..version = '1.0.8'
      ..addProduct('4006381333931', 'Milch', brand: 'Hof')
      ..addProduct('96385074', 'Reis');
  });

  /// `pumpAndSettle` endet nie: Auf den verborgenen Seiten dreht sich der Ladekreis.
  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> start(WidgetTester t) async {
    t.view
      ..physicalSize = const Size(1080, 3300) // Alle Felder auf einmal, auch mit Hinweisen darüber.
      ..devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(const FoodStockApp());
    await settle(t);
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await settle(t);
    await t.tap(f);
    await settle(t);
  }

  Future<void> back(WidgetTester t) async {
    await t.tap(find.byType(BackButton));
    await settle(t);
  }

  /// Die App wird beendet und ohne Verbindung wieder geöffnet.
  Future<void> restartAway(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    SharedPreferences.resetStatic();
    Outbox.restart();
    backend.offline = true;
    await start(t);
    await tap(t, find.text('Ohne Verbindung weiter'));
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 12));
  }

  Finder field(String label) => find.widgetWithText(ListTile, label);

  /// Die Zahl im Feld [label] auf „Start“.
  String count(WidgetTester t, String label) => t
      .widget<Text>(find.descendant(
          of: field(label), matching: find.byWidgetPredicate((w) => w is Text && int.tryParse(w.data ?? '') != null)))
      .data!;
  List<String> counts(WidgetTester t) =>
      [for (final l in ['Lebensmittel gesamt', 'Abgelaufen', 'Dringend (bis 3 Tage)', 'Bald (4 bis 7 Tage)', 'Einkaufsliste', 'Lagerorte']) count(t, l)];

  final asOf = find.textContaining('Keine Verbindung. Stand von heute');
  CheckboxListTile line(WidgetTester t, String name) => t.widget(find.widgetWithText(CheckboxListTile, name));
  String? below(WidgetTester t, String name) => (line(t, name).subtitle! as Text).data;

  PendingBooking take(int product, int quantity) => PendingBooking(
      server: 'http://zuhause:8002', createdAt: DateTime.now(), takeId: 'weg-$product-$quantity', productId: product, //
      barcode: product == 1 ? '4006381333931' : '96385074', name: 'Artikel', quantity: quantity);

  group('Einkaufsliste', () {
    testWidgets('steht ohne Verbindung da, abhaken bleibt über einen Neustart und kommt dann an', (t) async {
      backend
        ..needs(1, quantity: 2)
        ..needs(2);
      await start(t);
      await restartAway(t);
      expect(count(t, 'Einkaufsliste'), '2');
      await tap(t, find.text('Einkaufsliste'));
      expect(asOf, findsOneWidget);
      expect(below(t, 'Hof Milch'), '2 Stück');

      await tap(t, find.text('Hof Milch'));
      expect((line(t, 'Hof Milch').value, below(t, 'Hof Milch')), (true, '2 Stück, wartet noch'));
      expect((line(t, 'Reis').value, below(t, 'Reis')), (false, '1 Stück'));
      expect(find.text('1 Buchung wartet'), findsOneWidget);
      await back(t);
      expect(count(t, 'Einkaufsliste'), '1', reason: 'wie beim Server zählt nur, was noch fehlt');

      await restartAway(t);
      expect(count(t, 'Einkaufsliste'), '1');
      await tap(t, find.text('Einkaufsliste'));
      expect(line(t, 'Hof Milch').value, isTrue);

      backend
        ..offline = false
        ..requests.clear();
      await Outbox().flush();
      await settle(t);
      expect(backend.sent('PATCH', '/shopping-list/1'), hasLength(1));
      expect((line(t, 'Hof Milch').value, below(t, 'Hof Milch')), (true, '2 Stück'));
      expect(asOf, findsNothing);
      expect(find.textContaining('wartet'), findsNothing);
      await close(t);
    });

    testWidgets('schnell hin und her getippt gilt das letzte', (t) async {
      backend.needs(2);
      await start(t);
      await restartAway(t);
      await tap(t, find.text('Einkaufsliste'));
      for (var i = 0; i < 3; i++) {
        await t.tap(find.text('Reis'));
        await t.pump();
      }
      await settle(t);
      expect(line(t, 'Reis').value, isTrue);
      backend.offline = false;
      await Outbox().flush();
      await settle(t);
      expect(backend.shopping.single['status'], 'purchased');
      await close(t);
    });

    testWidgets('mit Verbindung ist der Haken sofort da und springt nicht zurück', (t) async {
      backend.needs(2);
      await start(t);
      await tap(t, find.text('Einkaufsliste'));
      backend.hold = Completer();
      final list = backend.slowReads['/shopping-list'] = Completer();
      await tap(t, find.text('Reis'));
      expect((line(t, 'Reis').value, below(t, 'Reis')), (true, '1 Stück'), reason: 'wird gerade gesendet');
      backend.hold!.complete();
      await settle(t);
      expect(line(t, 'Reis').value, isTrue, reason: 'die Liste ist noch nicht neu geladen');
      list.complete();
      await settle(t);
      expect(line(t, 'Reis').value, isTrue);
      expect(Outbox().waiting, isEmpty);
      await close(t);
    });

    testWidgets('lehnt der Server ab, steht der Grund da und der Haken ist weg', (t) async {
      backend
        ..needs(2)
        ..answers['/shopping-list/2'] = (422, {'detail': 'Eingabe ungültig'});
      await start(t);
      await tap(t, find.text('Einkaufsliste'));
      await tap(t, find.text('Reis'));
      expect(find.text('Eingabe ungültig'), findsOneWidget);
      expect(line(t, 'Reis').value, isFalse);
      await close(t);
    });

    testWidgets('später abgelehnt ist er in der Warteschlange zu finden und zu verwerfen', (t) async {
      backend.needs(1);
      await start(t);
      await restartAway(t);
      await tap(t, find.text('Einkaufsliste'));
      await tap(t, find.text('Hof Milch'));
      backend
        ..offline = false
        ..answers['/shopping-list/1'] = (422, {'detail': 'Eingabe ungültig'});
      await Outbox().flush();
      await settle(t);
      expect(line(t, 'Hof Milch').value, isFalse, reason: 'beim Server ist er nicht');
      await tap(t, find.text('1 Buchung wartet'));
      expect(find.text('Hof Milch abgehakt'), findsOneWidget);
      expect(find.textContaining('Einkaufsliste, heute'), findsOneWidget);
      expect(find.text('Abgelehnt: Eingabe ungültig'), findsOneWidget);
      await tap(t, find.text('Verwerfen'));
      await tap(t, find.text('Verwerfen').last);
      expect(find.textContaining('Alles gesendet'), findsOneWidget);
      await close(t);
    });

    testWidgets('ein wartender Haken fragt beim Anmelden nicht nach fremden Buchungen', (t) async {
      backend.needs(1);
      await start(t);
      await restartAway(t);
      await tap(t, find.text('Einkaufsliste'));
      await tap(t, find.text('Hof Milch'));
      await t.pumpWidget(const SizedBox());
      backend
        ..offline = false
        ..meStatus = 401;
      await start(t);
      backend.meStatus = 200;
      await t.enterText(find.widgetWithText(TextFormField, 'Benutzername'), 'jemand');
      await t.enterText(find.widgetWithText(TextFormField, 'Passwort'), 'geheim');
      await tap(t, find.widgetWithText(FilledButton, 'Anmelden'));
      expect(find.byType(AlertDialog), findsNothing);
      await settle(t);
      expect(backend.shopping.single['status'], 'purchased');
      await close(t);
    });
  });

  group('„Start“', () {
    void fill() => backend
      ..stockUp(1, 3, FakeBackend.day(-1))
      ..stockUp(1, 2, FakeBackend.day(2))
      ..stockUp(2, 4, FakeBackend.day(7))
      ..stockUp(2, 5, FakeBackend.day(8))
      ..stockUp(2, 1, null)
      ..needs(1)
      ..needs(2, status: 'purchased');

    testWidgets('zeigt ohne Verbindung dieselben Zahlen, mit Stand', (t) async {
      fill();
      await MaintenanceSetting.save(true);
      backend
        ..addTask('Filter', due: -3, every: (4, 'week'))
        ..addTask('Heizung', due: 0)
        ..addTask('Rauchmelder', due: 7, every: (1, 'year'))
        ..addTask('Keller', due: 8)
        ..addTask('Erledigt');
      await start(t);
      final online = counts(t), tasks = count(t, 'Wartung');
      expect(online, ['15', '1', '1', '1', '1', '2']);
      expect(tasks, '2');
      expect(field('Rezeptideen'), findsOneWidget);

      await restartAway(t);
      expect(asOf, findsOneWidget);
      expect(counts(t), online);
      expect(count(t, 'Wartung'), tasks);
      expect(find.text('1 in den nächsten 7 Tagen'), findsOneWidget);
      expect(find.text('Keller, Kühlschrank'), findsOneWidget);
      expect(field('Rezeptideen'), findsNothing, reason: 'den Text dafür schreibt der Server');
      await close(t);
    });

    for (final path in [OfflineCache.inventory, OfflineCache.shopping, OfflineCache.locations, OfflineCache.maintenance]) {
      testWidgets('der Stand ist der älteste Teil, auch bei $path', (t) async {
        fill();
        await MaintenanceSetting.save(true);
        await start(t);
        final old = DateTime(2026, 12, 30, 8, 15), saved = await SharedPreferences.getInstance();
        final data = jsonDecode(saved.getString('cache$path')!) as Map<String, dynamic>;
        await saved.setString('cache$path', jsonEncode({...data, 'time': old.toIso8601String()}));
        await restartAway(t);
        expect(find.text('Keine Verbindung. Stand von ${formatMoment(old)}.'), findsOneWidget);
        await close(t);
      });
    }

    testWidgets('rechnet ein, was noch wartet', (t) async {
      fill();
      await start(t);
      backend.offline = true;
      await Outbox().book(take(1, 3));
      await Outbox().book(take(2, 1));
      await restartAway(t);
      expect(counts(t), ['11', '0', '1', '1', '1', '2']);
      await close(t);
    });

    testWidgets('die Felder öffnen ihre Listen', (t) async {
      fill();
      await start(t);
      await restartAway(t);
      for (final (label, seen) in [
        ('Abgelaufen', 'Hof Milch'),
        ('Einkaufsliste', 'Hof Milch'),
        ('Lagerorte', 'Kühlschrank'),
      ]) {
        await tap(t, find.text(label));
        expect(find.text(seen), findsWidgets, reason: label);
        expect(asOf, findsOneWidget, reason: label);
        await back(t);
      }
      await close(t);
    });

    testWidgets('was auf dem Handy fehlt, steht nicht da, etwa nach dem Update von 0.6.0', (t) async {
      fill();
      await start(t);
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('cache/shopping-list');
      await restartAway(t);
      expect(field('Einkaufsliste'), findsNothing);
      expect(count(t, 'Lebensmittel gesamt'), '15');
      await close(t);
    });

    testWidgets('ist gar nichts gemerkt, steht die Meldung da', (t) async {
      backend.offline = true;
      await start(t);
      await tap(t, find.text('Ohne Verbindung weiter'));
      expect(find.text('Server nicht erreichbar. WLAN oder VPN prüfen.'), findsWidgets);
      expect(field('Abgelaufen'), findsNothing);
      await close(t);
    });
  });

  group('Ablaufliste', () {
    testWidgets('zieht ab, was noch wartet, mit und ohne Verbindung', (t) async {
      backend
        ..stockUp(1, 3, FakeBackend.day(-1))
        ..stockUp(2, 2, FakeBackend.day(-2));
      await start(t);
      backend.offline = true;
      await Outbox().book(take(1, 3));
      await Outbox().book(take(2, 1));
      await restartAway(t);
      await tap(t, find.text('Abgelaufen'));
      expect(find.text('Hof Milch'), findsNothing);
      expect(find.text('Reis'), findsOneWidget);
      expect(find.textContaining('1 Stück'), findsOneWidget);
      await back(t);

      // Die Verbindung ist wieder da, aber eine der Buchungen bleibt hängen.
      backend
        ..offline = false
        ..answers['/products/1/consume'] = (500, {'detail': 'Fehler'});
      await Outbox().flush();
      await settle(t);
      await tap(t, find.text('Abgelaufen'));
      expect(asOf, findsNothing);
      expect(find.text('Hof Milch'), findsNothing);
      expect(find.text('Reis'), findsOneWidget);
      await close(t);
    });

    testWidgets('rechnet mit dem heutigen Datum', (t) async {
      backend.stockUp(1, 1, FakeBackend.day(0));
      await start(t);
      final prefs = await SharedPreferences.getInstance();
      // So, als wäre das vor fünf Tagen gemerkt worden.
      await prefs.setString(
          'cache/inventory', prefs.getString('cache/inventory')!.replaceAll(FakeBackend.day(0), FakeBackend.day(-5)));
      await restartAway(t);
      expect(count(t, 'Abgelaufen'), '1');
      expect(count(t, 'Dringend (bis 3 Tage)'), '0');
      await close(t);
    });
  });
}
