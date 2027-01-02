import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/app_language.dart';
import 'camera_frame.dart';
import 'scan_camera.dart';

/// Kamera über das Paket `camera` (CameraX).
///
/// Es werden nur Vorschau und Bildstrom benutzt. `takePicture()` kommt bewusst
/// nicht vor: Auf Samsung-Geräten blieb die Aufnahme regelmäßig hängen. Ein
/// „Foto“ ist hier einfach das aktuelle Bild aus dem Strom.
class PluginCameraDriver implements CameraDriver {
  CameraController? _controller;
  bool _closed = false;
  double _minZoom = 1, _maxZoom = 1;

  @override
  bool hasLight = true;

  @override
  Future<bool> requestPermission() async => (await Permission.camera.request()).isGranted;

  @override
  Future<bool> hasPermission() => Permission.camera.isGranted;

  @override
  Future<void> open({required void Function(CameraFrame) onFrame, required void Function(String) onError}) async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) throw CameraException('noCamera', l10n.noCamera);
    hasLight = await askLight();
    if (_closed) return;
    final camera = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );
    final controller = CameraController(
      camera,
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.nv21,
    );
    _controller = controller;
    controller.addListener(() {
      if (!_closed && controller.value.hasError) onError(controller.value.errorDescription ?? l10n.cameraError);
    });
    await controller.initialize();
    if (_closed) return;
    _minZoom = await controller.getMinZoomLevel();
    _maxZoom = await controller.getMaxZoomLevel();
    if (_closed) return;
    await controller.startImageStream((image) {
      if (_closed) return;
      onFrame(CameraFrame(
        nv21: image.planes.first.bytes,
        width: image.width,
        height: image.height,
        rotation: camera.sensorOrientation,
      ));
    });
  }

  /// Die Gegenseite steht in `MainActivity.kt`. Im Zweifel true, dann bleibt der Knopf da.
  @visibleForTesting
  static Future<bool> askLight() async {
    try {
      return await const MethodChannel('foodstock/camera').invokeMethod<bool>('hasLight') ?? true;
    } catch (e) {
      debugPrint('Licht nicht bekannt: $e');
      return true;
    }
  }

  @override
  Future<void> close() async {
    _closed = true;
    final controller = _controller;
    _controller = null;
    if (controller == null) return;
    try {
      if (controller.value.isStreamingImages) await controller.stopImageStream();
    } finally {
      await controller.dispose();
    }
  }

  @override
  Future<void> setTorch(bool on) async => _controller?.setFlashMode(on ? FlashMode.torch : FlashMode.off);

  @override
  Future<void> setZoom(double factor) async =>
      _controller?.setZoomLevel(math.max(_minZoom, math.min(factor, _maxZoom)));

  @override
  Size get imageSize {
    final size = _controller?.value.previewSize;
    // Der Sensor meldet das Querformat, die App läuft nur im Hochformat.
    return size == null ? const Size(720, 1280) : Size(size.shortestSide, size.longestSide);
  }

  @override
  Widget buildPreview() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return const SizedBox.shrink();
    return CameraPreview(controller, key: ValueKey(controller.cameraId));
  }
}
