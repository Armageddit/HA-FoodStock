import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/scan/plugin_camera_driver.dart';
import 'package:foodstockmobile/scan/scan_camera.dart';
import 'package:foodstockmobile/scan/scan_engine.dart';
import 'package:foodstockmobile/ui/widgets/camera_pane.dart';

import 'fakes.dart';

void main() {
  for (final light in [true, false]) {
    testWidgets(light ? 'mit Blitz lässt sich das Licht einschalten' : 'ohne Blitz fehlt der Knopf dafür', (t) async {
      final hardware = FakeHardware()..light = light;
      final engine = ScanEngine(camera: ScanCamera(hardware.create), recognizer: FakeRecognizer());
      await t.pumpWidget(MaterialApp(home: Scaffold(body: CameraPane(engine: engine, label: 'Barcode'))));
      engine.camera.start();
      await t.pump(const Duration(milliseconds: 200));
      await t.pump();
      expect(find.byTooltip('Zoom'), findsOneWidget, reason: 'die Kamera läuft');
      expect(find.byTooltip('Licht an'), light ? findsOneWidget : findsNothing);
      if (light) {
        await t.tap(find.byTooltip('Licht an'));
        await t.pump();
        expect([hardware.current!.torch, find.byTooltip('Licht aus').evaluate().length], [true, 1]);
      }
      await t.pumpWidget(const SizedBox());
      engine.camera.stop();
      await t.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('Android sagt, ob es einen Blitz gibt, im Zweifel bleibt der Knopf', (t) async {
    const channel = MethodChannel('foodstock/camera');
    final calls = t.binding.defaultBinaryMessenger;
    addTearDown(() => calls.setMockMethodCallHandler(channel, null));
    for (final answer in [true, false]) {
      calls.setMockMethodCallHandler(channel, (call) async => call.method == 'hasLight' ? answer : null);
      expect(await PluginCameraDriver.askLight(), answer);
    }
    calls.setMockMethodCallHandler(channel, (_) async => throw PlatformException(code: 'kaputt'));
    expect(await PluginCameraDriver.askLight(), isTrue);
  });
}
