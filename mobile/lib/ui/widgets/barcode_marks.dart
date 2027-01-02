import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/app_language.dart';
import '../../scan/barcode_vote.dart';
import '../../scan/camera_frame.dart';
import '../../scan/scan_engine.dart';

/// Markiert die Barcodes im Kamerabild, solange mehrere zur Wahl stehen. Antippen
/// nimmt einen sofort, der in der Mitte füllt sich und gilt dann von selbst.
class BarcodeMarks extends StatelessWidget {
  final ScanEngine engine;
  final Size view, image;
  const BarcodeMarks({super.key, required this.engine, required this.view, required this.image});

  /// So lange braucht eine Markierung zur neuen Stelle: lang genug, um nicht zu
  /// springen, und kurz genug, um nicht hinterherzuhängen.
  static const _glide = Duration(milliseconds: 100);

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: engine.choice,
        builder: (_, choice, _) => Stack(
          children: [
            if (choice.hits.isNotEmpty)
              for (final (position, hit) in nameByPosition(choice.hits)) _mark(position, hit, choice),
          ],
        ),
      );

  Widget _mark(String position, BarcodeHit hit, BarcodeChoice choice) {
    final box = viewRectFor(box: hit.box, area: engine.area, view: view, image: image).inflate(6);
    final aimed = hit.value == choice.aimed;
    return AnimatedPositioned.fromRect(
      key: ValueKey(hit.value),
      duration: _glide,
      // Auch ein kleiner Barcode lässt sich gut treffen.
      rect: Rect.fromCenter(center: box.center, width: math.max(box.width, 48), height: math.max(box.height, 48)),
      child: Semantics(
        button: true,
        label: l10n.barcodeAt(position: position, barcode: hit.value),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => engine.pick(hit.value),
          child: TweenAnimationBuilder(
            tween: Tween<double>(end: aimed ? choice.held : 0),
            duration: _glide,
            builder: (_, held, _) => CustomPaint(painter: _MarkPainter(aimed: aimed, held: held)),
          ),
        ),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  final bool aimed;
  final double held;
  const _MarkPainter({required this.aimed, required this.held});

  @override
  void paint(Canvas canvas, Size size) {
    final frame = RRect.fromRectAndRadius((Offset.zero & size).deflate(3), const Radius.circular(8));
    final color = aimed ? Colors.greenAccent : Colors.white;
    canvas
      ..save()
      ..clipRRect(frame)
      ..drawRect(Offset.zero & Size(size.width * held, size.height), Paint()..color = color.withValues(alpha: 0.45))
      ..restore();
    // Barcodes stehen meist auf Weiß, deshalb ein dunkler Rand um den hellen.
    for (final (width, line) in [(aimed ? 8.0 : 6.0, Colors.black87), (aimed ? 4.0 : 3.0, color)]) {
      canvas.drawRRect(
        frame,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = width,
      );
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.aimed != aimed || old.held != held;
}
