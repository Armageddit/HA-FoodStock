import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:camera/camera.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:image/image.dart' as img;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';
import 'package:image_picker/image_picker.dart';

/// OCR-Testlabor: In-App-Kamera mit ROI-Overlay und Pixel-Crop.
class OcrTestbenchPage extends StatefulWidget {
  const OcrTestbenchPage({super.key});

  @override
  State<OcrTestbenchPage> createState() => _OcrTestbenchPageState();
}

class _OcrTestbenchPageState extends State<OcrTestbenchPage>
    with WidgetsBindingObserver {
  CameraController? _controller;
  bool _isCameraReady = false;
  bool _isCameraInitializing = false;
  bool _loading = false;
  String? _error;

  String? _ocrRawText;
  String? _parsedDate;
  String? _croppedImagePath;
  bool _fullImageMode = false;
  bool _lastProcessedFullImage = false;
  int? _beforeW;
  int? _beforeH;
  int? _afterW;
  int? _afterH;
  int? _recognitionMs;

  // ─── CameraX / MobileScanner (Alternative Live-Vorschau) ─────────────
  MobileScannerController? _mobileScannerController;
  bool _useCameraX = false; // Deaktiviert: CameraX hat kein takePicture()

  static final _datePattern = RegExp(
    r'(?:MHD|EXP|BBD|MHD\s*(?:bis|:)\s*)?(\d{1,2})[.\-/]\s*(\d{1,2})[.\-/]\s*(\d{2,4})',
    caseSensitive: false,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _mobileScannerController = MobileScannerController(
      autoStart: true,
      detectionSpeed: DetectionSpeed.normal,
      facing: CameraFacing.back,
    );
    _initCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.removeListener(_onCameraControllerError);
    _controller?.dispose();
    _mobileScannerController?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_useCameraX) {
      final ms = _mobileScannerController;
      if (ms != null && ms.value.isInitialized) {
        if (state == AppLifecycleState.paused) {
          ms.stop();
        } else if (state == AppLifecycleState.resumed && ms.value.isRunning) {
          ms.start();
        }
      }
      return;
    }
    if (_controller == null || !_controller!.value.isInitialized) return;
    if (state == AppLifecycleState.paused) {
      _controller?.pausePreview();
    } else if (state == AppLifecycleState.resumed) {
      _controller?.resumePreview();
    }
  }

  void _onCameraControllerError() {
    if (_controller != null && _controller!.value.hasError) {
      final errorDescription = _controller!.value.errorDescription;
      if (mounted && errorDescription != null) {
        setState(() {
          _error = 'Kamera-Fehler (Stream): $errorDescription';
        });
      }
    }
  }

  Future<void> _initCamera() async {
    if (_isCameraInitializing) return;
    // Dispose existing controller if still active (e.g. re-entry after navigation)
    if (_controller != null && _controller!.value.isInitialized) {
      await _controller!.dispose();
      _controller = null;
    }
    setState(() {
      _isCameraInitializing = true;
      _error = null;
      _isCameraReady = false;
    });
    try {
      final status = await Permission.camera.request();
      if (!status.isGranted) {
        if (mounted) setState(() => _error = 'Kameraberechtigung verweigert');
        return;
      }
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) setState(() => _error = 'Keine Kamera verfügbar');
        return;
      }
      final controller = CameraController(
        cameras.firstWhere((c) => c.lensDirection == CameraLensDirection.back,
            orElse: () => cameras.first),
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      await controller.setFlashMode(FlashMode.off);
      _controller = controller;
      // Stream-Absturz-Erkennung: Sobald hasError true wird, capture errorDescription
      _controller!.addListener(_onCameraControllerError);
      if (mounted) {
        setState(() {
          _isCameraReady = true;
          _error = null;
        });
      }
    } catch (e, st) {
      if (mounted) {
        setState(() {
          _error = 'Kamera-Init-Fehler: $e\n\nStacktrace:\n$st';
        });
      }
    } finally {
      if (mounted) setState(() => _isCameraInitializing = false);
    }
  }

  String? _parseDateString(String raw) {
    final match = _datePattern.firstMatch(raw);
    if (match == null) return null;
    final day = int.tryParse(match.group(1)!);
    final month = int.tryParse(match.group(2)!);
    final yearRaw = match.group(3)!;
    final yearFull = yearRaw.length <= 2 ? (int.tryParse(yearRaw)! + 2000) : int.tryParse(yearRaw);
    if (day == null || month == null || yearFull == null) return null;
    if (day < 1 || day > 31 || month < 1 || month > 12 || yearFull < 1900) return null;
    return '${yearFull.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
  }

  Future<void> _takePhoto() async {
    if (_controller == null || !_controller!.value.isInitialized) return;
    setState(() {
      _loading = true;
      _error = null;
      _ocrRawText = null;
      _parsedDate = null;
      _croppedImagePath = null;
      _beforeW = _beforeH = _afterW = _afterH = _recognitionMs = null;
    });

    try {
      final image = await _controller!.takePicture().timeout(
        const Duration(seconds: 5),
        onTimeout: () => throw TimeoutException(
            'Kamera-Timeout: Bildaufnahme nach 5s abgebrochen (HAL blockiert)'),
      );
      await _processImageForOcr(image, fullImageMode: _fullImageMode);
    } on TimeoutException catch (e, st) {
      if (mounted) {
        setState(() {
          _error = 'Timeout bei Aufnahme: $e\n\nStacktrace:\n$st';
        });
      }
    } catch (e, st) {
      // channel-error: Controller ist tot → dispose + automatische Re-Init
      if (e is CameraException && e.code == 'channel-error') {
        // SPEICHERN Sie die ursprüngliche Exception für spätere Anzeige
        final originalError = e;
        final originalStacktrace = st;

        _controller?.removeListener(_onCameraControllerError);
        await _controller?.dispose();
        _controller = null;
        await _initCamera();

        if (mounted) {
          setState(() {
            _error = 'Kamera neu gestartet wegen: ${originalError.code}: ${originalError.toString()}\n\nStacktrace:\n${originalStacktrace}';
          });
        }
        return;
      }
      if (mounted) {
        setState(() {
          _error = 'Fehler beim Aufnehmen: $e\n\nStacktrace:\n$st';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  /// Öffnet die native System-Kamera (image_picker) mit 1080p-Deckelung
  /// und leitet das Foto an die bestehende OCR-Pipeline weiter.
  Future<void> _takePhotoWithSystemCamera() async {
    setState(() {
      _loading = true;
      _error = null;
      _ocrRawText = null;
      _parsedDate = null;
      _croppedImagePath = null;
      _beforeW = _beforeH = _afterW = _afterH = _recognitionMs = null;
    });
    try {
      final picker = ImagePicker();
      final XFile? photo = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 85,
      );
      if (photo == null) {
        if (mounted) setState(() => _loading = false);
        return;
      }
      await _processImageForOcr(photo, fullImageMode: true);
    } catch (e, st) {
      if (mounted) {
        setState(() {
          _error = 'System-Kamera-Fehler: $e\n\nStacktrace:\n$st';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _processImageForOcr(
    dynamic photo, {
    bool fullImageMode = false,
  }) async {
    try {
      final File imageFile = photo is XFile
          ? File(photo.path)
          : (photo is File ? photo : File(photo.toString()));
      final bytes = await imageFile.readAsBytes();
      if (bytes.isEmpty || bytes.length < 8) throw Exception('Leere Bilddaten');
      final decoded = img.decodeImage(bytes);
      if (decoded == null) throw Exception('Bild konnte nicht decodiert werden');
      // EXIF-Orientierung vor dem Crop korrigieren (Android liefert oft 90°)
      final fixed = img.bakeOrientation(decoded);
      final imgw = fixed.width;
      final imgh = fixed.height;
      if (mounted) {
        setState(() {
          _beforeW = imgw;
          _beforeH = imgh;
        });
      }

      final img.Image processed;
      if (fullImageMode) {
        processed = fixed;
      } else {
        // ROI berechnen (wie ScanPage): 80% Breite, ~29% Höhe, zentriert
        final roiLeft = (imgw * 0.10).round();
        final roiWidth = (imgw * 0.80).round();
        final roiHeight = (imgh * 0.29).round();
        final roiTop = (imgh - roiHeight).round() ~/ 2;
        if (roiWidth <= 0 || roiHeight <= 0) throw Exception('Ungültige ROI');
        processed = img.copyCrop(
          fixed,
          x: roiLeft,
          y: roiTop,
          width: roiWidth,
          height: roiHeight,
        );
        // Validierung nach Crop: Dimensionen prüfen
        if (processed.width <= 0 || processed.height <= 0) {
          throw Exception('Crop ungültig');
        }
      }

      final tempDir = await getTemporaryDirectory();
      final prefix = fullImageMode ? 'ocr_full' : 'ocr_crop';
      final processedPath =
          '${tempDir.path}/${prefix}_${DateTime.now().millisecondsSinceEpoch}.png';
      final processedBytes = img.encodePng(processed);
      await File(processedPath).writeAsBytes(processedBytes);
      if (mounted) {
        setState(() {
          _croppedImagePath = processedPath;
          _lastProcessedFullImage = fullImageMode;
        });
      }

      // OCR mit ML Kit
      final recognizer = TextRecognizer();
      final startMs = DateTime.now().millisecondsSinceEpoch;
      final inputImage = InputImage.fromFilePath(processedPath);
      final result = await recognizer.processImage(inputImage);
      final endMs = DateTime.now().millisecondsSinceEpoch;
      final durationMs = endMs - startMs;
      final rawText = result.text;
      recognizer.close();
      if (mounted) {
        setState(() {
          _ocrRawText = rawText;
          _parsedDate = _parseDateString(rawText);
          _afterW = processed.width;
          _afterH = processed.height;
          _recognitionMs = durationMs;
        });
      }
    } catch (e, st) {
      if (mounted) {
        setState(() {
          _error = 'Verarbeitung fehlgeschlagen: $e\n\nStacktrace:\n$st';
        });
      }
    }
  }

  Widget _buildOverlay(ColorScheme cs) {
    return CustomPaint(
      painter: _RoiOverlayPainter(cs),
      child: const SizedBox.expand(),
    );
  }

  Widget _buildImagePreview() {
    final displayPath = _croppedImagePath;
    final displayTitle = _lastProcessedFullImage
        ? 'Ausgewertetes Bild (Volles Format)'
        : 'ROI-Zugeschnittenes Bild (MHD-Zone)';
    final displayIcon = _lastProcessedFullImage
        ? Icons.image
        : Icons.crop;
    final subtitleText = _lastProcessedFullImage
        ? 'Kein Crop — gesamtes Foto wird von ML Kit erkannt.'
        : null;

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            leading: Icon(displayIcon, color: Colors.orange),
            title: Text(displayTitle),
            subtitle: subtitleText != null ? Text(subtitleText) : null,
          ),
          const Divider(height: 1),
          SizedBox(
            height: 160,
            width: double.infinity,
            child: Image.file(File(displayPath!)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('OCR-Testlabor'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Isolierte OCR-Testumgebung: Keine Backend-Verbindung, keine Datenbankzugriffe. '
                'Alle Verarbeitung erfolgt lokal auf dem Gerät.',
                style: TextStyle(
                  fontSize: 12,
                  color: cs.onSurface.withAlpha(180),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Live-Kamera mit ROI-Overlay
          Card(
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              height: 320,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (_useCameraX)
                    Positioned.fill(
                      child: ClipRect(
                        child: FittedBox(
                          fit: BoxFit.cover,
                          child: _mobileScannerController != null
                              ? MobileScanner(
                                  controller: _mobileScannerController,
                                  fit: BoxFit.cover,
                                )
                              : Container(
                                  color: Colors.black,
                                  child: const Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.camera_alt, color: Colors.white54, size: 32),
                                        SizedBox(height: 8),
                                        Text('MobileScanner wird initialisiert...', style: TextStyle(color: Colors.white54)),
                                      ],
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    )
                  else if (_isCameraReady && _controller != null)
                    Positioned.fill(
                      child: ClipRect(
                        child: FittedBox(
                          fit: BoxFit.cover,
                          child: SizedBox(
                            width: _controller!.value.previewSize?.height ?? 720.0,
                            height: _controller!.value.previewSize?.width ?? 1280.0,
                            child: CameraPreview(
                              _controller!,
                              key: ValueKey('preview_${_controller!.cameraId}'),
                            ),
                          ),
                        ),
                      ),
                    )
                  else
                    Container(
                      color: Colors.black,
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_error != null) ...[
                              Container(
                                padding: const EdgeInsets.all(8),
                                margin: const EdgeInsets.symmetric(horizontal: 16),
                                decoration: BoxDecoration(
                                  color: Colors.red.withAlpha(40),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.redAccent.withAlpha(120)),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SelectableText(
                                      _error!,
                                      style: const TextStyle(
                                        color: Colors.redAccent,
                                        fontSize: 12,
                                        fontFamily: 'monospace',
                                      ),
                                      textAlign: TextAlign.left,
                                    ),
                                    const SizedBox(height: 8),
                                    OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.redAccent,
                                        side: const BorderSide(color: Colors.redAccent),
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                      ),
                                      icon: const Icon(Icons.copy, size: 16),
                                      label: const Text('Fehlermeldung kopieren', style: TextStyle(fontSize: 12)),
                                      onPressed: () {
                                        Clipboard.setData(ClipboardData(text: _error!));
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(content: Text('Fehlermeldung in Zwischenablage kopiert')),
                                        );
                                      },
                                    ),
                                    ElevatedButton.icon(
                                      icon: const Icon(Icons.camera_alt),
                                      label: const Text('Stattdessen System-Kamera nutzen'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.blueAccent,
                                        foregroundColor: Colors.white,
                                      ),
                                      onPressed: _takePhotoWithSystemCamera,
                                    ),
                                    ElevatedButton.icon(
                                      icon: const Icon(Icons.refresh),
                                      label: const Text('Kamera neu starten'),
                                      onPressed: _initCamera,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (_isCameraInitializing) ...[
                              const CircularProgressIndicator(),
                              SizedBox(height: 8),
                              const Text('Kamera wird gestartet...'),
                            ] else ...[
                              const Icon(
                                Icons.error,
                                size: 48,
                                color: Colors.grey,
                              ),
                              SizedBox(height: 8),
                              const Text(
                                'Kamera nicht verfügbar',
                                style: TextStyle(color: Colors.grey),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  // ROI-Overlay
                  if (_isCameraReady) _buildOverlay(cs),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Foto über System-Kamera (native Kamera mit 1080p-Deckelung)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ElevatedButton.icon(
                icon: const Icon(Icons.photo_camera),
                label: const Text('System-Kamera (1080p)'),
                onPressed: _loading ? null : _takePhotoWithSystemCamera,
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                icon: const Icon(Icons.camera_alt),
                label: const Text('MHD fotografieren'),
                onPressed: (_loading || !_isCameraReady) ? null : _takePhoto,
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Bildvorschau wird jetzt über _buildImagePreview() generiert
          if (_croppedImagePath != null) ...[
            _buildImagePreview(),
            const SizedBox(height: 12),
          ],

          // Debug-Info
          if (_beforeW != null || _afterW != null || _recognitionMs != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Bildabmessungen',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    Text('Vorher: ${_beforeW ?? '?'} x ${_beforeH ?? '?'}'),
                    Text('Nachher: ${_afterW ?? '?'} x ${_afterH ?? '?'}'),
                    if (_recognitionMs != null)
                      Text('Erkennungszeit: ${_recognitionMs} ms'),
                  ],
                ),
              ),
            ),

          if (_ocrRawText != null || _error != null) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.text_fields, color: Colors.green),
                        SizedBox(width: 8),
                        Text('ML-Kit OCR-Rohtext',
                            style: TextStyle(
                                fontSize: 14, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const Divider(height: 1),
                    TextField(
                      readOnly: true,
                      maxLines: 4,
                      decoration: InputDecoration(
                        hintText: _ocrRawText == null ? 'Kein Text erkannt' : null,
                        contentPadding: const EdgeInsets.all(12),
                        border: const OutlineInputBorder(),
                        filled: true,
                      ),
                      controller: TextEditingController(text: _ocrRawText ?? ''),
                      onTap: () {
                        final text = _ocrRawText ?? '';
                        if (text.isNotEmpty) {
                          Clipboard.setData(ClipboardData(text: text));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('OCR-Text in Zwischenablage kopiert')),
                          );
                        }
                      },
                    ),
                    const SizedBox(height: 8),
                    const Row(
                      children: [
                        Icon(Icons.calendar_today, color: Colors.red),
                        SizedBox(width: 8),
                        Text('Geparstes Datum',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    TextField(
                      readOnly: true,
                      decoration: InputDecoration(
                        hintText: _parsedDate == null ? 'Kein Datum erkannt' : null,
                        contentPadding: const EdgeInsets.all(12),
                        border: const OutlineInputBorder(),
                        filled: true,
                      ),
                      controller: TextEditingController(text: _parsedDate ?? ''),
                      onTap: () {
                        final text = _parsedDate ?? '';
                        if (text.isNotEmpty) {
                          Clipboard.setData(ClipboardData(text: text));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('Datum in Zwischenablage kopiert')),
                          );
                        }
                      },
                    ),
                    if (_error != null)
                      Container(
                        margin: const EdgeInsets.only(top: 12.0),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red.withAlpha(30),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.redAccent.withAlpha(100)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Row(
                                  children: [
                                    Icon(Icons.error_outline, color: Colors.redAccent, size: 18),
                                    SizedBox(width: 6),
                                    Text(
                                      'Fehlerdetails',
                                      style: TextStyle(
                                        color: Colors.redAccent,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                                IconButton(
                                  icon: const Icon(Icons.copy, size: 18, color: Colors.redAccent),
                                  tooltip: 'Fehlermeldung kopieren',
                                  onPressed: () {
                                    Clipboard.setData(ClipboardData(text: _error!));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Fehlermeldung in Zwischenablage kopiert')),
                                    );
                                  },
                                ),
                              ],
                            ),
                            const Divider(height: 12),
                            SelectableText(
                              _error!,
                              style: const TextStyle(
                                color: Colors.redAccent,
                                fontSize: 12,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RoiOverlayPainter extends CustomPainter {
  final ColorScheme cs;
  _RoiOverlayPainter(this.cs);

  @override
  void paint(Canvas canvas, Size size) {
    final roiWidth = size.width * 0.80;
    final roiHeight = size.height * 0.29;
    final roiLeft = (size.width - roiWidth) / 2;
    final roiTop = (size.height - roiHeight) / 2;
    final rect = Rect.fromLTWH(roiLeft, roiTop, roiWidth, roiHeight);

    // Außenbereich abdunkeln, ROI-Fenster transparent aussparen
    final outerPath = Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final innerPath = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(8)));
    final overlayPath = Path.combine(PathOperation.difference, outerPath, innerPath);

    final darkPaint = Paint()
      ..color = Colors.black.withAlpha(160)
      ..style = PaintingStyle.fill;
    canvas.drawPath(overlayPath, darkPaint);

    // Grüner Rahmen um die ROI-Zone
    final borderPaint = Paint()
      ..color = Colors.green
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(8)),
      borderPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}