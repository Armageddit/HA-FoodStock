import 'dart:ui';

import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'barcode_vote.dart';
import 'camera_frame.dart';
import 'ean.dart';
import 'text_layout.dart';

/// Barcode- und Texterkennung. In Tests durch eine Attrappe ersetzt.
abstract class FrameRecognizer {
  /// Alle gültigen Barcodes im Bild, mit ihrer Lage im aufrechten Bild.
  Future<List<BarcodeHit>> barcodes(CameraFrame frame);
  /// Text im Bild. Angeschnittene Zahlen sind durch [cutMark] ersetzt.
  Future<String> text(CameraFrame frame);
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
  Future<String> text(CameraFrame frame) async {
    final sideways = frame.rotation % 180 != 0;
    final size = Size(
      (sideways ? frame.height : frame.width).toDouble(),
      (sideways ? frame.width : frame.height).toDouble(),
    );
    final read = await _text.processImage(_input(frame));
    return joinWords([
      for (final block in read.blocks)
        for (final line in block.lines)
          if (line.elements.isNotEmpty) [for (final e in line.elements) (text: e.text, box: e.boundingBox)],
    ], size);
  }

  @override
  Future<String> textFromFile(String path) async =>
      (await _text.processImage(InputImage.fromFilePath(path))).text;

  @override
  Future<void> close() async {
    await _barcodes.close();
    await _text.close();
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
