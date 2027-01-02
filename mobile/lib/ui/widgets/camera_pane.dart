import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/app_language.dart';
import '../../scan/barcode_vote.dart';
import '../../scan/camera_frame.dart';
import '../../scan/scan_camera.dart';
import '../../scan/scan_engine.dart';
import 'barcode_marks.dart';

/// Kameravorschau mit Zielrahmen, Licht und Zoom. Ausgewertet wird genau das,
/// was im Rahmen zu sehen ist. Stehen mehrere Barcodes zur Wahl, sind sie markiert.
class CameraPane extends StatelessWidget {
  final ScanEngine engine;
  final String label;

  /// Höhe des Zielrahmens. Ohne Angabe zählt fast das ganze Bild, eine Linie
  /// zeigt dann die Mitte.
  final double? windowHeight;
  const CameraPane({super.key, required this.engine, required this.label, this.windowHeight});

  @override
  Widget build(BuildContext context) {
    final camera = engine.camera;
    return ColoredBox(
      color: Colors.black,
      child: ListenableBuilder(
        listenable: camera,
        builder: (context, _) => switch (camera.status) {
          CameraStatus.running => _preview(camera),
          CameraStatus.denied => _Notice(
              text: l10n.cameraDenied,
              action: l10n.openSettings,
              onPressed: openAppSettings,
            ),
          CameraStatus.error => _Notice(
              text: camera.error ?? l10n.cameraError,
              action: l10n.restartCamera,
              onPressed: camera.start,
            ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }

  Widget _preview(ScanCamera camera) {
    final driver = camera.driver!;
    return LayoutBuilder(builder: (context, constraints) {
      final view = constraints.biggest;
      final height = windowHeight;
      final window = height == null
          ? (Offset.zero & view).deflate(8)
          : Rect.fromCenter(center: view.center(Offset.zero), width: view.width - 16, height: height);
      engine.area = frameAreaFor(window: window, view: view, image: driver.imageSize);
      return Stack(
        fit: StackFit.expand,
        children: [
          ClipRect(
            child: FittedBox(
              fit: BoxFit.cover,
              child: SizedBox.fromSize(size: driver.imageSize, child: driver.buildPreview()),
            ),
          ),
          CustomPaint(painter: _WindowPainter(window, aim: height == null)),
          BarcodeMarks(engine: engine, view: view, image: driver.imageSize),
          Positioned(
            top: 12,
            left: 16,
            right: 16,
            // Ein Barcode dahinter bleibt antippbar.
            child: IgnorePointer(
              child: Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    child: ValueListenableBuilder(
                      valueListenable: engine.choice,
                      // TalkBack liest vor, was sich ändert.
                      builder: (_, choice, _) => Semantics(
                        liveRegion: true,
                        child: Text(
                          switch (choice) {
                            BarcodeChoice(hits: []) => label,
                            BarcodeChoice(aimed: null) => l10n.tapBarcode,
                            _ => l10n.tapOrHold,
                          },
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: 8,
            bottom: 8,
            child: Row(
              children: [
                _RoundButton(
                  tooltip: l10n.zoom,
                  onPressed: () => camera.setZoom(switch (camera.zoom) { < 2 => 2, < 3 => 3, _ => 1 }),
                  child: Text('${camera.zoom.round()}×', style: const TextStyle(color: Colors.white)),
                ),
                if (driver.hasLight) ...[
                  const SizedBox(width: 8),
                  _RoundButton(
                    tooltip: camera.torch ? l10n.lightOff : l10n.lightOn,
                    onPressed: camera.toggleTorch,
                    child: Icon(camera.torch ? Icons.flash_on : Icons.flash_off, color: Colors.white),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    });
  }
}

class _RoundButton extends StatelessWidget {
  final String tooltip;
  final VoidCallback onPressed;
  final Widget child;
  const _RoundButton({required this.tooltip, required this.onPressed, required this.child});
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(backgroundColor: Colors.black54, minimumSize: const Size(48, 48)),
        icon: child,
      );
}

class _Notice extends StatelessWidget {
  final String text, action;
  final VoidCallback onPressed;
  const _Notice({required this.text, required this.action, required this.onPressed});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
              const SizedBox(height: 12),
              FilledButton(onPressed: onPressed, child: Text(action)),
            ],
          ),
        ),
      );
}

class _WindowPainter extends CustomPainter {
  final Rect window;
  final bool aim;
  const _WindowPainter(this.window, {required this.aim});

  @override
  void paint(Canvas canvas, Size size) {
    final frame = RRect.fromRectAndRadius(window, const Radius.circular(12));
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRRect(frame),
      Paint()..color = Colors.black54,
    );
    canvas.drawRRect(
      frame,
      Paint()
        ..color = Colors.greenAccent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    if (aim) {
      final half = Offset(window.width * 0.2, 0);
      canvas.drawLine(
        window.center - half,
        window.center + half,
        Paint()
          ..color = Colors.greenAccent
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_WindowPainter old) => old.window != window || old.aim != aim;
}
