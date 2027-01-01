import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/scan/scan_camera.dart';
import 'package:foodstockmobile/scan/scan_engine.dart';
import 'package:foodstockmobile/services/api_config.dart';
import 'package:foodstockmobile/services/auth_service.dart';
import 'package:foodstockmobile/services/foodstock_api_client.dart';
import 'package:foodstockmobile/services/offline_cache.dart';
import 'package:foodstockmobile/services/product_images.dart';
import 'package:foodstockmobile/services/product_service.dart';
import 'package:foodstockmobile/ui/inventory_list.dart';
import 'package:foodstockmobile/ui/product_list.dart';
import 'package:foodstockmobile/ui/scan_page.dart';
import 'package:foodstockmobile/ui/widgets/product_image.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_backend.dart';
import 'scan/fakes.dart';

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  const code = '4002221050136', home = 'http://zuhause:8002';
  final normalSize = ProductImages.maxBytes;
  late FakeBackend backend;
  late Directory folder;

  Uint8List jpeg(int color, {int width = 400, int height = 300}) =>
      img.encodeJpg(img.fill(img.Image(width: width, height: height), color: img.ColorRgb8(color, 80, 80)));

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    await ApiConfig.setBaseUrl(home);
    backend = FakeBackend()
      ..version = '1.0.4'
      ..addProduct(code, 'Tee');
    folder = Directory.systemTemp.createTempSync('foodstock-test');
    ProductImages.root = Directory('${folder.path}/bilder');
    ProductImages.maxBytes = normalSize;
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
  });
  tearDown(() => folder.deleteSync(recursive: true));

  List<http.Request> asked([int id = 1]) => backend.sent('GET', '/products/$id/image');
  Future<(Uint8List, bool)> load(String version, {int id = 1}) => ProductImages.load(home, id, version);
  final fails = throwsA(isA<FoodStockApiException>());
  Matcher gives(Uint8List image, {bool current = true}) => isA<(Uint8List, bool)>()
      .having((r) => r.$1, 'Bild', image)
      .having((r) => r.$2, 'aktuell', current);

  group('Zwischenspeicher', () {
    test('fragt erst wieder, wenn sich der Stand ändert, und lädt nur ein geändertes Bild', () async {
      final red = jpeg(200), blue = jpeg(20);
      backend.setImage(1, red);
      expect(await load('a'), gives(red));
      expect(await load('a'), gives(red));
      expect(asked(), hasLength(1));

      // Nur der Name wurde geändert: Der Server antwortet mit 304.
      expect(await load('b'), gives(red));
      expect(asked().last.headers, contains('If-None-Match'));
      expect(await load('b'), gives(red));
      expect(asked(), hasLength(2));

      backend.setImage(1, blue);
      expect(await load('c'), gives(blue));
      expect(asked(), hasLength(3));
    });

    test('zeigt ohne Verbindung das letzte bekannte, auch nach einem Neustart', () async {
      final red = jpeg(200);
      backend.setImage(1, red);
      await load('a');
      backend.offline = true;
      ProductImages.restart();
      expect(await load('a'), gives(red));
      expect(await load('b'), gives(red, current: false), reason: 'vielleicht nicht mehr aktuell');
      await expectLater(load('a', id: 2), fails);
      final before = asked(2).length;
      await expectLater(load('a', id: 2), fails);
      expect(asked(2), hasLength(before), reason: 'der Server antwortet gerade nicht, nicht jedes Bild wartet darauf');
      // Zurück am Netz.
      backend
        ..offline = false
        ..setImage(1, jpeg(20));
      await FoodStockApiClient().getJson('/health');
      expect((await load('b')).$2, isTrue);
    });

    test('trennt nach Serveradresse', () async {
      backend.setImage(1, jpeg(200));
      await load('a');
      await ApiConfig.setBaseUrl('http://woanders:8002');
      backend.setImage(1, jpeg(20));
      final (other, _) = await ProductImages.load('http://woanders:8002', 1, 'a');
      expect(other, backend.images[1]);
      expect((await load('a')).$1, isNot(other));
      expect(asked().map((r) => r.url.host), ['zuhause', 'woanders']);
      // Der andere Server wird nie nach Bildern des eingestellten gefragt.
      await expectLater(ProductImages.load(home, 2, 'a'), fails);
      expect(asked(2), isEmpty);
    });

    test('bleibt unter der Grenze und behält, was zuletzt zu sehen war', () async {
      final sizes = [for (var i = 1; i <= 5; i++) jpeg(i * 40)];
      for (var i = 2; i <= 5; i++) {
        backend.addProduct('$i', 'Produkt $i');
      }
      for (var i = 1; i <= 5; i++) {
        backend.setImage(i, sizes[i - 1]);
      }
      ProductImages.maxBytes = sizes.first.length * 4;
      final files = Directory('${ProductImages.root.path}/${Uri.encodeComponent(home)}');
      for (var i = 1; i <= 3; i++) {
        await load('a', id: i);
        File('${files.path}/$i').setLastModifiedSync(DateTime(2026, 1, i));
      }
      await load('a', id: 1); // Gerade wieder gesehen.
      await pumpEventQueue(times: 50);
      await load('a', id: 4);
      await load('a', id: 5);
      final left = files.listSync().map((f) => f.uri.pathSegments.last).toSet();
      expect(left, containsAll(['1', '5']));
      expect(left, isNot(contains('2')));
      final bytes = files.listSync().fold(0, (sum, f) => sum + f.statSync().size);
      expect(bytes, lessThanOrEqualTo(ProductImages.maxBytes));
    });

    test('fragt nach einem fehlenden Bild nicht ständig und vergisst ein gelöschtes', () async {
      backend.setImage(1, jpeg(200));
      await load('a');
      backend.images.clear();
      await expectLater(load('b'), fails);
      await expectLater(load('b'), fails);
      expect(asked(), hasLength(2));
      expect(ProductImages.root.listSync(recursive: true).whereType<File>(), isEmpty);
      await withClock(Clock.fixed(DateTime.now().add(const Duration(minutes: 2))), () => expectLater(load('b'), fails));
      expect(asked(), hasLength(3));
    });

    test('Server 1.0.3 liefert keine Bilder, das ist kein Fehler der Verbindung', () async {
      backend
        ..version = '1.0.3'
        ..setImage(1, jpeg(200));
      await expectLater(load('a'), fails);
      expect(FoodStockApiClient().reachable, isTrue);
    });

    test('merkt sich keine Anmeldeseite eines fremden WLANs und nichts Kaputtes', () async {
      final own = FoodStockApiClient().httpClient;
      FoodStockApiClient().httpClient = MockClient((_) async => http.Response('<html>Bitte anmelden</html>', 200));
      await expectLater(load('a'), fails);
      expect(ProductImages.root.existsSync(), isFalse);

      FoodStockApiClient().httpClient = own;
      ProductImages.restart();
      final file = File('${ProductImages.root.path}/${Uri.encodeComponent(home)}/1')..createSync(recursive: true);
      file.writeAsStringSync('halb geschrieben');
      backend.setImage(1, jpeg(200));
      expect((await load('a')).$1, backend.images[1]);
    });

    test('lädt höchstens vier zugleich, das zuletzt verlangte zuerst', () async {
      final started = <String>[], open = <Completer<http.Response>>[];
      FoodStockApiClient().httpClient = MockClient((r) {
        started.add(r.url.pathSegments[1]);
        open.add(Completer());
        return open.last.future;
      });
      final all = [for (var i = 1; i <= 7; i++) load('a', id: i)];
      Future<void> settle() => Future.delayed(const Duration(milliseconds: 100));
      await settle();
      expect(started, hasLength(4));
      final image = jpeg(200), waiting = {'1', '2', '3', '4', '5', '6', '7'}.difference(started.toSet());
      open.removeAt(0).complete(http.Response.bytes(image, 200));
      await settle();
      expect(started, hasLength(5));
      expect(waiting, contains(started.last));
      while (open.isNotEmpty) {
        open.removeAt(0).complete(http.Response.bytes(image, 200));
        await settle();
      }
      expect(await Future.wait(all), hasLength(7));
      expect(started.toSet(), hasLength(7));
    });
  });

  test('hochgeladen wird mit ausdrücklichem Inhaltstyp, Unpassendes gar nicht erst', () async {
    final photo = jpeg(200);
    final changed = await ProductService().uploadImage(1, photo);
    expect(backend.images[1], photo);
    expect(changed.imageVersion, isNotNull);
    backend.requests.clear();
    await expectLater(ProductService().uploadImage(1, Uint8List.fromList([1, 2, 3])), fails);
    final huge = Uint8List(ProductService.maxImageBytes + 1)..setAll(0, photo);
    await expectLater(ProductService().uploadImage(1, huge),
        throwsA(isA<FoodStockApiException>().having((e) => e.message, 'Meldung', 'Das Foto ist größer als 10 MB.')));
    expect(backend.requests, isEmpty);
  });

  group('Serverwechsel mittendrin', () {
    const other = 'http://woanders:8002';
    late List<(String method, String host, String path, String? token)> sent;

    /// Beantwortet alles. Bei der ersten Anfrage (nach [path]) wechselt der Nutzer
    /// den Server und meldet sich dort an.
    void switchDuring(String? path, http.Response Function(http.Request) answer) {
      sent = [];
      var switched = false;
      FoodStockApiClient()
        ..setAccessToken('alt')
        ..httpClient = MockClient((r) async {
          sent.add((r.method, r.url.host, r.url.path, r.headers['Authorization']));
          if ((path == null || r.url.path == path) && !switched) {
            switched = true;
            await ApiConfig.setBaseUrl(other);
            FoodStockApiClient().setAccessToken('neu');
          }
          return answer(r);
        });
    }

    http.Response json(Object data) => http.Response(jsonEncode(data), 200);
    bool keepsImageOf(String server) =>
        File('${ProductImages.root.path}/${Uri.encodeComponent(server)}/1').existsSync();

    test('Bild laden: auch der zweite Versuch geht zum alten Server, ohne den neuen Token', () async {
      final red = jpeg(200);
      switchDuring('/products/1/image', (_) {
        if (sent.length == 1) throw http.ClientException('WLAN gewechselt');
        return http.Response.bytes(red, 200);
      });
      expect(await load('a'), gives(red));
      expect(sent, [
        ('GET', 'zuhause', '/products/1/image', 'Bearer alt'),
        ('GET', 'zuhause', '/products/1/image', null),
      ]);
      expect((keepsImageOf(home), keepsImageOf(other)), (true, false));
    });

    test('Bilder, die noch an der Reihe sind, werden beim neuen Server nicht verlangt', () async {
      // Beim ersten Bild, das drankommt. Welches das ist, hängt vom Speicher des Handys ab.
      switchDuring(null, (_) => http.Response.bytes(jpeg(200), 200));
      final all = [for (var i = 1; i <= 7; i++) load('a', id: i).then((_) => true, onError: (_) => false)];
      final loaded = await Future.wait(all);
      expect(sent.map((r) => r.$2).toSet(), {'zuhause'});
      expect(sent, hasLength(loaded.where((ok) => ok).length));
      expect(loaded, contains(false));
    });

    test('Hochladen: nach einem Wechsel davor geht nichts mehr raus', () async {
      switchDuring('/', (_) => json({'application': 'FoodStock', 'version': '1.0.4'}));
      await expectLater(ProductService().uploadImage(1, jpeg(200)),
          throwsA(isA<FoodStockApiException>().having((e) => e.message, 'Grund', 'Die Serveradresse wurde geändert.')));
      expect(sent, [('GET', 'zuhause', '/', 'Bearer alt')]);
    });

    test('Hochladen: ein Wechsel währenddessen lässt den neuen Server in Ruhe', () async {
      // Von beiden Servern ist ein Bild gemerkt.
      backend.setImage(1, jpeg(20));
      await load('a');
      await ApiConfig.setBaseUrl(other);
      await ProductImages.load(other, 1, 'a');
      await ApiConfig.setBaseUrl(home);

      var loggedOut = false;
      FoodStockApiClient().onUnauthorized = () => loggedOut = true;
      addTearDown(() => FoodStockApiClient().onUnauthorized = null);
      http.Response answer(http.Request r) => r.url.path == '/'
          ? json({'application': 'FoodStock', 'version': '1.0.4'})
          : json({...backend.products.first, 'stock': 0});
      switchDuring('/products/1/image', answer);
      await ProductService().uploadImage(1, jpeg(200));
      expect(sent, [('GET', 'zuhause', '/', 'Bearer alt'), ('POST', 'zuhause', '/products/1/image', 'Bearer alt')]);
      expect((keepsImageOf(home), keepsImageOf(other)), (false, true));

      // Lehnt der alte Server ab, gilt das nicht der neuen Anmeldung.
      await ApiConfig.setBaseUrl(home);
      switchDuring('/products/1/image', (r) => r.url.path == '/' ? answer(r) : http.Response('{}', 401));
      await expectLater(ProductService().uploadImage(1, jpeg(200)), fails);
      expect(sent.map((r) => (r.$2, r.$4)).toSet(), {('zuhause', 'Bearer alt')});
      expect(loggedOut, isFalse);
    });
  });

  group('Oberfläche', () {
    const camera = MethodChannel('plugins.flutter.io/image_picker');
    late List<MethodCall> shots;

    setUp(() async {
      shots = [];
      FoodStockApiClient().setAccessToken('angemeldet');
      await AuthService().loadUser();
      addTearDown(() => AuthService.user.value = null);
    });

    /// Dateien und Dekodieren laufen in echter Zeit, die Oberfläche in gestellter.
    /// Wartet, bis beides fertig ist, auch auf einem beschäftigten Rechner.
    Future<void> settle(WidgetTester t) async {
      bool busy() =>
          PaintingBinding.instance.imageCache.pendingImageCount > 0 ||
          (backend.hold?.isCompleted ?? true) && find.byType(LinearProgressIndicator).evaluate().isNotEmpty;
      for (var i = 0; i < 25 || (busy() && i < 1000); i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 4)));
        await t.pump(const Duration(milliseconds: 50));
      }
    }

    Future<void> show(WidgetTester t, Widget page) async {
      t.view
        ..physicalSize = const Size(1080, 2094)
        ..devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(home: page));
      await settle(t);
    }

    Future<void> tap(WidgetTester t, String text) async {
      await t.ensureVisible(find.text(text).last);
      await t.pump();
      await t.tap(find.text(text).last);
      await settle(t);
    }

    Future<void> openProduct(WidgetTester t) async {
      await show(t, const ProductListPage(active: true));
      await tap(t, 'Tee');
      expect(find.text('Produkt bearbeiten'), findsOneWidget);
    }

    /// Die gezeigten Bilder, ohne Platzhalter.
    List<(int, int)> pictures(WidgetTester t) => [
          for (final i in t.widgetList<RawImage>(find.byType(RawImage)))
            if (i.image != null) (i.image!.width, i.image!.height),
        ];

    void photograph(WidgetTester t, Object? Function() answer) {
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(camera, (call) async {
        shots.add(call);
        return answer();
      });
      addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(camera, null));
    }

    String photoFile() => (File('${folder.path}/foto.jpg')..writeAsBytesSync(jpeg(120))).path;

    testWidgets('Listen laden nur sichtbare Bilder und dekodieren sie klein', (t) async {
      backend.setImage(1, jpeg(200, width: 1600, height: 1200));
      for (var i = 2; i <= 80; i++) {
        backend.addProduct('$i', 'Ware ${'$i'.padLeft(2, '0')}');
        if (i != 2) backend.setImage(i, jpeg(100));
      }
      await show(t, const ProductListPage(active: true));
      expect(find.text('Tee'), findsOneWidget);
      expect(pictures(t).first, (192, 144), reason: '48 Punkte hoch bei dreifacher Auflösung');
      expect(asked(2), isEmpty, reason: 'ohne Bild keine Anfrage');
      expect(find.byIcon(Icons.image_outlined), findsOneWidget);
      final loaded = backend.requests.where((r) => r.url.path.endsWith('/image')).length;
      expect(loaded, inInclusiveRange(5, 20));
      // Beim Tippen in der Suche wird nichts noch einmal geladen.
      await t.enterText(find.byType(TextField), 'tee');
      await settle(t);
      expect(pictures(t), [(192, 144)]);
      expect(asked(), hasLength(1));
    });

    testWidgets('Bestand zeigt die Bilder auch ohne Verbindung', (t) async {
      backend
        ..setImage(1, jpeg(200))
        ..stockUp(1, 2, '2031-05-12');
      await t.runAsync(OfflineCache.refresh);
      await show(t, const InventoryListPage(active: true));
      expect(pictures(t), hasLength(1));

      await t.pumpWidget(const SizedBox());
      PaintingBinding.instance.imageCache.clear();
      backend.offline = true;
      await show(t, const InventoryListPage(active: true));
      expect(find.textContaining('Keine Verbindung'), findsOneWidget);
      expect(pictures(t), hasLength(1));
    });

    testWidgets('kommt der Server zurück, erscheint das Bild von selbst', (t) async {
      backend
        ..setImage(1, jpeg(200))
        ..stockUp(1, 2, '2031-05-12');
      await t.runAsync(OfflineCache.refresh);
      backend.offline = true;
      await show(t, const InventoryListPage(active: true));
      expect(pictures(t), isEmpty);
      backend.offline = false;
      for (final s in [
        AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed, //
      ]) {
        t.binding.handleAppLifecycleStateChanged(s);
      }
      await settle(t);
      expect(pictures(t), hasLength(1));
    });

    testWidgets('beim Scannen ist das bekannte Produkt zu sehen, bei einem neuen wird nichts geladen', (t) async {
      const fresh = '96385074';
      backend
        ..setImage(1, jpeg(200))
        ..stockUp(1, 2, '2031-05-12')
        ..suggestions[fresh] = 'Reis'
        ..publicImages[fresh] = jpeg(20);
      final hw = FakeHardware(), ocr = FakeRecognizer();
      final engine = ScanEngine(camera: ScanCamera(hw.create), recognizer: ocr);
      await show(t, ScanPage(active: true, onNavigateToHome: () {}, engine: engine));
      await tap(t, 'Auslagern');
      Future<void> enter(String ean) async {
        await t.enterText(find.byType(TextField), ean);
        await t.testTextInput.receiveAction(TextInputAction.done);
        await settle(t);
      }

      await enter(code);
      expect(find.text('2 Stück im Bestand'), findsOneWidget);
      expect(pictures(t), hasLength(1));
      await tap(t, 'Einlagern');
      await enter(fresh);
      await tap(t, 'Ohne MHD');
      expect(find.text('Reis'), findsOneWidget);
      expect(find.byType(ProductImage), findsNothing);
      await tap(t, 'Einlagern');
      expect(backend.requests.where((r) => r.url.path.contains('/image')), hasLength(1));
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 12));
    });

    testWidgets('von Open Food Facts holen, ersetzen nur nach Rückfrage', (t) async {
      await openProduct(t);
      expect(find.text('Bild entfernen'), findsNothing);
      await tap(t, 'Bild aus Open Food Facts holen');
      expect(find.text('Open Food Facts hat kein Bild zu diesem Produkt'), findsOneWidget);

      backend.publicImages[code] = jpeg(200);
      backend.hold = Completer();
      await tap(t, 'Bild aus Open Food Facts holen');
      expect(find.textContaining('bis zu 20 Sekunden'), findsOneWidget);
      expect(t.widget<TextButton>(find.widgetWithText(TextButton, 'Foto aufnehmen')).onPressed, isNull);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      await t.pump(const Duration(seconds: 21)); // Mehr als das übliche Zeitlimit.
      backend.hold!.complete();
      await settle(t);
      expect(find.text('Bild übernommen.'), findsOneWidget);
      expect(pictures(t), [(400, 300)], reason: 'nie größer als das Original');

      final before = backend.sent('POST', '/products/1/image/external').length;
      await tap(t, 'Bild aus Open Food Facts holen');
      await tap(t, 'Abbrechen');
      expect(backend.sent('POST', '/products/1/image/external'), hasLength(before));
      expect(t.takeException(), isNull);
    });

    testWidgets('Foto verkleinert aufnehmen, hochladen, wieder entfernen', (t) async {
      photograph(t, photoFile);
      await openProduct(t);
      await tap(t, 'Foto aufnehmen');
      expect(shots.single.arguments,
          allOf(containsPair('maxWidth', 1600.0), containsPair('maxHeight', 1600.0), containsPair('imageQuality', 85)));
      expect(find.text('Foto gespeichert.'), findsOneWidget);
      expect(backend.images[1], jpeg(120));
      expect(File('${folder.path}/foto.jpg').existsSync(), isFalse, reason: 'bleibt nicht auf dem Handy liegen');
      expect(pictures(t), hasLength(1));

      await tap(t, 'Bild entfernen');
      await tap(t, 'Abbrechen');
      expect(backend.images, isNotEmpty);
      await tap(t, 'Bild entfernen');
      await tap(t, 'Entfernen');
      expect(backend.images, isEmpty);
      expect(pictures(t), isEmpty);
      expect(find.text('Bild entfernt.'), findsOneWidget);
      // Zurück in der Liste steht der neue Stand.
      await t.pageBack();
      await settle(t);
      expect(pictures(t), isEmpty);
    });

    testWidgets('scheitert das Hochladen, geht das Foto nicht verloren', (t) async {
      photograph(t, photoFile);
      await openProduct(t);
      backend.failFor = '/products/1/image';
      await tap(t, 'Foto aufnehmen');
      expect(find.textContaining('nicht erreichbar'), findsOneWidget);
      await tap(t, 'Foto noch einmal hochladen');
      expect(shots, hasLength(1));
      expect(backend.images[1], jpeg(120));
      expect(find.text('Foto noch einmal hochladen'), findsNothing);
    });

    testWidgets('abgebrochen oder ohne Kamera passiert nichts', (t) async {
      photograph(t, () => null);
      await openProduct(t);
      await tap(t, 'Foto aufnehmen');
      expect(find.byType(LinearProgressIndicator), findsNothing);
      photograph(t, () => throw PlatformException(code: 'camera_access_denied', message: 'kein Zugriff'));
      await tap(t, 'Foto aufnehmen');
      expect(find.text('Die Kamera lässt sich nicht öffnen: kein Zugriff'), findsOneWidget);
      expect(backend.requests.where((r) => r.method == 'POST'), isEmpty);
    });

    testWidgets('Server 1.0.3: Hinweis, bevor die Kamera aufgeht', (t) async {
      photograph(t, photoFile);
      backend.version = '1.0.3';
      await openProduct(t);
      for (final action in ['Foto aufnehmen', 'Bild aus Open Food Facts holen']) {
        await tap(t, action);
        expect(find.text('Dafür braucht der Server FoodStock 1.0.4 oder neuer.'), findsOneWidget);
      }
      expect(shots, isEmpty);
      expect(backend.requests.where((r) => r.method == 'POST'), isEmpty);
    });

    testWidgets('andere Benutzer sehen das Bild, ändern können sie es nicht', (t) async {
      backend
        ..admin = false
        ..setImage(1, jpeg(200));
      await AuthService().loadUser();
      await openProduct(t);
      expect(pictures(t), hasLength(1));
      for (final action in ['Foto aufnehmen', 'Bild aus Open Food Facts holen', 'Bild entfernen']) {
        expect(find.text(action), findsNothing);
      }
    });
  });
}
