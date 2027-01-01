import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/core/app_theme.dart';
import 'package:foodstockmobile/main.dart';
import 'package:foodstockmobile/models/dashboard_metrics.dart';
import 'package:foodstockmobile/models/maintenance_task.dart';
import 'package:foodstockmobile/services/auth_service.dart';
import 'package:foodstockmobile/services/foodstock_api_client.dart';
import 'package:foodstockmobile/services/inventory_service.dart' show isoDate;
import 'package:foodstockmobile/services/maintenance_service.dart';
import 'package:foodstockmobile/services/maintenance_setting.dart';
import 'package:foodstockmobile/services/offline_cache.dart';
import 'package:foodstockmobile/services/outbox.dart';
import 'package:foodstockmobile/ui/maintenance_form_page.dart';
import 'package:foodstockmobile/ui/maintenance_page.dart';
import 'package:foodstockmobile/ui/maintenance_task_page.dart';
import 'package:foodstockmobile/ui/widgets/completes_tasks.dart';
import 'package:foodstockmobile/ui/widgets/tab_loader.dart' show daysUntil, formatDate;
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_backend.dart';

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  const day = FakeBackend.day, filter = 'Wasserfilter wechseln';
  late FakeBackend backend;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    backend = FakeBackend()..version = '1.0.6';
    FoodStockApiClient().setAccessToken('angemeldet');
    AuthService.user.value = null;
    MaintenanceSetting.enabled.value = false;
  });

  /// „29.01.2027“ für heute plus [days] Tage.
  String shown(int days) => formatDate(DateTime.parse(day(days)));
  Map<String, dynamic> body(String method, String path) =>
      jsonDecode(backend.sent(method, path).last.body) as Map<String, dynamic>;
  List<String> operations(int task) => [
        for (final r in backend.sent('POST', '/maintenance/$task/done'))
          (jsonDecode(r.body) as Map<String, dynamic>)['client_operation_id'] as String,
      ];

  Future<void> show(WidgetTester t, Widget page, {double width = 360, double font = 1.15}) async {
    t.view
      ..physicalSize = Size(width * 3, 2094)
      ..devicePixelRatio = 3;
    t.platformDispatcher.textScaleFactorTestValue = font;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await AuthService().loadUser();
    await t.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      locale: const Locale('de'),
      supportedLocales: const [Locale('de')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: page,
    ));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder what) async {
    await t.ensureVisible(what);
    await t.pumpAndSettle();
    await t.tap(what);
    await t.pumpAndSettle();
  }

  /// Wartet, bis das Feld mit der Schreibmarke in Ruhe ist. Es rückt sich selbst ins Bild.
  Future<void> enter(WidgetTester t, Finder where, String text) async {
    await t.enterText(where, text);
    await t.pumpAndSettle();
  }

  /// Gibt [date] in die offene Datumswahl ein.
  Future<void> enterDate(WidgetTester t, String date) async {
    await tap(t, find.descendant(of: find.byType(DatePickerDialog), matching: find.byIcon(Icons.edit_outlined)));
    await t.enterText(find.descendant(of: find.byType(DatePickerDialog), matching: find.byType(TextField)), date);
    await tap(t, find.text('OK'));
  }

  Finder entry(String name) => find.ancestor(of: find.text(name), matching: find.byType(Column)).first;
  Finder doneButton(String name, [String label = 'Erledigt']) =>
      find.descendant(of: entry(name), matching: find.widgetWithText(FilledButton, label));
  bool enabled(WidgetTester t, Finder button) => t.widget<ButtonStyleButton>(button).onPressed != null;

  group('Abstände', () {
    test('heißen, wie man es sagt', () {
      expect([
        for (final (count, unit) in [
          (1, IntervalUnit.day), (1, IntervalUnit.week), (1, IntervalUnit.month), (1, IntervalUnit.year), //
          (4, IntervalUnit.week), (10, IntervalUnit.year),
        ])
          MaintenanceInterval(count, unit).text,
      ], ['jeden Tag', 'jede Woche', 'jeden Monat', 'jedes Jahr', 'alle 4 Wochen', 'alle 10 Jahre']);
    });

    for (final (from, count, unit, next) in [
      ('2027-01-01', 4, IntervalUnit.week, '2027-01-29'),
      ('2027-03-01', 30, IntervalUnit.day, '2027-03-31'), // über die Zeitumstellung
      ('2027-01-31', 1, IntervalUnit.month, '2027-02-28'),
      ('2028-01-31', 1, IntervalUnit.month, '2028-02-29'),
      ('2026-12-31', 2, IntervalUnit.month, '2027-02-28'),
      ('2026-11-15', 1, IntervalUnit.month, '2026-12-15'),
      ('2026-12-15', 12, IntervalUnit.month, '2027-12-15'),
      ('2028-02-29', 1, IntervalUnit.year, '2029-02-28'),
      ('2028-02-29', 4, IntervalUnit.year, '2032-02-29'),
    ]) {
      test('$from plus $count ${unit.many} ist $next', () {
        expect(MaintenanceInterval(count, unit).after(DateTime.parse(from)), DateTime.parse(next));
      });
    }

    test('Fälligkeit in Worten', () {
      expect([for (final d in [-3, -2, -1, 0, 1, 2, 300]) dueText(DateTime.parse(day(d)))], [
        'seit 3 Tagen fällig', 'seit 2 Tagen fällig', 'seit gestern fällig', //
        'heute fällig', 'morgen', 'in 2 Tagen', 'in 300 Tagen',
      ]);
    });
  });

  test('liest, was im Vertrag steht, und einen Server ohne Wartung', () {
    final task = MaintenanceTask.fromJson(jsonDecode('''
      {"id": 3, "name": "$filter", "note": null, "interval_count": 4, "interval_unit": "week",
       "due_date": "2027-01-29", "last_done_on": "2027-01-01", "last_done_by": "arma", "active": true}''')
        as Map<String, dynamic>);
    expect((task.id, task.name, task.note, task.interval?.text, task.dueDate, task.lastDoneOn, task.lastDoneBy),
        (3, filter, null, 'alle 4 Wochen', DateTime(2027, 1, 29), DateTime(2027, 1, 1), 'arma'));
    final entry = MaintenanceEntry.fromJson(jsonDecode('''
      {"id": 7, "done_on": "2027-01-01", "username": "arma", "recorded_at": "2027-01-01T22:00:00Z",
       "undone": false, "can_undo": true}''') as Map<String, dynamic>);
    expect((entry.id, entry.doneOn, entry.recordedAt.toUtc(), entry.undone, entry.canUndo),
        (7, DateTime(2027, 1, 1), DateTime.utc(2027, 1, 1, 22), false, true));

    final old = {
      'inventory_units': 1,
      'expiring': {'expired': 0, 'urgent': 0, 'soon': 0, 'upcoming': 0},
      'shopping_items': 0,
    };
    expect(DashboardMetrics.fromJson(old).maintenance, isNull);
    final counts = DashboardMetrics.fromJson({...old, 'maintenance': {'due': 1, 'soon': 2}}).maintenance!;
    expect((counts.due, counts.soon), (1, 2));
  });

  group('in der App', () {
    setUp(() => FlutterSecureStorage.setMockInitialValues(
        {'foodstock_home_url': 'http://zuhause:8002', 'foodstock_access_token': 'alt'}));

    /// `pumpAndSettle` endet nie: Auf den verborgenen Seiten dreht sich der Ladekreis.
    Future<void> settle(WidgetTester t) async {
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> start(WidgetTester t) async {
      t.view
        ..physicalSize = const Size(1080, 2094)
        ..devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(const FoodStockApp());
      await settle(t);
    }

    Future<void> press(WidgetTester t, Finder f) async {
      await t.ensureVisible(f);
      await settle(t);
      await t.tap(f);
      await settle(t);
    }

    final field = find.widgetWithText(ListTile, 'Wartung');
    final toggle = find.widgetWithText(SwitchListTile, 'Wartungsaufgaben');
    Future<void> tab(WidgetTester t, String label) =>
        press(t, find.descendant(of: find.byType(NavigationBar), matching: find.text(label)));
    bool inField(String text) => find.descendant(of: field, matching: find.text(text)).evaluate().isNotEmpty;

    testWidgets('ist zuerst aus, und der Schalter in den Optionen wirkt sofort', (t) async {
      backend
        ..addTask(filter, due: -3, every: (4, 'week'))
        ..addTask('Heizung', due: 0)
        ..addTask('Rauchmelder', due: 7, every: (1, 'year'));
      await start(t);
      expect(find.textContaining('Wartung'), findsNothing);
      expect(backend.sent('GET', '/maintenance'), isEmpty);

      await tab(t, 'Optionen');
      expect(t.widget<SwitchListTile>(toggle).value, isFalse);
      await press(t, toggle);
      expect(t.widget<SwitchListTile>(toggle).value, isTrue);
      // Auch wenn der Server gerade langsam ist.
      final answer = backend.slowReads['/dashboard'] = Completer<void>();
      await tab(t, 'Start');
      expect(inField('2'), isTrue);
      expect(inField('1 in den nächsten 7 Tagen'), isTrue);

      await tab(t, 'Optionen');
      await press(t, toggle);
      await tab(t, 'Start');
      expect(find.textContaining('Wartung'), findsNothing);
      answer.complete();
      await settle(t);
      expect(find.textContaining('Wartung'), findsNothing);
    });

    testWidgets('bleibt nach einem Neustart eingeschaltet', (t) async {
      await MaintenanceSetting.save(true);
      MaintenanceSetting.enabled.value = false; // wie neu gestartet
      await start(t);
      expect(inField('0'), isTrue);
      await tab(t, 'Optionen');
      expect(t.widget<SwitchListTile>(toggle).value, isTrue);
    });

    testWidgets('ein Server vor 1.0.6 kann es nicht, auch wenn es eingeschaltet war', (t) async {
      backend.version = '1.0.5';
      await MaintenanceSetting.save(true);
      await start(t);
      expect(field, findsNothing);
      await tab(t, 'Optionen');
      expect(find.text('Dafür braucht der Server FoodStock 1.0.6 oder neuer.'), findsOneWidget);
      final tile = t.widget<SwitchListTile>(toggle);
      expect((tile.value, tile.onChanged), (false, null));
      expect(backend.sent('GET', '/maintenance'), isEmpty);

      backend.version = '1.0.6-test1';
      await tab(t, 'Start');
      await tab(t, 'Optionen');
      expect(t.widget<SwitchListTile>(toggle).value, isTrue, reason: 'nach dem Update wieder da');
    });

    testWidgets('ohne Verbindung gestartet, sind die gemerkten Aufgaben erreichbar', (t) async {
      backend.addTask(filter, due: 2, every: (4, 'week'));
      await MaintenanceSetting.save(true);
      await start(t);
      await t.pumpWidget(const SizedBox());
      backend.offline = true;
      await start(t);
      await press(t, find.text('Ohne Verbindung weiter'));
      expect(field, findsNothing);
      await press(t, find.widgetWithText(TextButton, 'Wartung'));
      expect(find.text(filter), findsOneWidget);
      await t.tap(find.byType(BackButton));
      await settle(t);
      await MaintenanceSetting.save(false);
      await settle(t);
      expect(find.text('Wartung'), findsNothing);
      await t.pump(const Duration(seconds: 10));
    });

    testWidgets('von „Start“ aus erledigen, und die Zahl stimmt danach', (t) async {
      backend.addTask(filter, due: -1, every: (4, 'week'));
      await MaintenanceSetting.save(true);
      await start(t);
      expect(inField('1'), isTrue);
      await press(t, field);
      await press(t, doneButton(filter));
      expect(find.text('„$filter“ erledigt. Nächstes Mal am ${shown(28)}.'), findsOneWidget);
      await t.tap(find.byType(BackButton));
      await settle(t);
      expect(inField('0'), isTrue);
      // Die Meldung ist auf „Start“ noch zu sehen.
      await t.tap(find.text('Rückgängig'));
      await settle(t);
      expect(find.text('„$filter“ ist wieder offen, Termin ${shown(-1)}.'), findsOneWidget);
      expect(inField('1'), isTrue);
      expect(backend.tasks.single['due_date'], day(-1));
      await t.pump(const Duration(seconds: 10));
    });
  });

  group('Liste', () {
    testWidgets('gruppiert nach Fälligkeit und nennt Termin und Abstand', (t) async {
      backend
        ..addTask('Später', due: 8, every: (1, 'month'))
        ..addTask('Fertig', due: null, doneOn: -2, by: 'oma')
        ..addTask('Heute', due: 0)
        ..addTask('Morgen', due: 1, every: (2, 'week'))
        ..addTask('Woche', due: 7)
        ..addTask('Überfällig', due: -3, every: (1, 'year'));
      await show(t, const MaintenancePage(), width: 400);
      final texts = <String>[];
      for (var i = 0; i < 4; i++) {
        for (final w in t.widgetList<Text>(find.descendant(of: find.byType(ListView), matching: find.byType(Text)))) {
          final text = w.data ?? w.textSpan!.toPlainText();
          if (text != 'Erledigt' && !texts.contains(text)) texts.add(text);
        }
        await t.drag(find.byType(ListView), const Offset(0, -250));
        await t.pumpAndSettle();
      }
      expect(texts, [
        'Fällig', 'Überfällig', '${shown(-3)}, seit 3 Tagen fällig\njedes Jahr', //
        'Heute', '${shown(0)}, heute fällig',
        'Demnächst', 'Morgen', '${shown(1)}, morgen\nalle 2 Wochen', 'Woche', '${shown(7)}, in 7 Tagen', //
        'Später', '${shown(8)}, in 8 Tagen\njeden Monat',
        'Fertig', '${shown(-2)} von oma', //
      ]);
      expect(find.text('Erledigt'), findsWidgets);
      expect(doneButton('Fertig'), findsNothing);
    });

    testWidgets('ein Tipp genügt, ein zweiter zählt nicht', (t) async {
      backend.addTask(filter, due: 0, every: (4, 'week'));
      await show(t, const MaintenancePage());
      final answer = backend.hold = Completer<void>();
      await t.tap(doneButton(filter));
      await t.tap(doneButton(filter), warnIfMissed: false);
      await t.pump();
      expect(enabled(t, doneButton(filter)), isFalse);
      // Die Antwort ist da, aber die Liste zeigt noch den alten Termin.
      final list = backend.slowReads['/maintenance'] = Completer<void>();
      answer.complete();
      await t.pumpAndSettle();
      expect(find.textContaining('heute fällig'), findsOneWidget);
      expect(enabled(t, doneButton(filter)), isFalse);
      await t.tap(doneButton(filter), warnIfMissed: false);
      list.complete();
      await t.pumpAndSettle();
      expect(operations(1), hasLength(1));
      expect(body('POST', '/maintenance/1/done').containsKey('done_on'), isFalse, reason: 'heute nach der Uhr des Servers');
      expect(find.textContaining('${shown(28)}, in 28 Tagen'), findsOneWidget);
      expect(enabled(t, doneButton(filter, 'Heute erledigt')), isFalse);

      await tap(t, find.text('Rückgängig'));
      expect(find.textContaining('heute fällig'), findsOneWidget);
      expect(backend.done.single['undone'], isTrue);
      await tap(t, doneButton(filter));
      expect(operations(1).toSet(), hasLength(2));
      expect(backend.done.last['undone'], isFalse);
    });

    testWidgets('die Meldung verschwindet von selbst', (t) async {
      backend.addTask('Feuerlöscher prüfen', due: 0);
      await show(t, const MaintenancePage());
      await tap(t, doneButton('Feuerlöscher prüfen'));
      expect(find.text('„Feuerlöscher prüfen“ erledigt.'), findsOneWidget);
      await t.pump(const Duration(seconds: 9));
      await t.pumpAndSettle();
      expect(find.text('Rückgängig'), findsNothing);
    });

    testWidgets('kommt die Anfrage nicht an, gilt beim nächsten Versuch dieselbe Vorgangsnummer', (t) async {
      backend.addTask(filter, due: 0, every: (4, 'week'));
      await show(t, const MaintenancePage());
      backend.failFor = '/maintenance/1/done';
      await tap(t, doneButton(filter));
      expect(find.textContaining('Bitte mit Verbindung noch einmal versuchen, doppelt zählt es nicht.'), findsOneWidget);
      expect(Outbox().waiting, isEmpty);
      await tap(t, doneButton(filter));
      expect(operations(1), hasLength(2));
      expect(operations(1).toSet(), hasLength(1));
      expect(backend.done, hasLength(1));
    });

    testWidgets('geht nur die Antwort verloren, wird auch beim zweiten Versuch einmal eingetragen', (t) async {
      backend.addTask(filter, due: 0, every: (4, 'week'));
      await show(t, const MaintenancePage());
      backend
        ..loseAnswerFor = '/maintenance/1/done'
        ..answers['/maintenance'] = (500, {'detail': 'Interner Fehler'});
      await tap(t, doneButton(filter));
      expect(find.text('Nicht aktuell: Interner Fehler'), findsOneWidget);
      backend.answers.clear();
      await tap(t, doneButton(filter));
      expect(operations(1).toSet(), hasLength(1));
      expect(backend.done, hasLength(1));
      expect(find.text('„$filter“ erledigt. Nächstes Mal am ${shown(28)}.'), findsOneWidget);
    });

    testWidgets('eine Ablehnung wird gemeldet und die Liste neu geladen', (t) async {
      backend.addTask('Feuerlöscher prüfen', due: 0);
      await show(t, const MaintenancePage());
      backend.tasks.single['due_date'] = null; // Jemand anderes war schneller.
      await tap(t, doneButton('Feuerlöscher prüfen'));
      expect(find.text('Diese Aufgabe ist schon erledigt'), findsOneWidget);
      expect(doneButton('Feuerlöscher prüfen'), findsNothing);
    });

    testWidgets('scheitert nach dem Erledigen das Neuladen, steht trotzdem der neue Termin da', (t) async {
      backend
        ..addTask(filter, due: 0, every: (4, 'week'))
        ..addTask('Rauchmelder', due: 5);
      await show(t, const MaintenancePage());
      final hold = backend.hold = Completer<void>();
      await t.tap(doneButton(filter));
      await t.pump();
      final slow = backend.slowReads['/maintenance'] = Completer<void>();
      hold.complete();
      await t.pumpAndSettle();
      backend.offline = true;
      slow.complete();
      await t.pumpAndSettle();
      expect(find.textContaining('Keine Verbindung. Stand von heute'), findsOneWidget);
      expect(find.textContaining(shown(28)), findsWidgets);
      expect(enabled(t, doneButton(filter, 'Heute erledigt')), isFalse);
      // Auch die Reihenfolge stimmt, sonst stünde „Später“ vor „Demnächst“.
      expect(t.getTopLeft(find.text('Demnächst')).dy, lessThan(t.getTopLeft(find.text('Später')).dy));
    });

    testWidgets('ohne Verbindung steht der letzte Stand da', (t) async {
      backend.addTask(filter, due: 0, every: (4, 'week'));
      await show(t, const MaintenancePage());
      await t.pumpWidget(const SizedBox());
      backend.offline = true;
      await t.pumpWidget(const MaterialApp(home: MaintenancePage()));
      await t.pumpAndSettle();
      expect(find.textContaining('Keine Verbindung. Stand von heute'), findsOneWidget);
      await tap(t, doneButton(filter));
      expect(find.textContaining('Bitte mit Verbindung noch einmal versuchen'), findsOneWidget);
      expect(enabled(t, doneButton(filter)), isTrue);
      await tap(t, find.text(filter));
      expect(find.text('Ohne Verbindung nicht zu sehen.'), findsOneWidget);
      expect(find.text('alle 4 Wochen'), findsOneWidget);
    });

    testWidgets('leer: erklärt, wozu es gut ist, und wer anlegen kann', (t) async {
      await show(t, const MaintenancePage());
      expect(find.textContaining('„Wasserfilter wechseln, alle 4 Wochen“'), findsOneWidget);
      expect(find.textContaining('nur Administratoren'), findsNothing);
      expect(find.text('Neue Aufgabe'), findsOneWidget);
      backend.admin = false;
      await show(t, const MaintenancePage(key: ValueKey('Benutzer')));
      expect(find.textContaining('Anlegen können sie nur Administratoren.'), findsOneWidget);
      expect(find.text('Neue Aufgabe'), findsNothing);
    });
  });

  group('Aufgabe', () {
    testWidgets('zeigt Hinweis, Abstand und Verlauf, und der letzte Eintrag geht zurück', (t) async {
      backend
        ..addTask(filter, due: -28, every: (4, 'week'), note: 'Typ XY, liegt im Keller', doneOn: -28, by: 'oma')
        ..tasks.single['due_date'] = day(0);
      await show(t, const MaintenancePage());
      await tap(t, find.text(filter));
      for (final text in [
        'Typ XY, liegt im Keller', 'alle 4 Wochen', '${shown(0)}, heute fällig', //
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.text('${shown(-28)} von oma'), findsNWidgets(2), reason: 'letztes Mal und Verlauf');
      await tap(t, find.widgetWithText(FilledButton, 'Erledigt'));
      expect(find.text('${shown(0)} von test'), findsNWidgets(2));
      expect(enabled(t, find.widgetWithText(FilledButton, 'Heute erledigt')), isFalse);
      expect(enabled(t, find.widgetWithText(OutlinedButton, 'An einem anderen Tag erledigt')), isFalse);

      await t.pump(const Duration(seconds: 9)); // Die Meldung verdeckt sonst den Verlauf.
      await t.pumpAndSettle();
      final undo = find.widgetWithText(TextButton, 'Rückgängig');
      await tap(t, find.descendant(of: find.byType(SingleChildScrollView), matching: undo));
      expect(find.text('Eintrag vom ${shown(0)} zurücknehmen?'), findsOneWidget);
      await tap(t, find.text('Abbrechen'));
      expect(backend.done.last['undone'], isFalse);
      await tap(t, find.descendant(of: find.byType(SingleChildScrollView), matching: undo));
      await tap(t, find.text('Zurücknehmen'));
      expect(find.text('„$filter“ ist wieder offen, Termin ${shown(0)}.'), findsOneWidget);
      expect(find.text('Rückgängig gemacht'), findsOneWidget);
      expect(backend.tasks.single['due_date'], day(0));
    });

    testWidgets('an einem anderen Tag erledigt, aber nicht in der Zukunft', (t) async {
      backend.addTask(filter, due: 0, every: (1, 'week'), doneOn: -7);
      backend.tasks.single['due_date'] = day(0);
      await show(t, const MaintenanceTaskPage(1));
      await tap(t, find.text('An einem anderen Tag erledigt'));
      for (final days in [1, -7]) {
        await enterDate(t, shown(days));
        expect(find.byType(DatePickerDialog), findsOneWidget, reason: 'heute $days geht nicht');
        await tap(t, find.byIcon(Icons.calendar_today));
      }
      await enterDate(t, shown(-2));
      expect(body('POST', '/maintenance/1/done')['done_on'], day(-2));
      expect(find.text('„$filter“ erledigt. Nächstes Mal am ${shown(5)}.'), findsOneWidget);
      expect(find.textContaining('Eingetragen heute'), findsOneWidget);
    });

    testWidgets('entfernen mit Rückfrage und zurückholen', (t) async {
      backend.addTask(filter, due: 3, every: (4, 'week'));
      await show(t, const MaintenancePage());
      await tap(t, find.text(filter));
      await tap(t, find.text('Entfernen'));
      expect(find.text('Aufgabe „$filter“ entfernen?'), findsOneWidget);
      await tap(t, find.widgetWithText(FilledButton, 'Entfernen'));
      expect(find.textContaining('Noch keine Aufgaben.'), findsOneWidget, reason: 'zurück in der Liste');
      expect(backend.tasks.single['active'], isFalse);
      await tap(t, find.text('Rückgängig'));
      expect(body('PATCH', '/maintenance/1'), {'active': true});
      expect(find.text(filter), findsOneWidget);
    });

    testWidgets('scheitert das Zurückholen, lässt es sich noch einmal antippen', (t) async {
      backend.addTask(filter, due: 3, every: (4, 'week'));
      await show(t, const MaintenancePage());
      await tap(t, find.text(filter));
      await tap(t, find.text('Entfernen'));
      await tap(t, find.widgetWithText(FilledButton, 'Entfernen'));
      backend.failFor = '/maintenance/1';
      await tap(t, find.text('Rückgängig'));
      expect(find.textContaining('„$filter“ ist noch entfernt.'), findsOneWidget);
      await tap(t, find.text('Rückgängig'));
      expect(find.text('„$filter“ ist wieder da.'), findsOneWidget);
      expect(backend.tasks.single['active'], isTrue);
    });

    testWidgets('„Zurück“, während das Entfernen läuft, schließt nur diese Seite', (t) async {
      backend.addTask(filter, due: 3, every: (4, 'week'));
      await show(t, const Scaffold(body: Text('Start')));
      final navigator = t.state<NavigatorState>(find.byType(Navigator));
      unawaited(navigator.push(MaterialPageRoute<void>(builder: (_) => const MaintenancePage())));
      await t.pumpAndSettle();
      await tap(t, find.text(filter));
      await tap(t, find.text('Entfernen'));
      final hold = backend.hold = Completer<void>();
      await t.tap(find.widgetWithText(FilledButton, 'Entfernen'));
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.byType(BackButton).last);
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      hold.complete();
      await t.pumpAndSettle();
      expect(backend.tasks.single['active'], isFalse);
      expect(find.byType(MaintenancePage), findsOneWidget);
    });

    testWidgets('verlorene Antwort für einen anderen Tag, dann „Erledigt“: nur ein Eintrag', (t) async {
      backend.addTask(filter, due: 0, every: (4, 'week'));
      await show(t, const MaintenanceTaskPage(1));
      backend
        ..loseAnswerFor = '/maintenance/1/done'
        ..answers['/maintenance'] = (500, {'detail': 'Interner Fehler'});
      await tap(t, find.text('An einem anderen Tag erledigt'));
      await enterDate(t, shown(-2));
      backend.answers.clear();
      await tap(t, find.widgetWithText(FilledButton, 'Erledigt'));
      expect([for (final e in backend.done) e['done_on']], [day(-2)]);
      expect(find.textContaining('hat sich inzwischen geändert'), findsOneWidget);
      expect(find.textContaining(shown(26)), findsWidgets);
    });

    testWidgets('kam der Versuch für einen anderen Tag nicht an, zählt „Erledigt“ für heute', (t) async {
      backend.addTask(filter, due: 0, every: (4, 'week'));
      await show(t, const MaintenanceTaskPage(1));
      backend.failFor = '/maintenance/1/done';
      await tap(t, find.text('An einem anderen Tag erledigt'));
      await enterDate(t, shown(-2));
      expect(backend.done, isEmpty);
      await tap(t, find.widgetWithText(FilledButton, 'Erledigt'));
      expect([for (final e in backend.done) e['done_on']], [day(0)]);
    });

    testWidgets('wer kein Administrator ist, erledigt und nimmt nur Eigenes zurück', (t) async {
      backend
        ..admin = false
        ..addTask(filter, due: -1, every: (1, 'week'), doneOn: -8, by: 'oma')
        ..tasks.single['due_date'] = day(-1);
      await show(t, const MaintenanceTaskPage(1));
      for (final text in ['Bearbeiten', 'Entfernen', 'Rückgängig']) {
        expect(find.text(text), findsNothing, reason: text);
      }
      await tap(t, find.widgetWithText(FilledButton, 'Erledigt'));
      expect(find.descendant(of: find.byType(SingleChildScrollView), matching: find.text('Rückgängig')), findsOneWidget);
      await tap(t, find.byType(SnackBarAction));
      expect(backend.done.last['undone'], isTrue);
    });

    testWidgets('inzwischen entfernt', (t) async {
      backend.addTask(filter, due: 3);
      await show(t, const MaintenancePage());
      backend.tasks.single['active'] = false;
      await tap(t, find.text(filter));
      expect(find.text('Diese Aufgabe gibt es nicht mehr.'), findsOneWidget);
    });
  });

  group('Formular', () {
    final name = find.widgetWithText(TextField, 'Name'), count = find.widgetWithText(TextField, 'Alle');
    final due = find.widgetWithText(ListTile, 'Nächster Termin');
    bool dueIs(int days) => find.descendant(of: due, matching: find.text(shown(days))).evaluate().isNotEmpty;

    Future<void> unit(WidgetTester t, String label) async {
      await tap(t, find.byType(DropdownButtonFormField<IntervalUnit>));
      await tap(t, find.text(label).last);
    }

    testWidgets('schlägt den Termin vor, und ein gewählter bleibt', (t) async {
      await show(t, const MaintenancePage());
      await tap(t, find.text('Neue Aufgabe'));
      final month = const MaintenanceInterval(1, IntervalUnit.month).after(DateTime.parse(day(0)));
      expect(find.descendant(of: due, matching: find.text(formatDate(month))), findsOneWidget);
      await enter(t, name, ' $filter ');
      await enter(t, count, '4');
      await unit(t, 'Wochen');
      expect(dueIs(28), isTrue);
      await tap(t, find.text('Zuletzt erledigt am'));
      await enterDate(t, shown(-10));
      expect(dueIs(18), isTrue);

      await tap(t, due);
      await enterDate(t, shown(20));
      await enter(t, count, '3');
      expect(dueIs(20), isTrue, reason: 'von Hand gewählt');
      await tap(t, find.byTooltip('Termin aus dem Abstand ausrechnen'));
      expect(dueIs(11), isTrue);
      await tap(t, find.byTooltip('Datum entfernen'));
      expect(dueIs(21), isTrue);

      await tap(t, find.text('Anlegen'));
      expect(body('POST', '/maintenance'),
          {'name': filter, 'note': null, 'interval_count': 3, 'interval_unit': 'week', 'due_date': day(21)});
      expect(find.text('„$filter“ angelegt.'), findsOneWidget);
      expect(find.textContaining('alle 3 Wochen'), findsOneWidget, reason: 'in der Liste');
    });

    testWidgets('einmalig braucht einen Termin', (t) async {
      await show(t, const MaintenancePage());
      await tap(t, find.text('Neue Aufgabe'));
      await tap(t, find.text('Wiederholen'));
      expect(count, findsNothing);
      await tap(t, find.text('Anlegen'));
      expect(find.text('Bitte einen Namen eingeben'), findsOneWidget);
      expect(find.text('Bitte einen Termin wählen'), findsOneWidget);
      expect(backend.sent('POST', '/maintenance'), isEmpty);
      await enter(t, name, 'Feuerlöscher prüfen');
      await enter(t, find.widgetWithText(TextField, 'Hinweis (freiwillig)'), 'im Flur');
      await tap(t, due);
      await enterDate(t, shown(400));
      await tap(t, find.text('Anlegen'));
      expect(body('POST', '/maintenance'), {
        'name': 'Feuerlöscher prüfen', 'note': 'im Flur', 'interval_count': null, 'interval_unit': null, //
        'due_date': day(400),
      });
    });

    testWidgets('eine unmögliche Zahl wird nicht gesendet', (t) async {
      await show(t, const MaintenanceFormPage());
      await enter(t, name, filter);
      for (final wrong in ['', '0']) {
        await enter(t, count, wrong);
        expect(find.text('1 bis 999'), findsOneWidget);
        await tap(t, find.text('Anlegen'));
      }
      expect(backend.sent('POST', '/maintenance'), isEmpty);
    });

    testWidgets('nach verlorener Antwort wird nicht noch einmal angelegt', (t) async {
      await show(t, const MaintenancePage());
      await tap(t, find.text('Neue Aufgabe'));
      await enter(t, name, filter);
      backend.loseAnswerFor = '/maintenance';
      await tap(t, find.text('Anlegen'));
      expect(find.textContaining('Du kannst noch einmal speichern.'), findsOneWidget);
      await tap(t, find.text('Anlegen'));
      expect(backend.tasks, hasLength(1));
      expect(find.text('„$filter“ angelegt.'), findsOneWidget);
    });

    testWidgets('nach verlorener Antwort geändert: es bleibt bei einer Aufgabe', (t) async {
      await show(t, const MaintenancePage());
      await tap(t, find.text('Neue Aufgabe'));
      await enter(t, name, filter);
      for (final number in ['4', '5']) {
        await enter(t, count, number);
        backend.loseAnswerFor = number == '4' ? '/maintenance' : '/maintenance/1';
        await tap(t, find.text('Anlegen'));
      }
      await enter(t, count, '4');
      await tap(t, find.text('Anlegen'));
      expect([for (final x in backend.tasks) (x['name'], x['interval_count'])], [(filter, 4)]);
      expect(find.text('„$filter“ angelegt.'), findsOneWidget);
    });

    testWidgets('nach verlorener Antwort und „Zurück“ steht in der Liste, was gilt', (t) async {
      await show(t, const MaintenancePage());
      await tap(t, find.text('Neue Aufgabe'));
      await enter(t, name, filter);
      backend.loseAnswerFor = '/maintenance';
      await tap(t, find.text('Anlegen'));
      await tap(t, find.byType(BackButton));
      await tap(t, find.text('Verwerfen'));
      expect(find.text(filter), findsOneWidget);

      await tap(t, find.text(filter));
      await tap(t, find.text('Bearbeiten'));
      await enter(t, name, 'Neu');
      backend.loseAnswerFor = '/maintenance/1';
      await tap(t, find.text('Speichern'));
      await tap(t, find.byType(BackButton));
      await tap(t, find.text('Verwerfen'));
      expect(find.text('Neu'), findsOneWidget);
      expect(find.text(filter), findsNothing);
    });

    testWidgets('„Zurück“ verwirft Eingaben nicht ohne Rückfrage', (t) async {
      await show(t, const MaintenancePage());
      await tap(t, find.text('Neue Aufgabe'));
      await tap(t, find.byType(BackButton));
      expect(find.byType(MaintenanceFormPage), findsNothing, reason: 'nichts eingegeben');
      await tap(t, find.text('Neue Aufgabe'));
      await enter(t, find.widgetWithText(TextField, 'Hinweis (freiwillig)'), 'Typ 7');
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await tap(t, find.text('Weiter bearbeiten'));
      expect(find.text('Typ 7'), findsOneWidget);
      await tap(t, find.byType(BackButton));
      await tap(t, find.text('Verwerfen'));
      expect(find.byType(MaintenanceFormPage), findsNothing);
    });

    testWidgets('eine fremde Antwort beim Nachsehen hält das Formular nicht fest', (t) async {
      await show(t, const MaintenancePage());
      await tap(t, find.text('Neue Aufgabe'));
      await enter(t, name, filter);
      backend.failFor = '/maintenance';
      await tap(t, find.text('Anlegen'));
      for (final strange in <Object>[{'login': 'Hotel'}, ['Hotel'], [<String, dynamic>{}]]) {
        backend.answers['/maintenance'] = (200, strange);
        await tap(t, find.text('Anlegen'));
        expect(find.textContaining('Unerwartete Antwort'), findsOneWidget);
      }
      backend.answers.clear();
      await tap(t, find.text('Anlegen'));
      expect(backend.tasks, hasLength(1));
      expect(find.byType(MaintenanceFormPage), findsNothing);
    });

    testWidgets('eine ältere gleiche Aufgabe gilt nicht als der eigene Versuch', (t) async {
      final month = const MaintenanceInterval(1, IntervalUnit.month).after(DateTime.parse(day(0)));
      backend.addTask(filter, due: daysUntil(month), every: (1, 'month'));
      expect(backend.tasks.single['due_date'], isoDate(month));
      await show(t, const MaintenancePage());
      await tap(t, find.text('Neue Aufgabe'));
      await enter(t, name, filter);
      backend.failFor = '/maintenance';
      await tap(t, find.text('Anlegen'));
      await enter(t, name, 'Filter Küche');
      await tap(t, find.text('Anlegen'));
      expect([for (final x in backend.tasks) x['name']], [filter, 'Filter Küche']);
    });

    testWidgets('kam die Anfrage nicht an, legt der zweite Versuch an', (t) async {
      await show(t, const MaintenanceFormPage());
      await enter(t, name, filter);
      backend.failFor = '/maintenance';
      await tap(t, find.text('Anlegen'));
      expect(backend.tasks, isEmpty);
      await tap(t, find.text('Anlegen'));
      expect(backend.tasks, hasLength(1));
    });

    /// Öffnet die erste Aufgabe zum Bearbeiten.
    Future<void> edit(WidgetTester t) async {
      await show(t, const MaintenanceTaskPage(1));
      await tap(t, find.text('Bearbeiten'));
    }

    testWidgets('bearbeiten schickt nur, was sich ändert', (t) async {
      backend.addTask(filter, due: 18, every: (4, 'week'), note: 'alt', doneOn: -10);
      await edit(t);
      await enter(t, name, 'Filter');
      // Inzwischen erledigt es jemand, der neue Termin darf nicht verloren gehen.
      backend.tasks.single['due_date'] = day(28);
      await tap(t, find.text('Speichern'));
      expect(body('PATCH', '/maintenance/1'), {'name': 'Filter'});
      expect(backend.tasks.single['due_date'], day(28));
      expect(find.text('Filter'), findsOneWidget);
    });

    testWidgets('nach verlorener Antwort zurückgeändert, wird auch das gespeichert', (t) async {
      backend.addTask(filter, due: 3, every: (4, 'week'));
      await edit(t);
      await enter(t, name, 'Neu');
      backend.loseAnswerFor = '/maintenance/1';
      await tap(t, find.text('Speichern'));
      await enter(t, name, filter);
      await tap(t, find.text('Speichern'));
      expect(backend.tasks.single['name'], filter);
      expect(body('PATCH', '/maintenance/1'), {'name': filter});
    });

    testWidgets('inzwischen entfernt: das wird gesagt', (t) async {
      backend.addTask(filter, due: 3, every: (4, 'week'));
      await edit(t);
      backend.tasks.single['active'] = false;
      await enter(t, name, 'Neu');
      await tap(t, find.text('Speichern'));
      expect(find.text('„Neu“ wurde inzwischen entfernt.'), findsOneWidget);
      expect(find.text('Diese Aufgabe gibt es nicht mehr.'), findsOneWidget);
    });

    testWidgets('erledigt es gerade jemand, zählt der neue Abstand ab diesem Tag', (t) async {
      backend.addTask(filter, due: 0, every: (4, 'week'), doneOn: -28);
      await edit(t);
      backend.done.add({...backend.done.single, 'id': 2, 'done_on': day(0), 'username': 'oma', 'after': day(28)});
      backend.tasks.single['due_date'] = day(28);
      await enter(t, count, '5');
      await tap(t, find.text('Speichern'));
      expect(backend.tasks.single['due_date'], day(35));
      expect(backend.sent('PATCH', '/maintenance/1'), hasLength(1));
    });

    testWidgets('dasselbe, nur die Antwort geht verloren und der Abstand geht zurück auf den alten', (t) async {
      backend.addTask(filter, due: 0, every: (4, 'week'), doneOn: -28);
      await edit(t);
      await MaintenanceService().complete((await MaintenanceService().getTasks()).single);
      await enter(t, count, '5');
      backend.loseAnswerFor = '/maintenance/1';
      await tap(t, find.text('Speichern'));
      await enter(t, count, '4');
      await tap(t, find.text('Speichern'));
      expect((backend.tasks.single['interval_count'], backend.tasks.single['due_date']), (4, day(28)));
    });

    testWidgets('nimmt es gerade jemand zurück, bleibt die Aufgabe fällig', (t) async {
      backend.addTask(filter, due: 0, every: (4, 'week'));
      await MaintenanceService().complete((await MaintenanceService().getTasks()).single);
      await edit(t);
      expect(dueIs(28), isTrue);
      await MaintenanceService().undo(1, 1);
      await enter(t, count, '5');
      await tap(t, find.text('Speichern'));
      expect((backend.tasks.single['interval_count'], backend.tasks.single['due_date']), (5, day(0)));
    });

    testWidgets('ein neuer Abstand rechnet vom letzten Mal', (t) async {
      backend.addTask(filter, due: 18, every: (4, 'week'), doneOn: -10);
      await edit(t);
      expect(find.text('Zuletzt erledigt am'), findsNothing);
      await enter(t, count, '6');
      expect(dueIs(32), isTrue);
      await tap(t, find.text('Speichern'));
      expect(body('PATCH', '/maintenance/1'), {'interval_count': 6, 'interval_unit': 'week', 'due_date': day(32)});
    });

    for (final (what, doneOn) in [('von Hand geändert', -10), ('noch nie erledigt', null)]) {
      testWidgets('$what: ein neuer Abstand lässt den Termin stehen', (t) async {
        backend.addTask(filter, due: 5, every: (4, 'week'), doneOn: doneOn);
        await edit(t);
        await enter(t, count, '6');
        expect(dueIs(5), isTrue);
        await tap(t, find.text('Speichern'));
        expect(body('PATCH', '/maintenance/1'), {'interval_count': 6, 'interval_unit': 'week'});
      });
    }

    testWidgets('aus einer wiederkehrenden wird eine einmalige mit demselben Termin', (t) async {
      backend.addTask(filter, due: 18, every: (4, 'week'), note: 'alt', doneOn: -10);
      await edit(t);
      await tap(t, find.text('Wiederholen'));
      expect(dueIs(18), isTrue);
      await enter(t, find.widgetWithText(TextField, 'Hinweis (freiwillig)'), ' ');
      await tap(t, find.text('Speichern'));
      expect(body('PATCH', '/maintenance/1'), {'note': null, 'interval_count': null, 'interval_unit': null});
    });

    testWidgets('eine erledigte einmalige darf ohne Termin bleiben oder einen neuen bekommen', (t) async {
      backend.addTask('Feuerlöscher', doneOn: -3);
      await edit(t);
      expect(find.text('Keiner, die Aufgabe ist erledigt'), findsOneWidget);
      await enter(t, name, 'Feuerlöscher prüfen');
      await tap(t, find.text('Speichern'));
      expect(body('PATCH', '/maintenance/1'), {'name': 'Feuerlöscher prüfen'});
      await tap(t, find.text('Bearbeiten'));
      await tap(t, due);
      await enterDate(t, shown(30));
      await tap(t, find.text('Speichern'));
      expect(body('PATCH', '/maintenance/1'), {'due_date': day(30)});
    });

    testWidgets('sind die Rechte inzwischen weg, bleibt die Eingabe stehen', (t) async {
      await show(t, const MaintenanceFormPage());
      await enter(t, name, filter);
      backend.admin = false;
      await tap(t, find.text('Anlegen'));
      expect(find.text('Das dürfen nur Administratoren.'), findsOneWidget);
      expect(find.text(filter), findsOneWidget);
    });
  });

  group('große Schrift auf schmalem Bildschirm', () {
    const long = 'Dunstabzugshaube auseinanderbauen und Fettfilter in der Spülmaschine reinigen';
    setUp(() => backend
      ..addTask(long, due: -12, every: (12, 'month'), note: '$long. ' * 3, doneOn: -400, by: 'ein-langer-benutzername')
      ..tasks.single['due_date'] = day(-12));

    for (final (what, page) in [
      ('Liste', const MaintenancePage()),
      ('Aufgabe', const MaintenanceTaskPage(1)),
      ('Formular', const MaintenanceFormPage()),
    ]) {
      testWidgets(what, (t) async {
        await show(t, page, width: 320, font: 2);
        for (var i = 0; i < 8; i++) {
          await t.drag(find.byType(Scrollable).first, const Offset(0, -300));
          await t.pumpAndSettle();
        }
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('Fehler im Formular', (t) async {
      await show(t, const MaintenanceFormPage(), width: 320, font: 2);
      await enter(t, find.widgetWithText(TextField, 'Alle'), '');
      await tap(t, find.text('Anlegen'));
      await t.drag(find.byType(Scrollable).first, const Offset(0, 300));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  });

  group('Service', () {
    test('wurde der verlorene Eintrag inzwischen zurückgenommen, zählt ein neuer', () async {
      backend.addTask(filter, due: 0, every: (4, 'week'));
      final service = MaintenanceService();
      final before = (await service.getTasks()).single;
      backend.loseAnswerFor = '/maintenance/1/done';
      await expectLater(service.complete(before), throwsA(isA<FoodStockApiException>()));
      expect((await service.getTasks()).single.dueDate, DateTime.parse(day(28)));
      await service.undo(1, 1);
      await service.complete((await service.getTasks()).single);
      expect(operations(1).toSet(), hasLength(2));
      expect([for (final e in backend.done) e['undone']], [true, false]);
    });

    test('eine fremde Seite gilt nicht als Bestätigung', () async {
      backend.addTask(filter, due: 0);
      backend.answers['/maintenance/1/done'] = (200, {'login': 'Hotel-WLAN'});
      final task = (await MaintenanceService().getTasks()).single;
      await expectLater(MaintenanceService().complete(task),
          throwsA(isA<FoodStockApiException>().having((e) => e.message, 'Meldung', contains('Unerwartete Antwort'))));
    });

    test('für unterwegs werden Aufgaben nur gemerkt, wenn sie eingeschaltet sind', () async {
      backend.addTask(filter, due: 0);
      await OfflineCache.refresh();
      expect(await OfflineCache.readMaintenance(), isNull);
      await MaintenanceSetting.save(true);
      await OfflineCache.refresh();
      expect((await OfflineCache.readMaintenance())!.$1.single.name, filter);
      backend.version = '1.0.5';
      await OfflineCache.refresh();
      expect(backend.sent('GET', '/maintenance'), hasLength(1));
    });
  });
}
