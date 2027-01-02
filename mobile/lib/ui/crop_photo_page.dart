import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

import '../core/app_language.dart';
import 'widgets/dialogs.dart' show closeWith;
import 'widgets/server_address.dart' show MessageBox, SmallSpinner;

/// Lässt [photo] zuschneiden. null, wenn es bleiben soll, wie es ist.
Future<Uint8List?> cropPhoto(BuildContext context, Uint8List photo) =>
    Navigator.push<Uint8List>(context, MaterialPageRoute(builder: (_) => CropPhotoPage(photo)));

/// Der Rahmen liegt über dem ganzen Foto. Ecken, Ränder und der Rahmen selbst lassen sich ziehen.
class CropPhotoPage extends StatefulWidget {
  final Uint8List photo;
  const CropPhotoPage(this.photo, {super.key});
  @override
  State<CropPhotoPage> createState() => _CropPhotoPageState();
}

class _CropPhotoPageState extends State<CropPhotoPage> {
  static const _whole = Rect.fromLTRB(0, 0, 1, 1);

  /// So weit daneben trifft der Finger einen Rand noch. Der Abstand zum Bildschirmrand ist
  /// gleich groß, denn ganz außen beginnt die Zurück-Geste von Android.
  static const _reach = 32.0;

  /// Kleiner wird der Rahmen nicht, als Anteil am Foto.
  static const _smallest = 0.1;

  ui.Image? _image;
  bool _cutting = false, _failed = false;

  /// Der Ausschnitt, von 0 bis 1.
  Rect _part = _whole;

  Rect _from = _whole;
  Offset _moved = Offset.zero;
  bool _left = false, _top = false, _right = false, _bottom = false, _move = false;

  @override
  void initState() {
    super.initState();
    unawaited(_decode());
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  Future<void> _decode() async {
    ui.Image? image;
    try {
      // Auf dem Bildschirm reicht das, geschnitten wird das Original.
      final codec = await ui.instantiateImageCodecWithSize(await ui.ImmutableBuffer.fromUint8List(widget.photo),
          getTargetSize: (w, h) => ui.TargetImageSize(width: min(w, 1600)));
      image = (await codec.getNextFrame()).image;
      codec.dispose();
    } catch (e) {
      debugPrint('Foto zum Zuschneiden nicht lesbar: $e');
    }
    if (!mounted) return image?.dispose();
    setState(() {
      _image = image;
      _failed = image == null;
    });
  }

  void _grab(Offset at, Rect photo) {
    final r = _onScreen(photo);
    // Nach innen höchstens ein Drittel, damit in der Mitte immer Platz zum Verschieben bleibt.
    bool near(double inside, double size) => inside >= -_reach && inside <= min(_reach, size / 3);
    final inX = at.dx > r.left - _reach && at.dx < r.right + _reach;
    final inY = at.dy > r.top - _reach && at.dy < r.bottom + _reach;
    _left = inY && near(at.dx - r.left, r.width);
    _right = inY && near(r.right - at.dx, r.width);
    _top = inX && near(at.dy - r.top, r.height);
    _bottom = inX && near(r.bottom - at.dy, r.height);
    _move = !_left && !_right && !_top && !_bottom && r.contains(at);
    _from = _part;
    _moved = Offset.zero;
  }

  void _drag(Offset step, Rect photo) {
    _moved += step;
    final dx = _moved.dx / photo.width, dy = _moved.dy / photo.height, f = _from;
    setState(() => _part = _move
        ? f.translate(dx.clamp(-f.left, 1 - f.right), dy.clamp(-f.top, 1 - f.bottom))
        : Rect.fromLTRB(
            _left ? (f.left + dx).clamp(0, f.right - _smallest) : f.left,
            _top ? (f.top + dy).clamp(0, f.bottom - _smallest) : f.top,
            _right ? (f.right + dx).clamp(f.left + _smallest, 1) : f.right,
            _bottom ? (f.bottom + dy).clamp(f.top + _smallest, 1) : f.bottom,
          ));
  }

  Rect _onScreen(Rect photo) => Rect.fromLTRB(
        photo.left + _part.left * photo.width,
        photo.top + _part.top * photo.height,
        photo.left + _part.right * photo.width,
        photo.top + _part.bottom * photo.height,
      );

  Future<void> _cut() async {
    if (_cutting) return; // Zweimal getippt, bevor der Knopf gesperrt war.
    setState(() {
      _cutting = true;
      _failed = false;
    });
    Uint8List? cut;
    try {
      cut = await cutOut(widget.photo, _part);
    } catch (e) {
      debugPrint('Foto nicht zugeschnitten: $e');
    }
    if (!mounted) return;
    if (cut != null) return closeWith(context, cut);
    setState(() {
      _cutting = false;
      _failed = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final image = _image, changed = _part != _whole;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.cropPicture)),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: _failed ? MessageBox(l10n.cropFailed) : Text(l10n.cropHint, textAlign: TextAlign.center),
            ),
            Expanded(
              child: image == null
                  ? Center(child: _failed ? null : const CircularProgressIndicator())
                  : LayoutBuilder(builder: (context, box) => _picture(image, box.biggest)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: OverflowBar(
                alignment: MainAxisAlignment.end,
                overflowAlignment: OverflowBarAlignment.end,
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: changed && !_cutting ? () => setState(() => _part = _whole) : null,
                    child: Text(l10n.wholePicture),
                  ),
                  FilledButton(
                    onPressed: changed && !_cutting ? _cut : null,
                    child: _cutting ? const SmallSpinner() : Text(l10n.crop),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _picture(ui.Image image, Size space) {
    final size = applyBoxFit(
      BoxFit.contain,
      Size(image.width.toDouble(), image.height.toDouble()),
      Size(max(1, space.width - 2 * _reach), max(1, space.height - 2 * _reach)),
    ).destination;
    final photo = Alignment.center.inscribe(size, Offset.zero & space);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down, // Es zählt, wo der Finger aufsetzt.
      onPanStart: _cutting ? null : (d) => _grab(d.localPosition, photo),
      onPanUpdate: _cutting ? null : (d) => _drag(d.delta, photo),
      child: CustomPaint(
        size: space,
        foregroundPainter: _Frame(photo, _onScreen(photo)),
        child: Stack(children: [
          Positioned.fromRect(rect: photo, child: RawImage(image: image, fit: BoxFit.fill)),
        ]),
      ),
    );
  }
}

/// Dunkelt ab, was wegfällt, und zeichnet den Rahmen mit Griffen an den Ecken.
class _Frame extends CustomPainter {
  final Rect photo, part;
  const _Frame(this.photo, this.part);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path.combine(PathOperation.difference, Path()..addRect(photo), Path()..addRect(part)),
      Paint()..color = const Color(0x99000000),
    );
    final corners = Path();
    for (final (corner, x, y) in [
      (part.topLeft, 1, 1), (part.topRight, -1, 1), (part.bottomLeft, 1, -1), (part.bottomRight, -1, -1), //
    ]) {
      corners
        ..moveTo(corner.dx + 24 * x, corner.dy)
        ..lineTo(corner.dx, corner.dy)
        ..lineTo(corner.dx, corner.dy + 24 * y);
    }
    // Erst dunkel, dann hell darüber: So ist der Rahmen auf jedem Foto zu sehen.
    for (final (color, more) in [(const Color(0xFF000000), 2.0), (const Color(0xFFFFFFFF), 0.0)]) {
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..color = color;
      canvas
        ..drawRect(part, line..strokeWidth = 1.5 + more)
        ..drawPath(corners, line..strokeWidth = 5 + more);
    }
  }

  @override
  bool shouldRepaint(_Frame old) => photo != old.photo || part != old.part;
}

/// Schneidet [part] aus, von 0 bis 1 und so, wie das Foto zu sehen ist: Gelesen wird es auf demselben
/// Weg wie für den Bildschirm. Was sonst noch darin steht, etwa der Ort der Aufnahme, fällt weg.
@visibleForTesting
Future<Uint8List> cutOut(Uint8List photo, Rect part) async {
  final codec = await ui.instantiateImageCodec(photo);
  final image = (await codec.getNextFrame()).image;
  final points = (await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!;
  final job = (points, image.width, image.height, part);
  codec.dispose();
  image.dispose();
  return compute(_encode, job);
}

Uint8List _encode((ByteData, int, int, Rect) job) {
  final (points, width, height, part) = job;
  final x = (part.left * width).round(), y = (part.top * height).round();
  final cut = img.copyCrop(
    img.Image.fromBytes(width: width, height: height, bytes: points.buffer, numChannels: 4),
    x: x,
    y: y,
    width: max(1, (part.right * width).round() - x),
    height: max(1, (part.bottom * height).round() - y),
  );
  // JPEG kennt keine durchsichtigen Stellen, sie würden schwarz.
  return cut.every((p) => p.a == 255) ? img.encodeJpg(cut, quality: 90) : img.encodePng(cut);
}
