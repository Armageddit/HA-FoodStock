import 'dart:ui';

import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'barcode_vote.dart';
import 'camera_frame.dart';
import 'ean.dart';
import 'still_watch.dart';
import 'text_layout.dart';

/// Barcode- und Texterkennung. In Tests durch eine Attrappe ersetzt.
abstract class FrameRecognizer {
  /// Alle gültigen Barcodes im Bild, mit ihrer Lage im aufrechten Bild.
  Future<List<BarcodeHit>> barcodes(CameraFrame frame);
  /// Text im Bild und die Lage der Wörter. Angeschnittene Zahlen sind im Text durch
  /// [cutMark] ersetzt, siehe [joinWords].
  Future<({String text, List<Spot> spots})> text(CameraFrame frame);
  Future<String> textFromFile(String path);
  Future<void> close();
}

/// Erkennung mit Google ML Kit, vollständig auf dem Gerät.
class MlKitRecognizer implements FrameRecognizer {
  final _barcodes = BarcodeScanner(
    formats: [BarcodeFormat.ean13, BarcodeFormat.ean8, BarcodeFormat.upca, BarcodeFormat.upce],
  );
  final _text = TextRecognizer(script: TextRecognitionScript.latin);

  @override
  Future<List<BarcodeHit>> barcodes(CameraFrame frame) async {
    final sideways = frame.rotation % 180 != 0;
    final width = sideways ? frame.height : frame.width, height = sideways ? frame.width : frame.height;
    return [
      for (final code in await _barcodes.processImage(_input(frame)))
        // UPC-E hat eine eigene Prüfziffer, die ML Kit bereits kontrolliert.
        if (code.rawValue case final value?
            when code.format == BarcodeFormat.upce || hasValidEanChecksum(value))
          BarcodeHit(
            value,
            Rect.fromLTRB(code.boundingBox.left / width, code.boundingBox.top / height,
                code.boundingBox.right / width, code.boundingBox.bottom / height),
          ),
    ];
  }

  @override
  Future<({String text, List<Spot> spots})> text(CameraFrame frame) async {
    final sideways = frame.rotation % 180 != 0;
    final grow = Offset(1 / frame.scaleX, 1 / frame.scaleY);
    final size = Size(
      (sideways ? frame.height : frame.width) * grow.dx,
      (sideways ? frame.width : frame.height) * grow.dy,
    );
    final read = await _text.processImage(_input(frame));
    final lines = [for (final block in read.blocks) ...block.lines];
    return (text: joinLines(lines, size, grow: grow), spots: spots(lines, size, grow: grow));
  }

  @override
  Future<String> textFromFile(String path) async =>
      (await _text.processImage(InputImage.fromFilePath(path))).text;

  @override
  Future<void> close() async {
    await _barcodes.close();
    await _text.close();
  }

  static List<Spot> spots(List<TextLine> lines, Size image, {Offset grow = const Offset(1, 1)}) => [
        for (final line in lines)
          for (final e in line.elements)
            (text: e.text, at: e.boundingBox.center.scale(grow.dx, grow.dy) / image.longestSide),
      ];

  /// Text und Lage der erkannten Zeilen, wie [joinWords] sie braucht. [grow]
  /// rechnet die Lage in einem gefilterten Bild auf die Größe [image] zurück.
  static String joinLines(List<TextLine> lines, Size image, {Offset grow = const Offset(1, 1)}) {
    Rect real(Rect r) => Rect.fromLTRB(r.left * grow.dx, r.top * grow.dy, r.right * grow.dx, r.bottom * grow.dy);
    final filled = [for (final line in lines) if (line.elements.isNotEmpty) line];
    final words = [
      for (final line in filled) [for (final e in line.elements) (text: e.text, box: real(e.boundingBox))],
    ];
    final turns = [for (final line in filled) quarterTurns(_direction(line).scale(grow.dx, grow.dy))];
    // „4.“ ist fast so hoch wie breit und scheint deshalb schräg zu laufen. Bei
    // so kurzen Zeilen zählt die Richtung der nächsten längeren.
    bool short(int i) => words[i].fold(0, (sum, w) => sum + w.text.length) < 4;
    Offset center(int i) => words[i].map((w) => w.box).reduce((a, b) => a.expandToInclude(b)).center;
    final long = [for (var i = 0; i < words.length; i++) if (!short(i)) i];
    for (var i = 0; i < words.length && long.isNotEmpty; i++) {
      if (!short(i)) continue;
      double far(int j) => (center(j) - center(i)).distance;
      turns[i] = turns[long.reduce((a, b) => far(b) < far(a) ? b : a)];
    }
    return joinWords(words, image, turns: turns);
  }

  /// Vom ersten zum letzten Zeichen der Zeile. [TextLine.angle] taugt dafür
  /// nicht: ML Kit rechnet nur die Rahmen und Ecken ins aufrechte Bild um.
  static Offset _direction(TextLine line) {
    final symbols = [for (final e in line.elements) ...e.symbols];
    if (symbols.length > 1) return symbols.last.boundingBox.center - symbols.first.boundingBox.center;
    if (line.cornerPoints.length < 2) return Offset.zero;
    final [start, end, ...] = line.cornerPoints;
    return Offset((end.x - start.x).toDouble(), (end.y - start.y).toDouble());
  }

  static InputImage _input(CameraFrame frame) => InputImage.fromBytes(
        bytes: frame.nv21,
        metadata: InputImageMetadata(
          size: Size(frame.width.toDouble(), frame.height.toDouble()),
          rotation: InputImageRotationValue.fromRawValue(frame.rotation) ?? InputImageRotation.rotation0deg,
          format: InputImageFormat.nv21,
          bytesPerRow: frame.width,
        ),
      );
}
