import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/models/inventory_entry.dart';
import 'package:foodstockmobile/models/pending_booking.dart';
import 'package:foodstockmobile/services/api_config.dart';
import 'package:foodstockmobile/services/offline_cache.dart';
import 'package:foodstockmobile/services/outbox.dart';
import 'package:foodstockmobile/ui/inventory_list.dart';
import 'package:foodstockmobile/ui/stock_filter.dart';
import 'package:foodstockmobile/ui/widgets/tab_loader.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'fake_backend.dart';

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  final today = DateUtils.dateOnly(DateTime.now());
  DateTime day(int offset) => DateTime(today.year, today.month, today.day + offset);
  String iso(int offset) => day(offset).toIso8601String().substring(0, 10);

  /// Mittags am Tag [offset], so wie das Backend es mit SQLite schickt.
  String stored(int offset) => '${iso(offset)}T12:00:00';

  group('Bedingungen an ein Datum', () {
    List<int> days(DateRule rule) => [for (var i = -40; i <= 40; i++) if (rule.matches(day(i))) i];

    test('zählen die genannten Tage mit und beginnen heute', () {
      final [expired, days3, days7, days30, none] = DateRule.expiry;
      expect((days(expired).first, days(expired).last), (-40, -1));
      expect(days(days3), [0, 1, 2, 3]);
      expect((days(days7).first, days(days7).last, days(days7).length), (0, 7, 8));
      expect((days(days30).first, days(days30).last), (0, 30));
      expect(days(none), isEmpty);
      expect([for (final r in DateRule.expiry) r.matches(null)], [false, false, false, false, true]);

      final [now, week, month, older] = DateRule.added;
      expect(now.matches(DateTime.now()), isTrue);
      expect(days(now).first, 0);
      expect(days(week).first, -7);
      expect(days(month).first, -30);
      expect(days(older).last, -31, reason: 'zusammen mit „Letzte 30 Tage“ bleibt keine Lücke');
      expect([for (final r in DateRule.added) r.matches(null)], [false, false, false, false]);
    });

    test('eigener Zeitraum: beide Tage zählen ganz', () {
      final rule = DateRule.between(day(-2), day(1));
      expect(days(rule), [-2, -1, 0, 1]);
      expect(rule.matches(day(1).add(const Duration(hours: 23, minutes: 59))), isTrue);
      expect(rule.matches(null), isFalse);
      expect(rule.label, '${formatDate(day(-2))} – ${formatDate(day(1))}');
    });
  });

  group('Auswahl und Reihenfolge', () {
    InventoryEntry pack(int id, int product, String name, {int? until, int? place, int? added}) => InventoryEntry(
        id: id, productId: product, productName: name, unit: 'Stück', quantity: 1, status: 'active',
        expirationDate: until == null ? null : day(until), storageLocationId: place,
        addedAt: added == null ? null : stored(added));
    final stock = [
      pack(1, 1, 'Milch', until: 2, place: 1, added: -3),
      pack(2, 2, 'Butter', until: 5, place: 2, added: -1),
      pack(3, 1, 'Milch', until: 9, place: 2, added: -50),
      pack(4, 3, 'Salz', place: 7, added: -2),
      pack(5, 4, 'apfel', until: 6),
    ];
    const places = {1: 'Keller', 2: 'Tür'};
    List<String> result(StockFilter f, [String search = '']) => [
          for (final p in f.apply(stock, places, search))
            '${p.shown.first.productName} ${p.shown.map((e) => e.id).join('+')}/${p.all.length}',
        ];

    test('mehrere Orte gelten als oder, die übrigen Bedingungen als und', () {
      expect(result(const StockFilter()), ['apfel 5/1', 'Butter 2/1', 'Milch 1+3/2', 'Salz 4/1']);
      expect(result(const StockFilter(places: {2})), ['Butter 2/1', 'Milch 3/2']);
      expect(result(const StockFilter(places: {1, 2})), ['Butter 2/1', 'Milch 1+3/2']);
      expect(result(const StockFilter(places: {null})), ['apfel 5/1', 'Salz 4/1'],
          reason: 'auch wenn es den Lagerort nicht mehr gibt');
      expect(result(StockFilter(places: const {1, 2}, expiry: DateRule.expiry[2])), ['Butter 2/1', 'Milch 1/2']);
      expect(result(StockFilter(places: const {1, 2}, expiry: DateRule.expiry[2]), 'mil'), ['Milch 1/2']);
      expect(result(StockFilter(added: DateRule.added[3])), ['Milch 3/2']);
      expect(result(StockFilter(places: const {2}, expiry: DateRule.expiry.last)), isEmpty);
    });

    test('eine Packung mit altem Namen zählt trotzdem zum Produkt', () {
      final renamed = [pack(8, 1, 'Vollmilch', until: 1), ...stock];
      final found = const StockFilter().apply(renamed, places, 'mil').single;
      expect([for (final e in found.shown) e.id], [8, 1, 3]);
      final old = const StockFilter().apply(renamed, places, 'vollmilch').single;
      expect([for (final e in old.shown) e.id], [8]);
      expect(old.all, hasLength(3));
      final now = const StockFilter().apply([pack(9, 1, 'Sahne', until: 1), ...stock], places, 'milch').single;
      expect(now.all.first.id, 9, reason: 'die zuerst ablaufende, auch wenn sie anders heißt');
    });

    test('sortieren, ohne Datum zuletzt', () {
      expect(result(const StockFilter(order: StockOrder.expiry)),
          ['Milch 1+3/2', 'Butter 2/1', 'apfel 5/1', 'Salz 4/1']);
      expect(result(const StockFilter(places: {2}, order: StockOrder.expiry)), ['Butter 2/1', 'Milch 3/2'],
          reason: 'es zählen die gezeigten Packungen');
      expect(result(const StockFilter(order: StockOrder.added)),
          ['Butter 2/1', 'Salz 4/1', 'Milch 1+3/2', 'apfel 5/1']);
    });

    test('ein entfernter Lagerort leert die Liste nicht', () {
      final filter = const StockFilter(places: {7}).known(places);
      expect((filter.count, result(filter).length), (0, 4));
    });
  });

  group('Seite Bestand', () {
    late FakeBackend backend;
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      backend = FakeBackend()
        ..version = '1.0.5'
        ..addProduct('1', 'Milch')
        ..addProduct('2', 'Salz')
        ..stockUp(1, 2, iso(2), location: 1, added: stored(-3))
        ..stockUp(1, 3, iso(60), location: 2, added: stored(-40))
        ..stockUp(2, 1, null, location: 2, added: stored(-1));
    });

    Future<void> show(WidgetTester t, {double scale = 1.15, Size size = const Size(1080, 2094)}) async {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 3;
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await t.pumpWidget(const MaterialApp(home: InventoryListPage(active: true)));
      await t.pumpAndSettle();
    }

    Future<void> tap(WidgetTester t, Finder what) async {
      await t.ensureVisible(what.last);
      await t.pumpAndSettle();
      await t.tap(what.last);
      await t.pumpAndSettle();
    }

    final open = find.byTooltip('Filtern und sortieren');

    testWidgets('nach Ort: nur diese Packungen, und der Filter bleibt sichtbar', (t) async {
      await show(t);
      expect(find.textContaining('5 Stück'), findsOneWidget);
      await tap(t, open);
      expect(find.text('2 Produkte anzeigen'), findsOneWidget);
      await tap(t, find.text('Keller'));
      await tap(t, find.text('1 Produkt anzeigen'));
      expect(find.text('Salz'), findsNothing);
      expect(find.textContaining('2 von 5 Stück'), findsOneWidget);
      await tap(t, find.text('Milch'));
      expect(find.text('Keller, eingelagert am ${formatDate(day(-3))}'), findsOneWidget);
      expect(find.textContaining('Kühlschrank'), findsNothing);

      await tap(t, find.text('Milch')); // zuklappen, sonst liegt das Salz zu weit unten
      await tap(t, find.byTooltip('Filter aufheben'));
      expect(find.text('Salz'), findsOneWidget);
      expect(find.textContaining('von 5'), findsNothing);
    });

    testWidgets('eine gefilterte Packung wird genau so verbraucht', (t) async {
      await show(t);
      await tap(t, open);
      await tap(t, find.text('Vor mehr als 30 Tagen'));
      await tap(t, find.text('1 Produkt anzeigen'));
      await tap(t, find.text('Milch'));
      await tap(t, find.text('1 verbraucht'));
      expect([for (final i in backend.inventory) i['quantity']], [2, 2, 1]);
      expect(find.textContaining('2 von 4 Stück'), findsOneWidget);
    });

    Future<void> only(WidgetTester t, String choice) async {
      await tap(t, open);
      await tap(t, find.text(choice));
      await tap(t, find.textContaining('anzeigen'));
    }

    testWidgets('ein alter Server nähme die ausgeblendete Packung, deshalb fehlt der Knopf', (t) async {
      backend.version = '1.0.3';
      await show(t);
      await only(t, 'Kühlschrank');
      await tap(t, find.text('Milch'));
      expect(find.textContaining('3 von 5 Stück'), findsOneWidget);
      expect(find.text('1 verbraucht'), findsNothing);
      await tap(t, find.byTooltip('Filter aufheben'));
      await only(t, 'Keller');
      expect(find.text('1 verbraucht'), findsOneWidget, reason: 'hier ist es die zuerst ablaufende');
    });

    testWidgets('eine wartende Packung nur verbrauchen, wenn sie wirklich zuerst abläuft', (t) async {
      await OfflineCache.refresh();
      backend.offline = true;
      Future<void> add(int until, int place) => Outbox().book(PendingBooking(
          server: ApiConfig.baseUrl, createdAt: DateTime.now(), addId: const Uuid().v4(), productId: 1, barcode: '1',
          name: 'Milch', quantity: 2, expirationDate: day(until), locationId: place));
      await add(1, 1);
      await add(6, 2); // im Kühlschrank die erste, insgesamt nicht
      await show(t, size: const Size(1500, 2400));
      await only(t, 'Kühlschrank');
      await tap(t, find.text('Milch'));
      expect(find.text('1 verbraucht'), findsOneWidget);
      expect(find.text('wartet noch'), findsOneWidget);
      await tap(t, find.text('1 verbraucht'));
      await tap(t, find.byTooltip('Filter aufheben'));
      await only(t, 'Keller');
      await t.pump(const Duration(seconds: 5));
      expect(find.text('wartet noch'), findsNothing);
      await tap(t, find.text('1 verbraucht').first);
      backend.offline = false;
      await Outbox().flush();
      await t.pumpAndSettle();
      expect([for (final i in backend.inventory) i['quantity']], [2, 2, 1, 1, 2]);
      await t.pump(const Duration(seconds: 5));
    });

    testWidgets('die offene Auswahl bekommt den neuen Bestand mit', (t) async {
      final slow = backend.slowReads['/inventory'] = Completer();
      t.view
        ..physicalSize = const Size(1080, 2094)
        ..devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(const MaterialApp(home: InventoryListPage(active: true)));
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(open);
      await t.pump(const Duration(seconds: 1));
      expect(find.text('0 Produkte anzeigen'), findsOneWidget);
      expect(find.text('Keller'), findsNothing);
      slow.complete();
      await t.pumpAndSettle();
      expect(find.text('2 Produkte anzeigen'), findsOneWidget);
      expect(find.text('Keller'), findsOneWidget);
      expect(find.text('Eingelagert'), findsOneWidget);
    });

    testWidgets('offene Auswahl: verschwindet der gewählte Ort, zeigen Zahl und Liste wieder alles', (t) async {
      await show(t);
      await tap(t, open);
      await tap(t, find.text('Keller'));
      expect(find.text('1 Produkt anzeigen'), findsOneWidget);
      backend.locations.firstWhere((l) => l['name'] == 'Keller')['active'] = false;
      Outbox().changed.value++;
      await t.pumpAndSettle();
      expect(find.text('Keller'), findsNothing);
      await tap(t, find.text('2 Produkte anzeigen'));
      expect(find.text('Salz'), findsOneWidget);
      expect(find.byType(InputChip), findsNothing);
      expect(find.descendant(of: open, matching: find.byType(Text)), findsNothing, reason: 'keine Anzahl am Knopf');
    });

    testWidgets('kein Treffer, zurücksetzen und nach Ablaufdatum sortieren', (t) async {
      await show(t);
      await tap(t, open);
      await tap(t, find.text('Abgelaufen'));
      await tap(t, find.text('Heute'));
      await tap(t, find.text('0 Produkte anzeigen'));
      expect(find.text('Kein Treffer.'), findsOneWidget);
      expect(find.byTooltip('Filter aufheben'), findsNWidgets(2));
      await tap(t, find.text('MHD: Abgelaufen')); // Antippen öffnet die Auswahl
      await tap(t, find.text('Zurücksetzen'));
      await tap(t, find.text('Zuletzt eingelagert'));
      await tap(t, find.text('2 Produkte anzeigen'));
      expect(t.getTopLeft(find.text('Salz')).dy, lessThan(t.getTopLeft(find.text('Milch')).dy));
    });

    testWidgets('eigener Zeitraum', (t) async {
      await show(t, size: const Size(1500, 2094)); // Die Testschrift ist breiter als die echte.
      await tap(t, open);
      await tap(t, find.text('Zeitraum wählen').first);
      expect(find.byType(DateRangePickerDialog), findsOneWidget);
      Navigator.of(t.element(find.byType(DateRangePickerDialog))).pop(DateTimeRange(start: day(1), end: day(3)));
      await t.pumpAndSettle();
      await tap(t, find.text('1 Produkt anzeigen'));
      expect(find.text('MHD: ${formatDate(day(1))} – ${formatDate(day(3))}'), findsOneWidget);
      expect(find.textContaining('2 von 5 Stück'), findsOneWidget);
    });

    testWidgets('ohne Datum vom Server fehlt „Eingelagert“, der Rest geht', (t) async {
      backend.version = '1.0.4';
      for (final i in backend.inventory) {
        i.remove('added_at');
      }
      await show(t);
      await tap(t, open);
      expect(find.text('Eingelagert'), findsNothing);
      expect(find.text('Zuletzt eingelagert'), findsNothing);
      await tap(t, find.text('Ohne MHD'));
      await tap(t, find.text('1 Produkt anzeigen'));
      expect(find.text('Milch'), findsNothing);
    });

    testWidgets('große Schrift auf schmalem Bildschirm läuft nirgends über', (t) async {
      backend.locations.add({'id': 3, 'name': 'Vorratsschrank im Hauswirtschaftsraum oben links', 'parent_id': null, 'active': true});
      await show(t, scale: 2, size: const Size(960, 1700));
      await tap(t, open);
      for (final choice in ['Keller', 'Kühlschrank', 'Vorratsschrank im Hauswirtschaftsraum oben links', 'Nächste 30 Tage', 'Letzte 7 Tage']) {
        await tap(t, find.text(choice));
      }
      await tap(t, find.textContaining('anzeigen'));
      expect(find.byTooltip('Filter aufheben'), findsNWidgets(3));
      expect(find.text('3 Lagerorte'), findsOneWidget);
      final count = t.getRect(find.descendant(of: open, matching: find.text('3')));
      expect(count.right, lessThan(320), reason: 'die Anzahl ist immer zu sehen');
      expect(find.text('Milch'), findsOneWidget);
      // Ohne Verbindung steht noch ein Hinweis darüber, mit Tastatur bleibt trotzdem Platz.
      backend.offline = true;
      t.platformDispatcher.textScaleFactorTestValue = 1.15;
      t.view
        ..physicalSize = const Size(1080, 2220)
        ..viewInsets = const FakeViewPadding(bottom: 900);
      await t.drag(find.byType(ListView), const Offset(0, 300));
      await t.pumpAndSettle();
      expect(t.getSize(find.byType(ListView)).height, greaterThan(60));
    });
  });
}
