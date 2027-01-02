import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/ui/crop_photo_page.dart';
import 'package:foodstockmobile/ui/widgets/server_address.dart';
import 'package:image/image.dart' as img;

/// Vier Viertel: rot, grün, blau und gelb, von links oben nach rechts unten.
img.Image quarters([int width = 400, int height = 300]) {
  final image = img.Image(width: width, height: height);
  for (final p in image) {
    final right = p.x >= width / 2, low = p.y >= height / 2;
    p.setRgb(low == right ? 250 : 0, right ? 250 : 0, low && !right ? 250 : 0);
  }
  return image;
}

String colour(img.Image image, double x, double y) {
  final p = image.getPixel((x * (image.width - 1)).round(), (y * (image.height - 1)).round());
  return switch ((p.r > 125, p.g > 125, p.b > 125)) {
    (true, false, false) => 'rot', (false, true, false) => 'grün', //
    (false, false, true) => 'blau', (true, true, false) => 'gelb', final other => '$other',
  };
}

void main() {
  group('Ausschneiden', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('genau der Ausschnitt, in voller Auflösung', () async {
      final cut = img.decodeImage(await cutOut(img.encodeJpg(quarters()), const Rect.fromLTRB(0.5, 0, 1, 0.5)))!;
      expect([cut.width, cut.height], [200, 150]);
      for (final (x, y) in [(0.05, 0.05), (0.95, 0.05), (0.05, 0.95), (0.95, 0.95)]) {
        expect(colour(cut, x, y), 'grün');
      }
    });

    test('ein gedreht gespeichertes Foto wird aufrecht geschnitten und verrät den Ort nicht mehr', () async {
      final photo = quarters()
        ..exif.imageIfd.orientation = 6 // im Uhrzeigersinn zu drehen: links oben liegt dann blau
        ..exif.gpsIfd['GPSLatitudeRef'] = img.IfdValueAscii('N');
      final bytes = img.encodeJpg(photo);
      expect(img.decodeJpg(bytes)!.exif.gpsIfd.isEmpty, isFalse);
      final cut = img.decodeJpg(await cutOut(bytes, const Rect.fromLTRB(0, 0, 0.5, 0.5)))!;
      expect([cut.width, cut.height], [150, 200]);
      expect(colour(cut, 0.5, 0.5), 'blau');
      expect(cut.exif.gpsIfd.isEmpty, isTrue);
      expect(cut.exif.imageIfd.hasOrientation, isFalse);
    });

    test('durchsichtige Bilder bleiben durchsichtig', () async {
      final clear = img.Image(width: 40, height: 40, numChannels: 4);
      final cut = img.decodeImage(await cutOut(img.encodePng(clear), const Rect.fromLTRB(0, 0, 0.5, 0.5)))!;
      expect([cut.width, cut.getPixel(5, 5).a], [20, 0]);
    });

    test('ein graues Bild bleibt grau', () async {
      final grey = img.fill(img.Image(width: 40, height: 40, numChannels: 1), color: img.ColorUint8.rgb(120, 120, 120));
      final p = img.decodeImage(await cutOut(img.encodePng(grey), const Rect.fromLTRB(0, 0, 0.5, 0.5)))!.getPixel(5, 5);
      expect([p.r, p.g, p.b], everyElement(closeTo(120, 3)));
    });
  });

  group('Seite', () {
    late Future<Uint8List?> result;

    Future<void> settle(WidgetTester t) async {
      for (var i = 0, quiet = 0; quiet < 10 && i < 500; i++) {
        quiet = find.byWidgetPredicate((w) => w is ProgressIndicator).evaluate().isEmpty ? quiet + 1 : 0;
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 4)));
        await t.pump(const Duration(milliseconds: 50));
      }
    }

    Future<void> open(WidgetTester t, Uint8List photo) async {
      t.view
        ..physicalSize = const Size(1080, 2094)
        ..devicePixelRatio = 3;
      addTearDown(t.view.reset);
      late BuildContext context;
      await t.pumpWidget(MaterialApp(key: UniqueKey(), home: Builder(builder: (c) {
        context = c;
        return const Scaffold(body: Text('darunter'));
      })));
      result = cropPhoto(context, photo);
      await settle(t);
    }

    Rect photo(WidgetTester t) => t.getRect(find.byType(RawImage));
    bool on(WidgetTester t, String label) => t.widget<ButtonStyleButton>(find.ancestor(of: find.text(label), matching: find.byWidgetPredicate((w) => w is ButtonStyleButton))).onPressed != null;

    Future<img.Image> cut(WidgetTester t) async {
      await t.tap(find.text('Zuschneiden'));
      await settle(t);
      expect(find.byType(CropPhotoPage), findsNothing);
      return img.decodeImage((await result)!)!;
    }

    testWidgets('an einer Ecke ziehen', (t) async {
      await open(t, img.encodeJpg(quarters()));
      expect([on(t, 'Zuschneiden'), on(t, 'Ganzes Bild')], [false, false], reason: 'noch ist alles ausgewählt');
      final r = photo(t);
      expect(r.width / r.height, closeTo(4 / 3, 0.01), reason: 'nicht verzerrt');
      expect(r.left, greaterThanOrEqualTo(32), reason: 'neben der Zurück-Geste');
      await t.dragFrom(r.topLeft, Offset(r.width / 2, r.height / 2));
      await t.pump();
      final done = await cut(t);
      expect([done.width, done.height], [closeTo(200, 2), closeTo(150, 2)]);
      expect(colour(done, 0.1, 0.1), 'gelb');
    });

    testWidgets('an einem Rand ziehen, dann den Rahmen verschieben, nie über das Foto hinaus', (t) async {
      await open(t, img.encodeJpg(quarters()));
      final r = photo(t);
      await t.dragFrom(r.centerRight, Offset(-r.width / 2, 40));
      await t.dragFrom(r.bottomCenter - Offset(r.width / 4, 0), Offset(0, -r.height / 2));
      await t.dragFrom(r.topLeft + Offset(r.width / 4, r.height / 4), const Offset(2000, 0));
      await t.pump();
      final done = await cut(t);
      expect([done.width, done.height], [closeTo(200, 2), closeTo(150, 2)]);
      expect([colour(done, 0.1, 0.1), colour(done, 0.9, 0.9)], ['grün', 'grün']);
    });

    testWidgets('der Rahmen bleibt groß genug zum Anfassen', (t) async {
      await open(t, img.encodeJpg(quarters()));
      final r = photo(t);
      await t.dragFrom(r.topLeft, const Offset(3000, 3000));
      await t.pump();
      final done = await cut(t);
      expect([done.width, done.height], [closeTo(40, 1), closeTo(30, 1)]);
      expect(colour(done, 0.5, 0.5), 'gelb');
    });

    testWidgets('ein kleiner Rahmen lässt sich in der Mitte verschieben', (t) async {
      await open(t, img.encodeJpg(quarters()));
      final r = photo(t), small = Offset(r.width * 0.85, r.height * 0.85);
      await t.dragFrom(r.topLeft, small);
      await t.dragFrom(r.bottomRight - (r.bottomRight - r.topLeft - small) / 2, -small);
      await t.pump();
      final done = await cut(t);
      expect([done.width, done.height], [closeTo(60, 2), closeTo(45, 2)]);
      expect(colour(done, 0.5, 0.5), 'rot');
    });

    testWidgets('ein zweiter Finger lässt den Rahmen nicht springen', (t) async {
      await open(t, img.encodeJpg(quarters()));
      final r = photo(t);
      final one = await t.startGesture(r.topLeft);
      await one.moveBy(const Offset(40, 40));
      final two = await t.startGesture(r.bottomRight - const Offset(60, 60), pointer: 7);
      await two.moveBy(const Offset(-5, -5));
      await two.up();
      await one.up();
      await t.pump();
      final done = await cut(t);
      expect(done.width, closeTo(400 * (1 - 38 / r.width), 400 * 12 / r.width));
    });

    testWidgets('zweimal getippt oder gleich „Zurück“: Die Seite darunter bleibt offen', (t) async {
      for (final back in [false, true]) {
        await open(t, img.encodeJpg(quarters()));
        final r = photo(t);
        await t.dragFrom(r.topLeft, const Offset(80, 80));
        await t.pump();
        await t.tap(find.text('Zuschneiden'));
        if (back) {
          await t.pump();
          await t.pageBack();
          await t.pump();
          await t.pump(const Duration(milliseconds: 50));
          expect(find.byType(CropPhotoPage), findsOneWidget, reason: 'noch zu sehen');
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1500)));
        } else {
          await t.tap(find.text('Zuschneiden'));
        }
        await settle(t);
        expect(find.byType(CropPhotoPage), findsNothing);
        expect(find.text('darunter'), findsOneWidget);
        expect(await result, back ? isNull : isNotNull);
      }
    });

    testWidgets('„Ganzes Bild“ und Zurück ändern nichts', (t) async {
      await open(t, img.encodeJpg(quarters()));
      final r = photo(t);
      await t.dragFrom(r.topLeft, const Offset(80, 80));
      await t.pump();
      expect(on(t, 'Zuschneiden'), isTrue);
      await t.tap(find.text('Ganzes Bild'));
      await t.pump();
      expect(on(t, 'Zuschneiden'), isFalse);
      await t.pageBack();
      await settle(t);
      expect(await result, isNull);
    });

    testWidgets('ein kaputtes Foto gibt eine Meldung statt eines Absturzes', (t) async {
      await open(t, Uint8List.fromList([0xFF, 0xD8, 0xFF, ...List.filled(50, 7)]));
      expect(find.widgetWithText(MessageBox, 'Das Bild lässt sich nicht zuschneiden.'), findsOneWidget);
      expect(on(t, 'Zuschneiden'), isFalse);
      expect(t.takeException(), isNull);
    });
  });
}
