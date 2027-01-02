import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/main.dart';
import 'package:foodstockmobile/models/pending_booking.dart';
import 'package:foodstockmobile/scan/scan_camera.dart';
import 'package:foodstockmobile/scan/scan_engine.dart';
import 'package:foodstockmobile/services/api_config.dart';
import 'package:foodstockmobile/services/auth_service.dart';
import 'package:foodstockmobile/services/foodstock_api_client.dart';
import 'package:foodstockmobile/services/image_preload.dart';
import 'package:foodstockmobile/services/network.dart';
import 'package:foodstockmobile/services/new_product_images.dart';
import 'package:foodstockmobile/services/offline_cache.dart';
import 'package:foodstockmobile/services/outbox.dart';
import 'package:foodstockmobile/services/product_images.dart';
import 'package:foodstockmobile/services/product_service.dart';
import 'package:foodstockmobile/services/public_images.dart';
import 'package:foodstockmobile/services/scan_service.dart';
import 'package:foodstockmobile/services/server_version.dart';
import 'package:foodstockmobile/ui/crop_photo_page.dart';
import 'package:foodstockmobile/ui/inventory_list.dart';
import 'package:foodstockmobile/ui/product_list.dart';
import 'package:foodstockmobile/ui/scan_page.dart';
import 'package:foodstockmobile/ui/widgets/server_address.dart' show MessageBox, SmallSpinner;
import 'package:foodstockmobile/ui/widgets/product_image.dart';
import 'package:foodstockmobile/ui/widgets/public_picture.dart';
import 'package:foodstockmobile/ui/widgets/waiting_images.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_backend.dart';
import 'scan/fakes.dart';

/// Lässt Anfragen hängen, für die [wait] etwas zurückgibt.
class Slow extends http.BaseClient {
  Slow(this.inner, this.wait);
  final http.Client inner;
  final Future<void>? Function(String path) wait;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    await wait(request.url.path);
    return inner.send(request);
  }
}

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
    ImageQueue.folder = Directory('${folder.path}/fotos');
    addTearDown(() => ImageQueue.folder = null);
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

  group('vorab laden', () {
    /// Produkte 2 bis 7 mit je einem Bild von rund [size] Byte. 2 und 3 haben Bestand, 4 steht
    /// auf der Einkaufsliste.
    late int size;
    setUp(() async {
      backend.unmetered = true;
      for (var id = 2; id <= 7; id++) {
        backend
          ..addProduct('$id', 'Produkt $id')
          ..setImage(id, jpeg(id * 30));
      }
      backend
        ..stockUp(2, 1, null)
        ..stockUp(3, 1, null)
        ..needs(4);
      // Mit dem Kopf der Datei.
      size = [for (final i in backend.images.values) i.length].reduce((a, b) => a > b ? a : b) + 200;
      FoodStockApiClient().setAccessToken('angemeldet');
    });

    Future<void> sync() async {
      await OfflineCache.refresh();
      await ImagePreload.run();
    }

    /// Die Bilder, nach denen seit dem letzten Mal gefragt wurde, in dieser Reihenfolge.
    List<int> loaded() {
      final ids = [for (final r in backend.requests) ?int.tryParse(RegExp(r'^/products/(\d+)/image$').firstMatch(r.url.path)?[1] ?? '')];
      backend.requests.clear();
      return ids;
    }

    Set<int> kept() => {for (final f in ProductImages.root.listSync(recursive: true).whereType<File>()) int.parse(f.uri.pathSegments.last)};

    test('alle, zuerst was da ist oder gebraucht wird, und danach auch ohne Verbindung', () async {
      await sync();
      expect(loaded(), [2, 3, 4, 5, 6, 7]);
      await sync();
      expect(loaded(), isEmpty, reason: 'nichts zweimal');
      backend.setImage(5, jpeg(10));
      await sync();
      expect(loaded(), [5], reason: 'nur, was sich geändert hat');
      backend.offline = true;
      ProductImages.restart();
      final versions = await OfflineCache.readImageVersions();
      for (var id = 2; id <= 7; id++) {
        expect(await load(versions[id]!, id: id), gives(backend.images[id]!));
      }
    });

    test('nicht mit Datenlimit, und wird es unterwegs eins, ist Schluss', () async {
      backend.unmetered = false;
      await sync();
      expect(loaded(), isEmpty);
      var asked = 0;
      Network.ask = () async => ++asked <= 3; // einmal vorweg, dann vor jedem Bild
      await sync();
      expect(loaded(), [2, 3]);
    });

    test('ohne Auskunft vom Handy lädt nichts vorab', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      expect(await Network.askAndroid(), isFalse);
      for (final metered in [true, false]) {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(const MethodChannel('foodstock/network'), (_) async => metered);
        expect(await Network.askAndroid(), !metered);
      }
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('foodstock/network'), null);
    });

    test('was zu sehen ist, geht vor', () async {
      await OfflineCache.refresh();
      final versions = await OfflineCache.readImageVersions();
      final slow = {for (final id in [2, 5, 6, 7]) id: backend.slowReads['/products/$id/image'] = Completer()};
      // 5 und 6 sind zu sehen, erst danach kommt das erste vorab.
      final visible = [load(versions[5]!, id: 5), load(versions[6]!, id: 6)];
      await pumpEventQueue();
      final ahead = ImagePreload.run();
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(loaded(), [5, 6]);
      slow[5]!.complete();
      await visible[0];
      await pumpEventQueue();
      expect(loaded(), isEmpty, reason: '6 lädt noch');
      slow[6]!.complete();
      await visible[1];
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(loaded(), [2]);
      // Lädt eins vorab, wartet ein sichtbares trotzdem nicht.
      final next = load(versions[7]!, id: 7);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(loaded(), [7]);
      slow[7]!.complete();
      await next;
      slow[2]!.complete();
      await ahead;
      expect(kept(), {2, 3, 4, 5, 6, 7});
    });

    test('reicht der Platz nicht, bleibt das Wichtige, und nichts lädt im Kreis', () async {
      ProductImages.maxBytes = size * 5; // bis 80 % geht es, also bis zum vierten Bild
      await sync();
      final first = loaded();
      expect(first.take(3), [2, 3, 4]);
      expect(first.length, inInclusiveRange(4, 5));
      for (var i = 0; i < 3; i++) {
        ProductImages.restart();
        await sync();
        expect(loaded(), isEmpty, reason: 'ein fehlendes verdrängt keins und wird nicht dauernd geholt');
      }
      // Jetzt wird 7 gebraucht, und dafür geht eins, das niemand braucht.
      backend.needs(7);
      await sync();
      expect(loaded(), contains(7));
      expect(kept(), containsAll([2, 3, 4, 7]));
      await sync();
      expect(loaded(), isEmpty);
      // Auch viel Blättern verdrängt nicht, was unterwegs gebraucht wird.
      final versions = await OfflineCache.readImageVersions();
      for (final id in [5, 6, 5, 6]) {
        await load(versions[id]!, id: id);
      }
      expect(kept(), containsAll([2, 3, 4, 7]));
    });

    test('passt nicht einmal das Wichtige hinein, bleibt es unter der Grenze und ruhig', () async {
      ProductImages.maxBytes = size * 2;
      await sync();
      expect(loaded(), [2, 3]);
      await sync();
      expect(loaded(), isEmpty);
      expect(kept(), {2, 3});
    });

    test('ein fehlendes Bild hält die übrigen nicht auf, ein streikender Server schon', () async {
      backend.images.remove(3);
      await sync();
      expect(loaded(), [2, 3, 4, 5, 6, 7]);
      ProductImages.root.deleteSync(recursive: true);
      ProductImages.restart();
      for (var id = 2; id <= 7; id++) {
        backend.answers['/products/$id/image'] = (500, {'detail': 'Fehler'});
      }
      await sync();
      expect(loaded(), hasLength(3));
    });

    test('nach einem Wechsel des Servers und ohne Anmeldung geht nichts mehr raus', () async {
      backend.slowReads['/products/2/image'] = Completer();
      await OfflineCache.refresh();
      final ahead = ImagePreload.run();
      while (backend.sent('GET', '/products/2/image').isEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      await ApiConfig.setBaseUrl('http://woanders:8002');
      backend.slowReads.remove('/products/2/image')!.complete();
      await ahead;
      expect(loaded(), [2]);
      await ApiConfig.setBaseUrl(home);
      FoodStockApiClient().clearAccessToken();
      await ImagePreload.run();
      expect(loaded(), isEmpty);
    });

    test('ein Server vor 1.0.4 wird nicht gefragt', () async {
      backend.version = '1.0.3';
      await sync();
      expect(loaded(), isEmpty);
    });
  });

  group('Bild von Open Food Facts ansehen', () {
    const url = 'https://images.openfoodfacts.org/a.jpg';
    late List<http.Request> sent;

    /// [answer] antwortet unter jeder Adresse.
    void online(FutureOr<http.Response> Function(http.Request) answer) {
      sent = [];
      FoodStockApiClient()
        ..setAccessToken('geheim')
        ..httpClient = MockClient((r) async {
          sent.add(r);
          expect(r.followRedirects, isFalse, reason: 'sonst folgt das Handy ungeprüft');
          return answer(r);
        });
    }

    http.Response to(String target) => http.Response('', 302, headers: {'location': target});
    final refused = throwsA(anything);

    test('nur von dort und nur über https, ohne die eigene Anmeldung', () async {
      online((_) => http.Response.bytes(jpeg(20), 200));
      for (final wrong in [
        'http://images.openfoodfacts.org/a.jpg', 'https://openfoodfacts.org.example.com/a.jpg', //
        'https://eviltopenfoodfacts.org/a.jpg', 'https://images.openfoodfacts.org:8443/a.jpg',
        'https://images.openfoodfacts.org@example.com/a.jpg', 'https://wer@images.openfoodfacts.org/a.jpg',
        'file:///etc/passwd', '192.168.1.1', '', 'https://[',
      ]) {
        await expectLater(PublicImages.load(wrong), refused, reason: wrong);
      }
      expect(sent, isEmpty);
      for (final right in [url, 'https://openfoodfacts.org/a.jpg']) {
        expect(await PublicImages.load(right), jpeg(20));
      }
      expect([for (final r in sent) r.headers.containsKey('Authorization')], [false, false]);
    });

    test('eine Weiterleitung führt nicht woandershin und nicht im Kreis', () async {
      online((r) => r.url.path == '/a.jpg' ? to('/b.jpg') : http.Response.bytes(jpeg(20), 200));
      expect(await PublicImages.load(url), jpeg(20));
      for (final target in ['https://example.com/b.jpg', 'http://images.openfoodfacts.org/b.jpg', '/a.jpg']) {
        online((_) => to(target));
        await expectLater(PublicImages.load(url, again: true), refused, reason: target);
        expect(sent.every((r) => '${r.url}' == url), isTrue, reason: target);
        expect(sent.length, lessThan(5));
      }
    });

    test('was kein Bild oder zu groß ist, gilt nicht, der nächste Versuch fragt neu', () async {
      final huge = Uint8List(PublicImages.maxBytes + 1)..setAll(0, jpeg(20));
      for (final answer in [http.Response('', 404), http.Response('<html>', 200), http.Response.bytes(huge, 200)]) {
        online((_) => answer);
        await expectLater(PublicImages.load(url), refused);
      }
      online((_) => http.Response.bytes(jpeg(20), 200));
      await PublicImages.load(url);
      await PublicImages.load(url);
      expect(sent, hasLength(1), reason: 'schon da');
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
          (backend.hold?.isCompleted ?? true) && [LinearProgressIndicator, SmallSpinner].any((w) => find.byType(w).evaluate().isNotEmpty);
      // Erst wenn eine Weile nichts mehr läuft. Auf einer beschäftigten Platte dauert ein Foto länger.
      for (var i = 0, quiet = 0; quiet < 25 && i < 1000; i++) {
        quiet = busy() ? 0 : quiet + 1;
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
      await show(t, const ProductListPage());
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
      await show(t, const ProductListPage());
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

    testWidgets('beim Scannen ist das bekannte Produkt zu sehen, bei einem neuen das von Open Food Facts', (t) async {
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
      expect(find.byType(PublicPicture), findsOneWidget);
      expect(pictures(t), hasLength(1));
      expect(backend.requests.where((r) => r.url.path.contains('/image')), hasLength(1));
      expect(backend.requests.where((r) => r.url.host == 'images.openfoodfacts.org'), hasLength(1));
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 12));
    });

    testWidgets('von Open Food Facts holen, erst nach dem Ansehen', (t) async {
      await openProduct(t);
      expect(find.text('Bild entfernen'), findsNothing);
      await tap(t, 'Bild aus Open Food Facts holen');
      expect(find.text('Open Food Facts hat kein Bild zu diesem Produkt.'), findsOneWidget);

      backend.publicImages[code] = jpeg(200);
      final preview = find.descendant(of: find.byType(AlertDialog), matching: find.byType(PublicPicture));
      await tap(t, 'Bild aus Open Food Facts holen');
      expect(preview, findsOneWidget);
      expect(pictures(t), hasLength(1));
      expect(find.textContaining('geht dabei verloren'), findsNothing, reason: 'es gibt noch keins');
      await tap(t, 'Abbrechen');
      expect(backend.sent('POST', '/products/1/image/external'), isEmpty);
      backend.hold = Completer();
      await tap(t, 'Bild aus Open Food Facts holen');
      await tap(t, 'Übernehmen');
      expect(find.textContaining('bis zu 20 Sekunden'), findsOneWidget);
      expect(t.widget<TextButton>(find.widgetWithText(TextButton, 'Foto aufnehmen')).onPressed, isNull);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      await t.pump(const Duration(seconds: 21)); // Mehr als das übliche Zeitlimit.
      backend.hold!.complete();
      await settle(t);
      expect(find.text('Bild übernommen.'), findsOneWidget);
      expect(pictures(t), [(400, 300)], reason: 'nie größer als das Original');

      await tap(t, 'Bild aus Open Food Facts holen');
      expect(find.text('Das jetzige Bild geht dabei verloren.'), findsOneWidget);
      await tap(t, 'Abbrechen');
      expect(backend.sent('POST', '/products/1/image/external'), hasLength(1));
      // Auf dem Handy nicht zu sehen, aber der Server bekommt es.
      backend.failFor = '/$code.jpg';
      PublicImages.restart();
      await tap(t, 'Bild aus Open Food Facts holen');
      expect(find.textContaining('lässt sich gerade nicht anzeigen'), findsOneWidget);
      await tap(t, 'Ersetzen');
      expect(backend.sent('POST', '/products/1/image/external'), hasLength(2));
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

    /// Zieht den Rahmen auf die rechte Hälfte und schneidet zu.
    Future<void> cropToRightHalf(WidgetTester t) async {
      await tap(t, 'Zuschneiden');
      final photo = t.getRect(find.descendant(of: find.byType(CropPhotoPage), matching: find.byType(RawImage)));
      await t.dragFrom(photo.centerLeft, Offset(photo.width / 2, 0));
      await t.pump();
      await tap(t, 'Zuschneiden');
      expect(find.byType(CropPhotoPage), findsNothing);
    }

    testWidgets('das Foto hinterher zuschneiden, auch wenn das Hochladen erst scheitert', (t) async {
      photograph(t, photoFile);
      await openProduct(t);
      expect(find.text('Zuschneiden'), findsNothing, reason: 'noch kein Bild da');
      await tap(t, 'Foto aufnehmen');
      await cropToRightHalf(t);
      int width() => img.decodeImage(backend.images[1]!)!.width;
      expect(width(), closeTo(200, 2));
      expect(find.text('Foto gespeichert.'), findsOneWidget);

      // Zurück ohne Zuschneiden: Es bleibt, wie es war, und nichts geht an den Server.
      final sent = backend.sent('POST', '/products/1/image').length;
      await tap(t, 'Zuschneiden');
      await t.pageBack();
      await settle(t);
      expect(backend.sent('POST', '/products/1/image'), hasLength(sent));

      backend.answers['/products/1/image'] = (500, {'detail': 'Die Platte ist voll.'});
      await cropToRightHalf(t);
      expect(find.textContaining('Die Platte ist voll.'), findsOneWidget);
      backend.answers.clear();
      await tap(t, 'Foto noch einmal hochladen');
      expect(width(), closeTo(100, 2));
      expect(t.takeException(), isNull);
    });

    testWidgets('hat ein anderes Handy das Bild geändert, wird das neue zugeschnitten oder keins', (t) async {
      backend.setImage(1, jpeg(120));
      await openProduct(t);
      backend.setImage(1, jpeg(50, width: 800, height: 600));
      await cropToRightHalf(t);
      final now = img.decodeImage(backend.images[1]!)!;
      expect([now.width, now.getPixel(9, 9).r], [closeTo(400, 2), closeTo(50, 4)]);

      backend.setImage(1, null);
      await tap(t, 'Zuschneiden');
      expect(find.widgetWithText(MessageBox, 'Kein Bild.'), findsOneWidget);
      expect(find.byType(CropPhotoPage), findsNothing);
      expect(backend.images, isEmpty);
    });

    testWidgets('ohne Verbindung wird kein altes Bild zugeschnitten', (t) async {
      backend.setImage(1, jpeg(120));
      await openProduct(t);
      backend.offline = true;
      await tap(t, 'Zuschneiden');
      expect(find.byType(CropPhotoPage), findsNothing);
      expect(find.byType(MessageBox), findsOneWidget);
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

    group('Bild zu einem neuen Produkt beim Einlagern', () {
      const fresh = '96385074', next = '4006381333931';
      late FakeHardware hw;
      late FakeRecognizer ocr;
      setUp(() {
        hw = FakeHardware();
        ocr = FakeRecognizer();
        backend.suggestions.addAll({fresh: 'Reis', next: 'Nudeln'});
      });

      List<FileSystemEntity> kept() => ImageQueue.folder!.existsSync() ? ImageQueue.folder!.listSync() : [];
      List<String> changes(int id) => [
            for (final r in backend.requests)
              if (r.method == 'POST' && r.url.path.startsWith('/products/$id/image')) r.url.path.split('/$id/').last,
          ];

      Future<void> scan(WidgetTester t, [String code = fresh]) async {
        await t.enterText(find.widgetWithText(TextField, 'EAN von Hand eingeben'), code);
        await t.testTextInput.receiveAction(TextInputAction.done);
        await settle(t);
        await tap(t, 'Ohne MHD');
        if (find.text('Bitte wählen').evaluate().isEmpty) return;
        await t.ensureVisible(find.byType(DropdownButton<int>));
        await t.tap(find.byType(DropdownButton<int>));
        await settle(t);
        await tap(t, 'Keller');
      }

      Future<void> open(WidgetTester t) async {
        await show(t, ScanPage(active: true, onNavigateToHome: () {},
            engine: ScanEngine(camera: ScanCamera(hw.create), recognizer: ocr)));
      }

      Future<void> close(WidgetTester t) async {
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 12));
      }

      Finder row(String label) =>
          find.ancestor(of: find.text(label), matching: find.byWidgetPredicate((w) => w is RadioListTile));
      bool selected(WidgetTester t, String label) =>
          t.widget<RadioListTile>(row(label)).value ==
          t.widget<RadioGroup>(find.byWidgetPredicate((w) => w is RadioGroup)).groupValue;

      testWidgets('das von Open Food Facts ist vorgewählt, der nächste Artikel wartet nicht darauf', (t) async {
        backend.publicImages[fresh] = jpeg(20);
        final slow = backend.slowReads['/products/2'] = Completer();
        await open(t);
        await scan(t);
        expect(selected(t, 'Bild von Open Food Facts'), isTrue);
        await tap(t, '1 Stück einlagern');
        expect(find.text('1 × Reis eingelagert'), findsOneWidget);
        await scan(t, next);
        expect(find.text('Bild von Open Food Facts'), findsNothing, reason: 'dort gibt es keins');
        expect(selected(t, 'Kein Bild'), isTrue);
        await tap(t, '1 Stück einlagern');
        expect(backend.inventory, hasLength(2));
        expect(backend.images, isEmpty);
        slow.complete();
        await settle(t);
        expect(backend.images, {2: backend.publicImages[fresh]});
        expect([changes(2), changes(3)], [['image/external'], isEmpty]);
        expect(find.byType(WaitingImages).evaluate().single.size!.height, 0);
        await close(t);
      });

      testWidgets('es ist groß zu sehen, bevor man wählt, und wird nur einmal geladen', (t) async {
        photograph(t, photoFile);
        backend.publicImages[fresh] = jpeg(20, width: 300, height: 400);
        Iterable<http.Request> loaded() => backend.requests.where((r) => r.url.host == 'images.openfoodfacts.org');
        await open(t);
        await t.enterText(find.widgetWithText(TextField, 'EAN von Hand eingeben'), fresh);
        await t.testTextInput.receiveAction(TextInputAction.done);
        await settle(t);
        expect(loaded(), hasLength(1), reason: 'schon während der Suche nach dem MHD');
        await tap(t, 'Ohne MHD');
        final picture = find.descendant(of: find.byType(PublicPicture), matching: find.byType(RawImage));
        expect(t.getSize(picture).height, 200);
        double opacity() =>
            t.widget<Opacity>(find.ancestor(of: find.byType(PublicPicture), matching: find.byType(Opacity)).first).opacity;
        expect(opacity(), 1);
        await tap(t, 'Kein Bild');
        expect(opacity(), lessThan(0.5), reason: 'blass, weil abgewählt');
        await tap(t, 'Foto aufnehmen');
        expect(find.byType(PublicPicture), findsNothing);
        expect(pictures(t), [(400, 300)], reason: 'das eigene, an derselben Stelle');
        await tap(t, 'Bild von Open Food Facts');
        expect([pictures(t), opacity()], [[(300, 400)], 1]);
        expect(loaded(), hasLength(1));
        await close(t);
      });

      testWidgets('ist es nicht zu sehen, bleiben die Wahl und das Einlagern möglich', (t) async {
        backend.publicImages[fresh] = jpeg(20);
        final slow = backend.slowReads['/$fresh.jpg'] = Completer();
        await open(t);
        await scan(t);
        final failed = find.textContaining('lässt sich gerade nicht anzeigen');
        expect(find.text('Bild wird geladen …'), findsOneWidget);
        final height = t.getSize(find.byType(PublicPicture)).height;
        await t.pump(PublicImages.timeout);
        await settle(t);
        expect(find.text('Bild wird geladen …'), findsNothing);
        expect(failed, findsOneWidget);
        expect(t.getSize(find.byType(PublicPicture)).height, height, reason: 'nichts verrutscht');
        expect(selected(t, 'Bild von Open Food Facts'), isTrue);

        slow.complete();
        backend.slowReads.clear();
        await tap(t, 'Noch einmal laden');
        expect(failed, findsNothing);
        expect(pictures(t), hasLength(1));

        // Ein Bild, das keins ist, und danach gleich einlagern.
        await tap(t, 'Neu beginnen');
        PublicImages.restart();
        final broken = Uint8List.fromList([0xFF, 0xD8, 0xFF, ...List.filled(50, 7)]);
        backend.publicImages[fresh] = broken;
        await scan(t);
        expect(failed, findsOneWidget);
        backend.publicImages[fresh] = jpeg(30);
        await tap(t, 'Noch einmal laden');
        expect(pictures(t), hasLength(1));
        await tap(t, 'Neu beginnen');
        PublicImages.restart();
        backend.slowReads['/$fresh.jpg'] = Completer();
        await scan(t);
        await tap(t, '1 Stück einlagern');
        expect(find.text('1 × Reis eingelagert'), findsOneWidget);
        expect(backend.images, {2: jpeg(30)}, reason: 'der Server holt es selbst');
        await close(t);
        await t.pump(PublicImages.timeout);
      });

      testWidgets('wer kein Bild setzen darf, für den lädt das Handy auch keins', (t) async {
        backend
          ..publicImages[fresh] = jpeg(20)
          ..admin = false;
        await AuthService().loadUser();
        await open(t);
        await scan(t);
        await tap(t, 'Neu beginnen');
        await tap(t, 'Auslagern');
        backend.admin = true;
        await AuthService().loadUser();
        await t.enterText(find.widgetWithText(TextField, 'EAN von Hand eingeben'), fresh);
        await t.testTextInput.receiveAction(TextInputAction.done);
        await settle(t);
        expect(backend.requests.where((r) => r.url.host == 'images.openfoodfacts.org'), isEmpty);
        await close(t);
      });

      testWidgets('eigenes Foto: die Kamera ist dafür frei, die Eingaben bleiben stehen', (t) async {
        backend.publicImages[fresh] = jpeg(20);
        var color = 120, openDuringShot = -1;
        photograph(t, () {
          if (shots.length == 1) return null; // abgebrochen
          openDuringShot = hw.openNow;
          for (final s in [
            AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused, //
            AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed,
          ]) {
            t.binding.handleAppLifecycleStateChanged(s);
          }
          return (File('${folder.path}/foto.jpg')..writeAsBytesSync(jpeg(color += 10))).path;
        });
        await open(t);
        await scan(t);
        await t.enterText(find.widgetWithText(TextField, 'Produkt'), 'Duftreis');
        await settle(t); // Das Feld rückt sich erst selbst ins Bild.
        await tap(t, 'Foto aufnehmen');
        expect(selected(t, 'Bild von Open Food Facts'), isTrue, reason: 'abgebrochen');
        await tap(t, 'Foto aufnehmen');
        await tap(t, 'Neu aufnehmen');
        expect([shots.length, openDuringShot], [3, 0]);
        expect(selected(t, 'Eigenes Foto'), isTrue);
        expect(File('${folder.path}/foto.jpg').existsSync(), isFalse);
        expect(find.text('Duftreis'), findsOneWidget);
        await tap(t, '1 Stück einlagern');
        expect(find.text('1 × Duftreis eingelagert'), findsOneWidget);
        expect(backend.images[2], jpeg(140), reason: 'das zweite Foto');
        expect(changes(2), ['image']);
        expect(kept(), isEmpty);
        expect(hw.openNow, 1, reason: 'bereit für den nächsten Artikel');
        await close(t);
      });

      testWidgets('das eigene Foto vor dem Einlagern zuschneiden', (t) async {
        photograph(t, photoFile);
        await open(t);
        await scan(t);
        expect(find.text('Zuschneiden'), findsNothing);
        await tap(t, 'Foto aufnehmen');
        await cropToRightHalf(t);
        expect(pictures(t), [(200, 300)], reason: 'so steht es auch in der Vorschau');
        await cropToRightHalf(t);
        expect(pictures(t), [(200, 300)], reason: 'wieder vom ganzen Foto aus');
        await tap(t, '1 Stück einlagern');
        expect(img.decodeImage(backend.images[2]!)!.width, closeTo(200, 2));
        expect(kept(), isEmpty);
        await close(t);
      });

      testWidgets('ohne Bild, ohne Rechte oder mit altem Server geht keins an den Server', (t) async {
        backend.publicImages[fresh] = jpeg(20);
        await open(t);
        await scan(t);
        await tap(t, 'Kein Bild');
        await tap(t, '1 Stück einlagern');
        expect(backend.products, hasLength(2));
        for (final (version, admin) in [('1.0.4', false), ('1.0.3', true)]) {
          backend
            ..products.removeWhere((p) => p['barcode'] == fresh)
            ..version = version
            ..admin = admin;
          await AuthService().loadUser();
          await scan(t);
          expect(find.text('Produktbild'), findsNothing, reason: '$version, Administrator: $admin');
          await tap(t, '1 Stück einlagern');
        }
        expect(backend.inventory, hasLength(3));
        expect([...changes(1), ...changes(2)], isEmpty);
        await close(t);
      });

      testWidgets('der Hinweis auf ein fehlendes Bild besteht aus ganzen Sätzen', (t) async {
        backend.publicImages[fresh] = jpeg(20);
        await open(t);
        await scan(t);
        backend.publicImages.clear();
        await tap(t, '1 Stück einlagern');
        expect(find.textContaining('hat kein Bild zu diesem Produkt. Du kannst'), findsOneWidget);
        await close(t);
      });

      testWidgets('scheitert das Bild, bleibt es eingelagert und lässt sich nachholen', (t) async {
        photograph(t, photoFile);
        await open(t);
        for (final again in [true, false]) {
          final code = again ? fresh : next, name = again ? 'Reis' : 'Nudeln', id = again ? 2 : 3;
          backend.answers['/products/$id/image'] = (500, {'detail': 'Die Platte ist voll.'});
          await scan(t, code);
          await tap(t, 'Foto aufnehmen');
          await tap(t, '1 Stück einlagern');
          expect(find.text('1 × $name eingelagert'), findsOneWidget);
          final note = find.textContaining('„$name“ ist eingelagert, aber das Bild fehlt: Die Platte ist voll.');
          expect(note, findsOneWidget);
          expect(find.textContaining('Optionen → Produkte'), findsOneWidget);
          expect(kept(), hasLength(1));
          backend.answers.clear();
          await tap(t, again ? 'Bild noch einmal senden' : 'Ohne Bild weiter');
          expect(note, findsNothing);
          expect([backend.images.containsKey(id), kept()], [again, isEmpty]);
        }
        expect(backend.sent('POST', '/inventory'), hasLength(2));
        expect(backend.inventory, hasLength(2));
        await close(t);
      });

      for (final (width, font) in [(320.0, 1.3), (360.0, 1.5), (360.0, 1.8), (411.0, 2.0)]) {
        testWidgets('die Auswahl ist ganz zu lesen, Breite $width, Schrift $font', (t) async {
          t.view
            ..physicalSize = Size(width, 700)
            ..devicePixelRatio = 1;
          t.platformDispatcher.textScaleFactorTestValue = font;
          addTearDown(t.view.reset);
          addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
          backend.publicImages[fresh] = jpeg(20);
          await open(t);
          await scan(t);
          for (final label in ['Bild von Open Food Facts', 'Foto aufnehmen', 'Kein Bild']) {
            final text = t.renderObject<RenderParagraph>(find.text(label));
            final lines = text.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: label.length));
            expect(lines.last.bottom, lessThanOrEqualTo(text.size.height + 1), reason: '„$label“ ist abgeschnitten');
          }
          await close(t);
        });
      }

      testWidgets('passt auch bei großer Schrift auf ein schmales Handy', (t) async {
        t.view
          ..physicalSize = const Size(320, 640)
          ..devicePixelRatio = 1;
        t.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(t.view.reset);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        photograph(t, photoFile);
        backend
          ..publicImages[fresh] = jpeg(20)
          ..answers['/products/2/image'] = (500, {'detail': 'Die Platte ist voll.'});
        await open(t);
        await scan(t);
        for (final label in ['Bild von Open Food Facts', 'Foto aufnehmen', 'Kein Bild']) {
          final text = t.renderObject<RenderParagraph>(find.text(label));
          final boxes = text.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: label.length));
          expect(boxes.every((b) => b.right <= text.size.width + 1), isTrue, reason: '„$label“ ist abgeschnitten');
          expect(text.didExceedMaxLines, isFalse, reason: label);
        }
        await tap(t, 'Foto aufnehmen');
        expect(find.text('Neu aufnehmen'), findsOneWidget);
        await tap(t, '1 Stück einlagern');
        expect(find.textContaining('aber das Bild fehlt'), findsOneWidget);
        await close(t);
      });

      /// Die ganze App, mit der Seite „Scannen“ offen.
      Future<void> openApp(WidgetTester t, [Widget? app]) async {
        ScanPage.createEngine = () => ScanEngine(camera: ScanCamera(hw.create), recognizer: ocr);
        addTearDown(() => ScanPage.createEngine = ScanEngine.new);
        t.view
          ..physicalSize = const Size(1080, 2094)
          ..devicePixelRatio = 3;
        addTearDown(t.view.reset);
        await t.pumpWidget(app ?? MaterialApp(home: MainNavigation(onLogout: () {})));
        await settle(t);
        if (app == null) await tap(t, 'Scannen');
      }

      for (final own in [true, false]) {
        testWidgets('danach ist es unter „Bestand“ zu sehen, ${own ? 'eigenes Foto' : 'von Open Food Facts'}', (t) async {
          photograph(t, photoFile);
          if (!own) backend.publicImages[fresh] = jpeg(20);
          File('${ImageQueue.folder!.path}/übrig').createSync(recursive: true);
          await openApp(t);
          expect(kept(), isEmpty, reason: 'beim Start aufgeräumt');
          await scan(t);
          if (own) await tap(t, 'Foto aufnehmen');
          await tap(t, '1 Stück einlagern');
          await settle(t);
          expect(backend.images.keys, [2]);
          await tap(t, 'Bestand');
          expect(find.text('Reis'), findsOneWidget);
          expect(pictures(t), hasLength(1));
          await close(t);
        });
      }

      testWidgets('eine schon offene Bestandsliste zeigt es, sobald es da ist', (t) async {
        backend.publicImages[fresh] = jpeg(20);
        final slow = backend.slowReads['/products/2'] = Completer();
        await openApp(t);
        await scan(t);
        await tap(t, '1 Stück einlagern');
        await tap(t, 'Bestand');
        expect([find.text('Reis').evaluate().length, pictures(t)], [1, isEmpty]);
        slow.complete();
        await settle(t);
        expect(pictures(t), hasLength(1));
        await close(t);
      });

      testWidgets('eine schon offene Produktliste zeigt es, sobald es da ist', (t) async {
        backend.publicImages[fresh] = jpeg(20);
        final slow = backend.slowReads['/products/2'] = Completer();
        await openApp(t);
        await scan(t);
        await tap(t, '1 Stück einlagern');
        await tap(t, 'Optionen');
        await tap(t, 'Produkte');
        expect([find.text('Reis').evaluate().length, pictures(t)], [1, isEmpty]);
        slow.complete();
        await settle(t);
        expect(pictures(t), hasLength(1));
        await close(t);
      });

      test('auf dem Handy gilt der neue Bildstand, auch wenn sonst nichts anders ist', () async {
        await OfflineCache.refresh();
        expect(await OfflineCache.readImageVersions(), isEmpty);
        backend.setImage(1, jpeg(20));
        await OfflineCache.remember((await ScanService().lookup(code)).product!);
        final first = (await OfflineCache.readImageVersions())[1];
        expect(first, isNotNull);
        backend.setImage(1, jpeg(90));
        // Die Antwort auf das Hochladen ging verloren: Das Bild ist schon da.
        await ImageQueue().add(ImageJob(id: 'bild', server: home, productId: 1, title: 'Tee', photo: 'weg'));
        await ImageQueue().flush();
        expect(changes(1), isEmpty);
        expect((await OfflineCache.readImageVersions())[1], isNot(first));
      });

      testWidgets('nach einem Start ohne Verbindung haben Administratoren die Auswahl auch', (t) async {
        photograph(t, photoFile);
        await t.runAsync(OfflineCache.refresh);
        for (final admin in [false, true]) {
          // Anmelden, dann die App ohne Verbindung neu starten.
          backend
            ..admin = admin
            ..offline = false;
          await AuthService().login('test', 'geheim');
          FoodStockApiClient().clearAccessToken();
          AuthService.user.value = null;
          backend.offline = true;
          await openApp(t, FoodStockApp(key: UniqueKey()));
          await tap(t, 'Ohne Verbindung weiter');
          await tap(t, 'Scannen');
          await scan(t);
          expect(AuthService.isAdmin, isFalse, reason: 'alles andere bleibt verborgen');
          expect(find.text('Foto aufnehmen'), admin ? findsOneWidget : findsNothing);
        }
        await t.enterText(find.widgetWithText(TextField, 'Produkt'), 'Reis');
        await settle(t);
        await tap(t, 'Foto aufnehmen');
        await tap(t, '1 Stück einlagern');
        expect(kept(), hasLength(1));
        backend.offline = false;
        unawaited(Outbox().flush());
        await settle(t);
        expect([backend.images.keys, kept()], [[2], isEmpty]);

        await AuthService().logout();
        FoodStockApiClient().setAccessToken('andere');
        expect(AuthService.isProbablyAdmin, isFalse, reason: 'abgemeldet');
        await close(t);
      });

      testWidgets('dauert ein Bild zu lange, kommt das nächste dran und keine Buchung wartet', (t) async {
        backend.publicImages.addAll({fresh: jpeg(20), next: jpeg(90)});
        final never = Completer<void>(), inner = FoodStockApiClient().httpClient;
        FoodStockApiClient().httpClient = Slow(inner, (path) => path == '/products/2/image/external' ? never.future : null);
        await open(t);
        for (final c in [fresh, next]) {
          await scan(t, c);
          await tap(t, '1 Stück einlagern');
        }
        expect(backend.images, isEmpty);
        await t.pump(ProductImages.timeout);
        await settle(t);
        expect(backend.images.keys, [3]);
        expect(ImageQueue().waiting.single.productId, 2);
        expect(find.text('1 Produktbild wird gespeichert, sobald der Server erreichbar ist.'), findsOneWidget);

        // Noch einmal zu lange, ohne dass danach ein anderes Bild drankommt.
        unawaited(ImageQueue().flush());
        await settle(t);
        await t.pump(ProductImages.timeout);
        await settle(t);
        expect(ImageQueue().waiting, hasLength(1));
        expect(FoodStockApiClient().reachable, isTrue);
        final before = backend.inventory.length;
        await scan(t, code);
        await tap(t, '1 Stück einlagern');
        expect(find.text('1 × Tee eingelagert'), findsOneWidget, reason: 'wartet nicht auf dem Handy');
        expect(backend.inventory, hasLength(before + 1));
        await close(t);
        await t.pump(ProductImages.timeout); // der nächste Versuch mit dem Bild
      });

      test('ohne Verbindung wird nicht für jedes Bild einzeln gewartet', () async {
        backend
          ..addProduct(fresh, 'Reis')
          ..offline = true;
        for (final id in [1, 2]) {
          await ImageQueue().add(ImageJob(id: '$id', server: home, productId: id, title: '$id'));
        }
        await ImageQueue().flush();
        backend.requests.clear();
        await ImageQueue().flush();
        expect(backend.requests.map((r) => r.url.path).toSet(), {'/products/1'});
        expect(ImageQueue().waiting, hasLength(2));
      });

      testWidgets('war es kein Administrator, versucht es der nächste von selbst', (t) async {
        backend
          ..admin = false
          ..addProduct(fresh, 'Reis');
        final photo = await t.runAsync(() => ImageQueue.keepPhoto(jpeg(120)));
        await open(t);
        Future<void> wait() => settle(t);
        unawaited(ImageQueue().add(ImageJob(id: 'a', server: home, productId: 2, title: 'Reis', photo: photo)));
        await wait();
        expect(AuthService.isAdmin, isFalse, reason: 'die Rolle ist neu geladen');
        expect(find.textContaining('das Bild fehlt: Das dürfen nur Administratoren. Du kannst'), findsOneWidget);
        // Dieselbe Rolle noch einmal und andere Anfragen ändern daran nichts.
        unawaited(AuthService().loadUser());
        await wait();
        unawaited(FoodStockApiClient().getJson('/dashboard'));
        await wait();
        expect(changes(2), hasLength(1));
        // Auch nach einem Neustart.
        ImageQueue.restart();
        await t.pumpWidget(const SizedBox());
        backend.admin = true;
        unawaited(AuthService().loadUser());
        await wait();
        expect(backend.images, {2: jpeg(120)});
        expect(kept(), isEmpty);
        await close(t);
      });

      test('sagt der Server trotz Verbots weiter „Administrator“, fragt die App nicht endlos', () async {
        backend
          ..addProduct(fresh, 'Reis')
          ..answers['/products/2/image/external'] = (403, {'detail': 'Nein'});
        await ImageQueue().add(ImageJob(id: 'a', server: home, productId: 2, title: 'Reis'));
        for (var i = 0; i < 5; i++) {
          await ImageQueue().flush();
          await pumpEventQueue();
        }
        expect(changes(2).length, lessThan(3));
        expect(ImageQueue().failed, hasLength(1));
      });

      test('beim Start verschwinden nur Fotos, die zu nichts mehr gehören', () async {
        backend
          ..addProduct(fresh, 'Reis')
          ..answers['/products/2/image'] = (500, {'detail': 'Die Platte ist voll.'});
        final failed = await ImageQueue.keepPhoto(jpeg(1)), lost = await ImageQueue.keepPhoto(jpeg(2));
        await ImageQueue().add(ImageJob(id: 'a', server: home, productId: 2, title: 'Reis', photo: failed));
        await ImageQueue().flush();
        backend.offline = true;
        final booking = PendingBooking(
            server: home, createdAt: DateTime.now(), addId: 'b', barcode: next, name: 'Nudeln', quantity: 1, //
            photoBytes: jpeg(3));
        await Outbox().book(booking);
        Set<String> names() => {for (final f in kept()) f.uri.pathSegments.last};
        Future<void> start() async {
          SharedPreferences.resetStatic();
          ImageQueue.restart();
          Outbox.restart();
        }

        await Outbox().cleanUp();
        expect(names(), {failed, lost, booking.photo}, reason: 'gerade erst aufgenommen');
        // Ist eine der Listen nicht lesbar, bleibt alles, auch bei späteren Starts.
        for (final key in ['outbox', 'new_product_images']) {
          final before = (await SharedPreferences.getInstance()).getString(key)!;
          await (await SharedPreferences.getInstance()).setString(key, '[{"kaputt":');
          for (var i = 0; i < 2; i++) {
            await start();
            await Outbox().cleanUp();
            expect(names(), {failed, lost, booking.photo}, reason: key);
            await (await SharedPreferences.getInstance()).setString(key, before);
          }
          await (await SharedPreferences.getInstance()).remove('${key}_beschaedigt');
        }
        await start();
        await Outbox().cleanUp();
        expect(names(), {failed, booking.photo});
      });

      testWidgets('zweimal schnell getippt bucht einmal und legt ein Foto ab', (t) async {
        final shot = Completer<String?>();
        photograph(t, () => shot.future);
        await open(t);
        await scan(t);
        final store = find.text('1 Stück einlagern');
        await t.ensureVisible(find.text('Foto aufnehmen'));
        await t.pump();
        await t.tap(find.text('Foto aufnehmen'));
        await t.tap(find.text('Foto aufnehmen'));
        await settle(t);
        expect(shots, hasLength(1));
        expect(t.widget<FilledButton>(find.ancestor(of: store, matching: find.bySubtype<FilledButton>())).onPressed, isNull,
            reason: 'die Kamera-App geht gerade auf');
        shot.complete(photoFile());
        await settle(t);
        backend.offline = true;
        await t.tap(store);
        await t.tap(store);
        await settle(t);
        expect([Outbox().waiting, kept()], [hasLength(1), hasLength(1)]);
        await close(t);
      });

      testWidgets('gibt es das Produkt inzwischen mit Bild, bleibt dieses', (t) async {
        photograph(t, photoFile);
        await open(t);
        await scan(t);
        await tap(t, 'Foto aufnehmen');
        backend
          ..addProduct(fresh, 'Basmatireis')
          ..setImage(2, jpeg(200));
        await tap(t, '1 Stück einlagern');
        expect(backend.inventory, hasLength(1));
        expect([backend.images[2], changes(2), kept()], [jpeg(200), isEmpty, isEmpty]);
        await close(t);
      });

      testWidgets('ohne Verbindung wartet das Foto mit, auch über einen Neustart', (t) async {
        photograph(t, photoFile);
        backend.publicImages[next] = jpeg(20);
        await open(t);
        await scan(t, next);
        backend.offline = true;
        await tap(t, '1 Stück einlagern');
        await scan(t);
        await t.enterText(find.widgetWithText(TextField, 'Produkt'), 'Reis');
        await tap(t, 'Foto aufnehmen');
        await tap(t, '1 Stück einlagern');
        expect(Outbox().waiting, hasLength(2));
        expect(kept(), hasLength(1));
        await close(t);

        ImageQueue.restart();
        Outbox.restart();
        backend.offline = false;
        // Die Buchungen kommen an, beim Bild ist die Verbindung wieder weg.
        backend.failFor = '/products/2/image/external';
        await t.runAsync(Outbox().flush);
        await settle(t);
        expect(Outbox().waiting, isEmpty);
        expect(backend.inventory, hasLength(2));
        await t.runAsync(() => FoodStockApiClient().getJson('/dashboard'));
        await settle(t);
        expect(backend.images, {2: jpeg(20), 3: jpeg(120)});
        expect(kept(), isEmpty);
      });

      testWidgets('ohne Verbindung nach Hause sucht die App selbst, und das Bild holt später der Server', (t) async {
        backend
          ..publicImages[fresh] = jpeg(20)
          ..world[fresh] = {'product_name': 'Reis', 'image_url': 'https://images.openfoodfacts.org/$fresh.jpg'};
        await ServerVersion.refresh();
        await open(t);
        backend
          ..offline = true
          ..internet = true;
        await scan(t);
        await t.scrollUntilVisible(row('Bild von Open Food Facts'), 200,
            scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first);
        await settle(t);
        expect(selected(t, 'Bild von Open Food Facts'), isTrue);
        expect(pictures(t), [(400, 300)], reason: 'es ist schon zu sehen');
        await tap(t, '1 Stück einlagern');
        expect(Outbox().waiting.single.name, 'Reis');
        backend.offline = false;
        Outbox().flush().ignore();
        await settle(t);
        expect(backend.images, {2: backend.publicImages[fresh]});
        expect(changes(2), ['image/external']);
        await close(t);
      });

      testWidgets('mit der verworfenen oder abgelehnten Buchung verschwindet auch die Datei', (t) async {
        photograph(t, photoFile);
        await open(t);
        await scan(t);
        await tap(t, 'Foto aufnehmen');
        backend.answers['/products'] = (422, {'detail': 'Name ist ungültig'});
        await tap(t, '1 Stück einlagern');
        expect(find.text('Name ist ungültig'), findsOneWidget);
        expect(kept(), isEmpty);
        expect(selected(t, 'Eigenes Foto'), isTrue, reason: 'für den nächsten Versuch noch da');
        backend
          ..answers.clear()
          ..offline = true;
        await tap(t, '1 Stück einlagern');
        expect(kept(), hasLength(1));
        await t.runAsync(() => Outbox().discard(Outbox().waiting.single));
        expect(kept(), isEmpty);
        await close(t);
      });

      testWidgets('ein anderer Server bekommt das Foto nicht', (t) async {
        photograph(t, photoFile);
        final slow = backend.slowReads['/products/2'] = Completer();
        await open(t);
        await scan(t);
        await tap(t, 'Foto aufnehmen');
        await tap(t, '1 Stück einlagern');
        await t.runAsync(() => ApiConfig.setBaseUrl('http://woanders:8002'));
        slow.complete();
        await settle(t);
        expect(changes(2), isEmpty);
        expect([...ImageQueue().waiting, ...ImageQueue().failed], isEmpty);
        expect(find.textContaining('Produktbilder warten auf die Adresse $home.'), findsOneWidget);
        await tap(t, 'Bilder verwerfen');
        await tap(t, 'Abbrechen');
        expect(kept(), hasLength(1));
        await t.runAsync(() => ApiConfig.setBaseUrl(home));
        unawaited(ImageQueue().flush());
        await settle(t);
        expect(changes(2), ['image']);

        // Ein weiteres, das der Nutzer verwirft.
        backend.offline = true;
        final photo = await t.runAsync(() => ImageQueue.keepPhoto(jpeg(7)));
        unawaited(ImageQueue().add(ImageJob(id: 'x', server: 'http://woanders:8002', productId: 9, title: 'X', photo: photo)));
        await settle(t);
        await tap(t, 'Bilder verwerfen');
        await tap(t, 'Verwerfen');
        expect([ImageQueue().elsewhere, kept()], [isEmpty, isEmpty]);
        await close(t);
      });
    });
  });
}
