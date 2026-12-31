import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:foodstockmobile/scan/camera_frame.dart';
import 'package:foodstockmobile/scan/frame_recognizer.dart';
import 'package:foodstockmobile/scan/scan_camera.dart';

final blankFrame = CameraFrame(nv21: Uint8List(80 * 160 * 3 ~/ 2), width: 160, height: 80, rotation: 90);

/// Nachgebaute Hardware: merkt sich, ob je zwei Kameras gleichzeitig offen waren.
class FakeHardware {
  int opened = 0, openNow = 0, maxOpen = 0;
  bool failOpen = false, hangOpen = false, denied = false;
  Duration permissionDelay = Duration.zero;
  FakeDriver? current;

  CameraDriver create() => current = FakeDriver(this);
  void frame() => current!._onFrame?.call(blankFrame);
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
    if (hardware.permissionDelay > Duration.zero) await Future<void>.delayed(hardware.permissionDelay);
    return !hardware.denied;
  }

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
  Future<void> setTorch(bool on) async => torch = on;
  @override
  Future<void> setZoom(double factor) async => zoom = factor;
  @override
  Size get imageSize => const Size(720, 1280);
  @override
  Widget buildPreview() => const ColoredBox(color: Color(0xFF444444), key: ValueKey('preview'));
}

class FakeRecognizer implements FrameRecognizer {
  String? nextBarcode;
  String nextText = '';
  bool hang = false;
  int calls = 0;

  Future<T> _answer<T>(T value) {
    calls++;
    return hang ? Completer<T>().future : Future.value(value);
  }

  @override
  Future<String?> barcode(CameraFrame frame) => _answer(nextBarcode);
  @override
  Future<String> text(CameraFrame frame) => _answer(nextText);
  @override
  Future<String> textFromFile(String path) => _answer(nextText);
  @override
  Future<void> close() async {}
}
