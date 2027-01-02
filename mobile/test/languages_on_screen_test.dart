import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/core/app_language.dart';
import 'package:foodstockmobile/core/app_theme.dart';
import 'package:foodstockmobile/main.dart';
import 'package:foodstockmobile/models/inventory_entry.dart';
import 'package:foodstockmobile/models/pending_booking.dart';
import 'package:foodstockmobile/models/product.dart';
import 'package:foodstockmobile/scan/barcode_vote.dart';
import 'package:foodstockmobile/scan/scan_camera.dart';
import 'package:foodstockmobile/scan/scan_engine.dart';
import 'package:foodstockmobile/services/api_config.dart';
import 'package:foodstockmobile/services/auth_service.dart';
import 'package:foodstockmobile/services/foodstock_api_client.dart';
import 'package:foodstockmobile/services/maintenance_setting.dart';
import 'package:foodstockmobile/services/offline_cache.dart';
import 'package:foodstockmobile/services/outbox.dart';
import 'package:foodstockmobile/services/server_version.dart';
import 'package:foodstockmobile/ui/crop_photo_page.dart';
import 'package:foodstockmobile/ui/expiring_list.dart';
import 'package:foodstockmobile/ui/history_page.dart';
import 'package:foodstockmobile/ui/home_page.dart';
import 'package:foodstockmobile/ui/inventory_list.dart';
import 'package:foodstockmobile/ui/link_barcode_page.dart';
import 'package:foodstockmobile/ui/locations_page.dart';
import 'package:foodstockmobile/ui/login_page.dart';
import 'package:foodstockmobile/ui/maintenance_form_page.dart';
import 'package:foodstockmobile/ui/maintenance_page.dart';
import 'package:foodstockmobile/ui/maintenance_task_page.dart';
import 'package:foodstockmobile/ui/merge_products_page.dart';
import 'package:foodstockmobile/ui/ocr_testbench_page.dart';
import 'package:foodstockmobile/ui/outbox_page.dart';
import 'package:foodstockmobile/ui/product_list.dart';
import 'package:foodstockmobile/ui/product_page.dart';
import 'package:foodstockmobile/ui/read_barcode_page.dart';
import 'package:foodstockmobile/ui/recipe_needs_page.dart';
import 'package:foodstockmobile/ui/removed_products_page.dart';
import 'package:foodstockmobile/ui/scan_page.dart';
import 'package:foodstockmobile/ui/settings_page.dart';
import 'package:foodstockmobile/ui/shopping_list.dart';
import 'package:foodstockmobile/ui/users_page.dart';
import 'package:foodstockmobile/ui/widgets/barcode_size_dialog.dart';
import 'package:foodstockmobile/ui/widgets/correct_stock_dialog.dart';
import 'package:foodstockmobile/ui/widgets/dialogs.dart';
import 'package:foodstockmobile/ui/widgets/language_picker.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_backend.dart';
import 'scan/fakes.dart';

/// Öffnet jede Seite und jeden Dialog in jeder Sprache auf einem schmalen Handy mit großer Schrift.
/// Nichts darf überlaufen, und kein Text darf abgeschnitten oder mitten im Wort getrennt sein.
///
/// Gemessen wird mit der Schrift von Android. Für Japanisch und Koreanisch nimmt der Test
/// quadratische Zeichen, das ist so breit wie die echten.
void main() {
  const home = 'http://zuhause:8002', milk = '4006381333931', six = '4006381333948', tea = '4002221050136';
  late FakeBackend backend;
  late FakeHardware hw;
  late FakeRecognizer ocr;
  late Product product;
  late List<InventoryEntry> packages;

  setUpAll(() async {
    final fonts = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    for (final (name, files) in [
      ('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']),
      ('MaterialIcons', ['MaterialIcons-Regular.otf']),
    ]) {
      final loader = FontLoader(name);
      for (final file in files) {
        loader.addFont(File('$fonts/$file').readAsBytes().then((b) => ByteData.sublistView(b)));
      }
      await loader.load();
    }
  });

  tearDown(() {
    AppLanguage.chosen.value = 'de';
    AppLanguage.apply();
    ScanPage.createEngine = ReadBarcodePage.createEngine = ScanEngine.new;
  });

  Future<void> prepare(WidgetTester t, String language, double font) async {
    t.view
      ..physicalSize = const Size(360 * 3, 740 * 3)
      ..devicePixelRatio = 3;
    t.platformDispatcher.textScaleFactorTestValue = font;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    SharedPreferences.setMockInitialValues({'language': language});
    FlutterSecureStorage.setMockInitialValues({});
    await ApiConfig.setBaseUrl(home);
    await AppLanguage.load();
    backend = FakeBackend()
      ..version = '1.0.7'
      ..addProduct(milk, 'Milk', brand: 'Hof', location: 2)
      ..addBarcode(1, six, 6)
      ..addProduct(tea, 'Tea', location: 1)
      ..addProduct('96385074', 'Rice')
      ..stockUp(1, 3, FakeBackend.day(-5), location: 1)
      ..stockUp(1, 1, FakeBackend.day(1), location: 2)
      ..stockUp(2, 12, FakeBackend.day(6))
      ..stockUp(2, 2, null)
      ..log(1, 'added', 3, 'eingelagert', until: '2031-05-01')
      ..log(1, 'consumed', -1, 'geöffnet')
      ..log(1, 'corrected', -2, 'Nachgezählt, Fehlmenge ausgeglichen')
      ..log(1, 'merged', 0, 'Zusammengeführt mit „Cola“')
      ..addTask('Filter', due: -3, every: (4, 'week'), note: 'A', doneOn: -31)
      ..addTask('Salt', due: 5)
      ..addTask('Lamp', due: 40, every: (1, 'year'));
    backend.locations[0]['name'] = 'A';
    backend.locations[1]['name'] = 'B';
    backend
      ..products[2]['active'] = false
      ..products[0].addAll({'minimum_stock': 2, 'ideal_stock': 6, 'package_size': 1})
      ..users.add({
        'id': 2, 'username': 'anna', 'role': 'user', 'active': false, 'created_at': '2026-01-01T00:00:00', //
      });
    FoodStockApiClient().setAccessToken('test');
    await ServerVersion.refresh();
    await AuthService().loadUser();
    MaintenanceSetting.enabled.value = true;
    addTearDown(() => MaintenanceSetting.enabled.value = false);
    hw = FakeHardware();
    ocr = FakeRecognizer();
    ScanPage.createEngine =
        ReadBarcodePage.createEngine = () => ScanEngine(camera: ScanCamera(hw.create), recognizer: ocr);
    product = Product.fromJson({...backend.products.first, 'stock': 4, 'surplus': 0});
    packages = [
      for (final i in backend.inventory.where((i) => i['product_id'] == 1)) InventoryEntry.fromJson(i),
    ];
  }

  Widget app(Widget page, {ThemeData? theme}) => MaterialApp(
        theme: theme ?? AppTheme.light,
        locale: AppLanguage.material(AppLanguage.current.value),
        supportedLocales: AppLanguage.all.map(AppLanguage.material),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: page,
      );

  Future<void> wait(WidgetTester t, [int tenths = 6]) async {
    for (var i = 0; i < tenths; i++) {
      await t.pump(const Duration(milliseconds: 100));
      if (hw.openNow > 0) hw.frame();
    }
    await t.pump();
  }

  /// Texte, von denen etwas fehlt. Bei normal großer Schrift zählt auch ein Wort, das mitten drin
  /// umbricht. Bei doppelter Größe kommt das auf 360 Punkten schon im Deutschen vor, und die kurzen
  /// Hinweise in leeren Eingabefeldern kürzt Flutter dann selbst.
  List<String> cutOff(WidgetTester t, double font) => [
        for (final e in t.allElements)
          if (e.renderObject case final RenderParagraph p
              when e.widget is RichText && p.attached && p.hasSize && p.size.width > 0 && _hasLetters(p))
            if (font < 2
                ? p.didExceedMaxLines || _splitsWord(p)
                : p.didExceedMaxLines && e.findAncestorWidgetOfExactType<InputDecorator>() == null)
              p.text.toPlainText(),
      ];

  /// Prüft, was zu sehen ist, und blättert dann bis zum Ende.
  Future<void> check(WidgetTester t, String where, double font) async {
    final seen = <String>{};
    void look() {
      final problem = t.takeException();
      expect(problem, isNull, reason: '$where: $problem');
      seen.addAll(cutOff(t, font));
    }

    look();
    final lists = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
    for (var i = 0; i < lists.evaluate().length; i++) {
      for (var page = 0; page < 12; page++) {
        final position = t.state<ScrollableState>(lists.at(i)).position;
        if (!position.hasContentDimensions || position.pixels >= position.maxScrollExtent) break;
        position.jumpTo((position.pixels + 300).clamp(0, position.maxScrollExtent));
        await t.pump();
        look();
      }
    }
    expect(seen, isEmpty, reason: '$where: abgeschnitten');
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 12));
  }

  final pages = <String, Widget Function()>{
    'Anmeldung': () => LoginPage(
        auth: AuthService(),
        onEnter: () {},
        initial: SessionCheck(SessionState.unreachable, message: () => l10n.serverOffline)),
    'Start': () => HomePage(active: true, onStock: () {}),
    'Bestand': () => const InventoryListPage(active: true),
    'Optionen': () => SettingsPage(active: true, onLogout: () {}),
    for (final range in ExpiryRange.values) 'Ablauf ${range.name}': () => ExpiringListPage(range: range),
    'Änderungsverlauf': () => const HistoryPage(),
    'Barcode zuordnen': () => const LinkBarcodePage(barcode: six),
    'Lagerorte': () => const LocationsPage(),
    'Wartung': () => const MaintenancePage(),
    'Neue Aufgabe': () => const MaintenanceFormPage(),
    'Aufgabe': () => const MaintenanceTaskPage(1),
    'Zusammenführen': () => MergeProductsPage(target: product),
    'Zuschneiden': () => CropPhotoPage(img.encodeJpg(img.Image(width: 40, height: 30))),
    'OCR-Testlabor': () => const OcrTestbenchPage(),
    'Produkte': () => const ProductListPage(),
    'Produkt': () => ProductPage(product: product),
    'Barcode lesen': () => const ReadBarcodePage(),
    'Rezeptvorschläge': () => const RecipeNeedsPage(),
    'Entfernte Produkte': () => const RemovedProductsPage(),
    'Einkaufsliste': () => const ShoppingListPage(),
    'Benutzer': () => const UsersPage(),
  };

  final dialogs = <String, Future<Object?> Function(BuildContext)>{
    'Sprache': chooseLanguage,
    'Korrigieren': (c) => showDialog(
        context: c,
        builder: (_) =>
            CorrectStockDialog(product: product, stock: 4, packages: packages, places: const {1: 'A', 2: 'B'})),
    'Packungsgröße': (c) => askPackageSize(c, current: 6),
    'Barcode-Größe': (c) =>
        askBarcodeSize(c, title: l10n.assignBarcode, text: l10n.addBarcodeHint(barcode: six), suggestion: 6),
    'Packung wählen': (c) => askForPackage(c, packages, const {1: 'A', 2: 'B'}),
    'Schon entnommen': (c) => askAlreadyTaken(c, missing: 1, quantity: 6),
    'Geöffnet': askOpenedUntil,
    'Zusammenführen': (c) => askToMerge(c,
        target: product, source: Product.fromJson({...backend.products[1], 'stock': 3, 'unit': 'kg'})),
    'Ungeschützt': (c) => acceptsConnection(c, 'http://8.8.8.8:8000', l10n.logInAnyway, otherwise: l10n.changeAddress),
    'Verwerfen': confirmLeaving,
    'Abmelden': (c) => confirm(c, l10n.logOutQuestion, l10n.entriesKept(n: 3), l10n.logOut),
  };

  for (final language in AppLanguage.all) {
    final code = language.languageCode;
    for (final font in [1.3, 2.0]) {
      group('${AppLanguage.nameOf(language)}, Schrift $font:', () {
        for (final MapEntry(key: name, value: page) in pages.entries) {
          testWidgets('Seite $name', (t) async {
            await prepare(t, code, font);
            await t.pumpWidget(app(page(), theme: font == 2 ? AppTheme.dark : null));
            await wait(t);
            await check(t, name, font);
            await close(t);
          });
        }

        for (final MapEntry(key: name, value: open) in dialogs.entries) {
          testWidgets('Dialog $name', (t) async {
            await prepare(t, code, font);
            late BuildContext context;
            await t.pumpWidget(app(Builder(builder: (c) {
              context = c;
              return const Scaffold();
            })));
            open(context).ignore();
            await wait(t);
            expect(find.byWidgetPredicate((w) => w is Dialog || w is AlertDialog || w is SimpleDialog), findsWidgets);
            await check(t, name, font);
            await close(t);
          });
        }

        testWidgets('die vier Seiten der Leiste', (t) async {
          await prepare(t, code, font);
          FlutterSecureStorage.setMockInitialValues(
              {'foodstock_home_url': home, 'foodstock_access_token': 'test'});
          await t.pumpWidget(const FoodStockApp());
          await wait(t);
          for (var i = 0; i < 4; i++) {
            await t.tap(find.byType(NavigationDestination).at(i));
            await wait(t);
            expect(t.takeException(), isNull);
            expect(
                cutOff(t, font).where((text) => [l10n.start, l10n.scan, l10n.stock, l10n.options].contains(text)), isEmpty);
          }
          await close(t);
        });

        testWidgets('Scannen von Barcode bis Buchung', (t) async {
          await prepare(t, code, font);
          Future<void> tap(String text) async {
            await t.ensureVisible(find.text(text).last);
            await t.pump();
            await t.tap(find.text(text).last);
            await wait(t);
          }

          Future<void> open() async {
            await t.pumpWidget(const SizedBox());
            await t.pump(const Duration(seconds: 2));
            await t.pumpWidget(app(ScanPage(active: true, onNavigateToHome: () {})));
            await wait(t, 12);
          }

          await open();
          await check(t, 'Barcode', font);
          ocr.nextHits = const [
            BarcodeHit(milk, Rect.fromLTRB(0.1, 0.1, 0.9, 0.2)),
            BarcodeHit(six, Rect.fromLTRB(0.1, 0.7, 0.9, 0.8)),
          ];
          await open();
          await check(t, 'Mehrere Barcodes', font);
          ocr
            ..nextHits = null
            ..nextBarcode = milk;
          await open();
          await check(t, 'Datum', font);
          ocr
            ..nextBarcode = null
            ..nextText = 'MHD 05/2031';
          await wait(t, 12);
          expect(find.text(l10n.foundDate), findsOneWidget);
          await check(t, 'Erkanntes Datum', font);
          await tap(l10n.accept);
          await check(t, 'Einlagern', font);
          await tap(l10n.takeOut);
          await check(t, 'Auslagern', font);
          await close(t);
        });

        testWidgets('wartende Buchungen', (t) async {
          await prepare(t, code, font);
          backend.offline = true;
          for (final refused in [true, false]) {
            await Outbox().book(PendingBooking(
                server: home, createdAt: DateTime.now(), takeId: 'a$refused', addId: refused ? 'b' : null, //
                productId: 1, barcode: milk, name: 'Milk', quantity: 1, expirationDate: DateTime(2031), locationId: 1,
                error: refused ? 'x' : null, rejected: refused));
          }
          for (final (name, page) in [
            ('Warteschlange', const OutboxPage()),
            ('Start', HomePage(active: true, onStock: () {})),
            ('Bestand', const InventoryListPage(active: true)),
          ]) {
            await t.pumpWidget(app(page));
            await wait(t);
            await check(t, name, font);
          }
          await close(t);
        });

        testWidgets('ohne Verbindung', (t) async {
          await prepare(t, code, font);
          backend
            ..needs(1)
            ..needs(2);
          await OfflineCache.refresh();
          backend.offline = true;
          final [first, second] = (await OfflineCache.readShopping())!.$1;
          await Outbox().mark(first, 'purchased');
          await Outbox().mark(second, 'on_list');
          for (final (name, page, shown) in [
            ('Einkaufsliste', const ShoppingListPage(), l10n.stillWaiting),
            ('Warteschlange', const OutboxPage(), l10n.markedTitle(title: 'Hof Milk')),
            ('Start', HomePage(active: true, onStock: () {}), l10n.foodTotal),
            ('Ablauf', const ExpiringListPage(range: ExpiryRange.expired), 'Hof Milk'),
            ('Lagerorte', const LocationsPage(), 'A'),
          ]) {
            await t.pumpWidget(app(page, theme: font == 2 ? AppTheme.dark : null));
            await wait(t);
            expect(find.textContaining(shown), findsWidgets, reason: name);
            await check(t, name, font);
          }
          await close(t);
        });

        testWidgets('neues Produkt ohne den Server', (t) async {
          await prepare(t, code, font);
          const found = '4006381333955';
          backend
            ..offline = true
            ..internet = true
            ..world[found] = {'product_name': 'Tea', 'brands': 'Hof', 'quantity': '6 x 20 g'};
          for (final (barcode, internet, note) in [
            (found, true, l10n.publicFound),
            ('036000291452', true, l10n.publicUnknown),
            ('10012345678902', false, l10n.publicUnreachable),
          ]) {
            backend.internet = internet;
            await t.pumpWidget(const SizedBox());
            await t.pump(const Duration(seconds: 2));
            ocr.nextBarcode = barcode;
            await t.pumpWidget(app(ScanPage(active: true, onNavigateToHome: () {}), theme: font == 2 ? AppTheme.dark : null));
            await wait(t, 30);
            await t.ensureVisible(find.text(l10n.withoutDate));
            await t.tap(find.text(l10n.withoutDate));
            await wait(t, 12);
            expect(find.text(note), findsOneWidget);
            await check(t, 'Einlagern $barcode', font);
          }
          await close(t);
        });
      });
    }
  }
}

bool _hasLetters(RenderParagraph p) => RegExp(r'\p{L}', unicode: true).hasMatch(p.text.toPlainText());

/// Ob ein Wort auf zwei Zeilen steht oder aus seinem Feld ragt. An einem weichen Trennzeichen darf
/// es umbrechen, das rechnet Flutter bei der Mindestbreite nicht mit.
bool _splitsWord(RenderParagraph p) {
  final width = p.size.width + 0.5;
  if (p.getMinIntrinsicWidth(double.infinity) <= width) return false;
  return RegExp(r'\p{L}+', unicode: true).allMatches(p.text.toPlainText()).any((word) {
    final boxes = p.getBoxesForSelection(TextSelection(baseOffset: word.start, extentOffset: word.end));
    return boxes.any((box) => box.right > width || (box.top - boxes.first.top).abs() > 2);
  });
}
