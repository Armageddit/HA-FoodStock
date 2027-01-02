import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:foodstockmobile/scan/barcode_vote.dart';
import 'package:foodstockmobile/scan/camera_frame.dart';
import 'package:foodstockmobile/scan/frame_recognizer.dart';
import 'package:foodstockmobile/scan/scan_camera.dart';
import 'package:foodstockmobile/scan/still_watch.dart';

final blankFrame = CameraFrame(nv21: Uint8List(80 * 160 * 3 ~/ 2), width: 160, height: 80, rotation: 90);

/// Nachgebaute Hardware: merkt sich, ob je zwei Kameras gleichzeitig offen waren.
class FakeHardware {
  int opened = 0, openNow = 0, maxOpen = 0;
  bool failOpen = false, hangOpen = false, denied = false;
  Duration permissionDelay = Duration.zero;

  /// Wie oft Android gefragt wurde, und was nach jeder Antwort noch geschieht.
  int requests = 0;
  void Function()? afterRequest;
  FakeDriver? current;
  CameraFrame picture = blankFrame;
  bool light = true;

  CameraDriver create() => current = FakeDriver(this);
  void frame([CameraFrame? frame]) => current!._onFrame?.call(frame ?? picture);
}

class FakeDriver implements CameraDriver {
  FakeDriver(this.hardware);
  final FakeHardware hardware;
  void Function(CameraFrame)? _onFrame;
  void Function(String)? fail;
  bool _open = false;
  bool torch = false;
  double zoom = 1;

  @override
  Future<bool> requestPermission() async {
    hardware.requests++;
    if (hardware.permissionDelay > Duration.zero) await Future<void>.delayed(hardware.permissionDelay);
    final after = hardware.afterRequest;
    if (after != null) Timer(const Duration(milliseconds: 1), after);
    return !hardware.denied;
  }

  @override
  Future<bool> hasPermission() async => !hardware.denied;

  @override
  Future<void> open({required void Function(CameraFrame) onFrame, required void Function(String) onError}) async {
    if (hardware.hangOpen) return Completer<void>().future;
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (hardware.failOpen) throw Exception('belegt');
    hardware.opened++;
    hardware.openNow++;
    if (hardware.openNow > hardware.maxOpen) hardware.maxOpen = hardware.openNow;
    _open = true;
    _onFrame = onFrame;
    fail = onError;
  }

  @override
  Future<void> close() async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (_open) hardware.openNow--;
    _open = false;
  }

  @override
  bool get hasLight => hardware.light;
  @override
  Future<void> setTorch(bool on) async => torch = on;
  @override
  Future<void> setZoom(double factor) async => zoom = factor;
  @override
  Size get imageSize => const Size(720, 1280);
  @override
  Widget buildPreview() => const ColoredBox(color: Color(0xFF444444), key: ValueKey('preview'));
}

class FakeRecognizer implements FrameRecognizer {
  String? nextBarcode; // liegt in der Bildmitte
  List<BarcodeHit>? nextHits;
  String nextText = '';
  String? filteredText; // was nur mit einem Filter für Punktschrift zu lesen ist
  final nextTexts = <String>[]; // der Reihe nach, geht [nextText] und [filteredText] vor
  List<Spot> nextSpots = const [];
  bool hang = false;
  int calls = 0;
  final frames = <CameraFrame>[]; // alle gelesenen Bilder
  Duration slow = Duration.zero;

  Future<T> _answer<T>(T value) {
    calls++;
    return hang ? Completer<T>().future : Future.value(value);
  }

  @override
  Future<List<BarcodeHit>> barcodes(CameraFrame frame) async {
    if (slow > Duration.zero) await Future<void>.delayed(slow);
    return _answer(
        nextHits ?? [if (nextBarcode != null) BarcodeHit(nextBarcode!, const Rect.fromLTRB(0.3, 0.4, 0.7, 0.6))]);
  }

  @override
  Future<({String text, List<Spot> spots})> text(CameraFrame frame) async {
    frames.add(frame);
    if (slow > Duration.zero) await Future<void>.delayed(slow);
    final text = nextTexts.isNotEmpty
        ? nextTexts.removeAt(0)
        : frame.scaleX == 1 && frame.scaleY == 1 ? nextText : filteredText ?? nextText;
    return _answer((text: text, spots: nextSpots));
  }

  @override
  Future<String> textFromFile(String path) => _answer(nextText);
  @override
  Future<void> close() async {}
}
