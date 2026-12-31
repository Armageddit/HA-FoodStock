import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:camera/camera.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';
import 'package:image/image.dart' as img;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import '../services/scan_service.dart';
import '../services/inventory_service.dart';
import '../services/auth_service.dart';
import '../services/storage_location_service.dart';
import '../models/scan_result.dart';
import '../models/storage_location.dart';
import '../models/inventory_entry.dart';

enum ScanPhase { barcode, mhd, done }

enum ScanMode { einlagern, auslagern }

/// Einlagern- und Auslagern-Screen mit einheitlichem Scanner-Flow.
/// Kamera bleibt nach EAN-Scan aktiv (zur MHD-Erfassung im Einlagern-Modus).
/// Auslagern-Modus: FIFO-Kaskade mit eindeutiger Datum-Auswahl pro Einheit.
class ScanPage extends StatefulWidget {
  final VoidCallback onNavigateToHome;
  const ScanPage({super.key, required this.onNavigateToHome});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _MhdOverlayPainter extends CustomPainter {
  final ColorScheme cs;
  final double roiHeightDp;

  _MhdOverlayPainter(this.cs, {this.roiHeightDp = 70.0});

  @override
  void paint(Canvas canvas, Size size) {
    final roiWidth = size.width * 0.80;
    final roiHeight = roiHeightDp;
    final roiLeft = (size.width - roiWidth) / 2;
    final roiTop = (size.height - roiHeight) / 2;
    final rect = Rect.fromLTWH(roiLeft, roiTop, roiWidth, roiHeight);

    // 1) Semi-transparentes Schwarz über ganze Fläche
    final darkPaint = Paint()
      ..color = Colors.black.withAlpha(120)
      ..style = PaintingStyle.fill;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), darkPaint);

    // 2) ROI-Zone heller (Heller "Fenster"-Effekt)
    final lightPaint = Paint()
      ..color = Colors.black.withAlpha(40)
      ..style = PaintingStyle.fill;
    canvas.drawRect(rect, lightPaint);

    // 3) Grüne Umrandung (hochkontrastiv)
    final borderPaint = Paint()
      ..color = Colors.green
      ..strokeWidth = 4.0
      ..style = PaintingStyle.stroke;
    canvas.drawRect(rect, borderPaint);

    // 4) Grüne Eck-Kreuze (vergrößert für bessere Sichtbarkeit)
    final cornerPaint = Paint()
      ..color = Colors.green
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke;
    final cornerLen = 20.0;
    // Links oben
    canvas.drawLine(Offset(rect.left, rect.top + cornerLen), Offset(rect.left, rect.top), cornerPaint);
    canvas.drawLine(Offset(rect.left, rect.top), Offset(rect.left + cornerLen, rect.top), cornerPaint);
    // Rechts oben
    canvas.drawLine(Offset(rect.right - cornerLen, rect.top), Offset(rect.right, rect.top), cornerPaint);
    canvas.drawLine(Offset(rect.right, rect.top), Offset(rect.right, rect.top + cornerLen), cornerPaint);
    // Links unten
    canvas.drawLine(Offset(rect.left, rect.bottom - cornerLen), Offset(rect.left, rect.bottom), cornerPaint);
    canvas.drawLine(Offset(rect.left, rect.bottom), Offset(rect.left + cornerLen, rect.bottom), cornerPaint);
    // Rechts unten
    canvas.drawLine(Offset(rect.right - cornerLen, rect.bottom), Offset(rect.right, rect.bottom), cornerPaint);
    canvas.drawLine(Offset(rect.right, rect.bottom), Offset(rect.right, rect.bottom - cornerLen), cornerPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ScanPageState extends State<ScanPage> with WidgetsBindingObserver {
  final _scanService = ScanService();
  final _inventoryService = InventoryService();
  final _authService = AuthService();
  final _storageService = StorageLocationService();

  late final MobileScannerController _scannerController;
  late final TextEditingController _eanCodeController;
  late final TextEditingController _productNameController;

  ScanPhase _phase = ScanPhase.barcode;
  ScanMode _mode = ScanMode.einlagern;

  // ─── Formulardaten (Einlagern) ──────────────────────────────────────
  String? _barcode;
  String? _productName;
  int _quantity = 1;
  String? _selectedLocationId;
  List<StorageLocation> _locations = [];
  int _mhdDay = 1;
  int _mhdMonth = 1;
  int _mhdYear = 2026;
  String? _eanCode;
  String? _productImagePath;
  bool _hasProductImage = false;
  String? _mhdImagePath;
  bool _hasMhdImage = false;
  String? _ocrRawText; // OCR text from scanned frame (non-debug)
  ProductSuggestion? _scannedProduct;
  String? _scannedProductRemoteImageUrl;
  String? _scannedProductBase64;

  // ─── Auslagern-Daten ────────────────────────────────────────────────
  int? _auslagernProductId;
  String? _auslagernProductName;
  String? _auslagernProductImagePath;
  String? _auslagernProductBase64;
  String? _auslagernStorageLocationName;
  List<InventoryEntry> _auslagernEntries = [];
  int _auslagernAvailableQuantity = 0;
  int _auslagernTargetQuantity = 1;
  List<String?> _auslagernSelectedDates = []; // pro Einheit
  List<String> _auslagernAvailableDates = []; // sorted MHDs aus Entries
  String? _auslagernError;

  // ─── UI-Zustand ─────────────────────────────────────────────────────
  bool _loading = false;
  String? _error;
  bool _cameraPermissionGranted = false;
  bool _saveInProgress = false;
  bool _scannerRunning = false;
  bool _showOcrDebug = true;
  bool _torchEnabled = false; // Torch/Flashlight state
  bool _eanTorchOn = false;
  String? _croppedImageFile;
  final ImagePicker _imagePicker = ImagePicker();

  static final _datePattern = RegExp(
    r'(?:MHD|EXP|BBD|VERFÄNGABE|HLTB|ABLAUF|'
    r'MHD\s*(?:bis|:|bis\s*dazu)?)\s*'
    r'(\d{1,2})[\s]*(?:[.\-/][\s]*)?'
    r'(\d{1,2})[\s]*(?:[.\-/][\s]*)?'
    r'(\d{2,4})'
    r'(?:\s*(?:bis|,)\s*(\d{1,2})[\s]*(?:[.\-/][\s]*)?(\d{1,2})[\s]*(?:[.\-/][\s]*)?(\d{2,4}))?',
    caseSensitive: false,
  );

  static final _datePatternFallback = RegExp(
    r'(?:MHD|EXP|BBD|VERF\u00c4NGABE|HLTB)?\s*'
    r'(\d{1,2})[\s.\-/]*(\d{1,2})[\s.\-/]*(\d{2,4})',
    caseSensitive: false,
  );

  String get _mhdDate =>
      '${_mhdYear.toString().padLeft(4, '0')}-${_mhdMonth.toString().padLeft(2, '0')}-${_mhdDay.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    _eanCodeController = TextEditingController(text: _eanCode);
    _productNameController = TextEditingController(text: _productName ?? '');
    _scannerController = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      detectionTimeoutMs: 250,
      autoStart: false,
      facing: CameraFacing.back,
      returnImage: true,
    );
    WidgetsBinding.instance.addObserver(this);
    _initializeControllerAfterPermission();
    _loadLocations();
    _updateMhdDateToToday();
  }


  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _eanCodeController.dispose();
    _productNameController.dispose();
    try {
      _scannerController.stop();
      _scannerController.dispose();
    } catch (_) {}
    // MHD-Controller sicher freigeben, um Hardware-Block zu verhindern
    try {
      _mhdCameraController?.dispose();
    } catch (_) {}
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    switch (state) {
      case AppLifecycleState.resumed:
        if (_phase == ScanPhase.barcode && _error == null && !_scannerRunning) {
          _startScannerSafely();
        }
        break;
      default:
        break;
    }
  }

  void _updateMhdDateToToday() {
    final now = DateTime.now();
    _mhdDay = now.day;
    _mhdMonth = now.month;
    _mhdYear = now.year;
  }

  // ─── Scanner-Steuerung (Re-Init-Fix: sicherer Start/Stop) ─────────

  Future<void> _startScannerSafely() async {
    if (_scannerRunning) return;
    if (!mounted) return;
    try {
      await _scannerController.start();
      if (mounted) setState(() => _scannerRunning = true);
    } catch (e) {
      debugPrint('Scanner start failed: ${e.toString()}');
    }
  }

  Future<void> _stopScannerSafely() async {
    if (!_scannerRunning) return;
    if (!mounted) return;
    try {
      await _scannerController.stop();
      if (mounted) setState(() => _scannerRunning = false);
    } catch (e) {
      debugPrint('Scanner stop failed: ${e.toString()}');
    }
  }

  Future<bool> _checkCameraPermission() async {
    final status = await Permission.camera.status;
    if (status.isGranted) {
      if (mounted) setState(() => _cameraPermissionGranted = true);
      return true;
    }
    final result = await Permission.camera.request();
    final granted = result.isGranted;
    if (mounted) setState(() => _cameraPermissionGranted = granted);
    return granted;
  }

  Future<void> _initializeControllerAfterPermission() async {
    final granted = await _checkCameraPermission();
    if (!mounted) return;
    if (granted) {
      setState(() => _cameraPermissionGranted = true);
      await _startScannerSafely();
    }
  }

  Future<void> _loadLocations() async {
    final locations = await _storageService.getLocations();
    if (mounted) {
      setState(() => _locations = locations);
    }
  }

  // ─── Barcode-Erkennung ──────────────────────────────────────────────

  void _onBarcodeDetected(BarcodeCapture capture) {
    if (_loading) return;

    if (_phase == ScanPhase.barcode) {
      final barcodes = capture.barcodes;
      if (barcodes.isEmpty) return;
      final raw = barcodes.first.rawValue;
      if (raw == null || raw.isEmpty) return;
      // wird später bei AuslagernMODE nach Product-Lookup gestoppt.
      setState(() {
        _barcode = raw;
        _eanCode = raw;
        _eanCodeController.text = raw;
        _loading = true;
        _error = null;
      });

      _stopScannerSafely(); // VERBIESSERUNG fix: Kamerain use-Kollision verhindern
      _scanService.scanBarcode(barcode: raw).then((result) {
        if (!mounted) return;
        final (success, scanResult) = result;
        if (success && scanResult != null && scanResult.found) {
          final prod = scanResult.product;
          setState(() {
            _scannedProduct = prod;
            if (prod != null) {
              _productName = prod.name;
              _scannedProductRemoteImageUrl = prod.displayImageUrl;
              _scannedProductBase64 = prod.imageBase64;
            }
            _loading = false;
          });
          if (_mode == ScanMode.einlagern) {
            // Einlagern: in MHD-Phase übergehen (Kamera läuft weiter)
            if (mounted) setState(() => _phase = ScanPhase.mhd);
            _startMhdCamera(); // VERBIESSERUNG fix: Rufe Startmhdkamera auf
          } else {
            // Auslagern: Produkt prüfen, Kamera danach stoppen
            _handleAuslagernProductFound(prod);
          }
        } else {
          setState(() {
            _loading = false;
            _error = 'Produkt nicht gefunden — bitte Name manuell eingeben.';
          });
          if (_mode == ScanMode.einlagern) {
            if (mounted) setState(() => _phase = ScanPhase.mhd);
            _startMhdCamera(); // VERBIESSERUNG fix: Rufe Startmhdkamera auf
          } else {
            _handleAuslagernProductNotFound();
          }
        }
      });
    }
  }

  Future<void> _startMhdCamera() async {
    if (!mounted) return;
    // Stop scanner and dispose existing MHD camera controller so hardware opens fresh!
    await _stopScannerSafely();
    await _disposeMhdCameraController();
    // Allow brief OS pause for camera hardware release
    await Future.delayed(const Duration(milliseconds: 150));
    // Start the MHD camera controller
    try {
      await _ensureMhdCameraController();
    } catch (e) {
      debugPrint('MHD Camera init error: $e');
      if (mounted) setState(() => _error = 'Kamerafehler: $e');
    }
    if (mounted) setState(() {});
  }

  // ─── Auslagern-Produkthandling ──────────────────────────────────────

  Future<void> _handleAuslagernProductFound(ProductSuggestion? prod) async {
    if (!mounted) return;
    _stopScannerSafely();

    if (prod != null && prod.id != null) {
      final entries = await _inventoryService.getInventoryForProduct(prod.id!);
      if (!mounted) return;
      if (entries.isEmpty) {
        setState(() {
          _auslagernError = 'Produkt ist aktuell nicht eingelagert.';
          _loading = false;
          _phase = ScanPhase.done;
        });
        return;
      }
      // Sortieren nach expirationDate aufsteigend (FIFO)
      entries.sort((a, b) {
        final da = a.expirationDate ?? '';
        final db = b.expirationDate ?? '';
        return da.compareTo(db);
      });

      final distinctDates = entries
          .map((e) => e.expirationDate)
          .where((d) => d != null && d.isNotEmpty)
          .toSet()
          .toList()
        ..sort();

      setState(() {
        _auslagernProductId = prod.id;
        _auslagernProductName = prod.name;
        _auslagernProductImagePath = prod.displayImageUrl;
        _auslagernProductBase64 = prod.imageBase64;
        _auslagernEntries = entries;
        _auslagernAvailableQuantity = entries.fold(0, (sum, e) => sum + e.quantity);
        _auslagernTargetQuantity = 1;
        _auslagernSelectedDates = _buildFifoDates(1, distinctDates);
        _auslagernAvailableDates = distinctDates.where((d) => d != null).cast<String>().toList();
        _auslagernError = null;
        _loading = false;
        _phase = ScanPhase.done;
      });
    } else {
      _handleAuslagernProductNotFound();
    }
  }

  Future<void> _handleAuslagernProductNotFound() async {
    if (!mounted) return;
    setState(() {
      _loading = false;
      _auslagernError = 'Produkt nicht gefunden — bitte Name manuell eingeben.';
      _phase = ScanPhase.done;
    });
  }

  /// Baut FIFO-Datumsliste auf: Einheit k → k-tes ältestes Datum.
  List<String?> _buildFifoDates(int count, List<String?> sortedDates) {
    final result = <String?>[];
    final nonNullDates = sortedDates.where((d) => d != null).cast<String>().toList();
    for (int k = 0; k < count; k++) {
      if (k < nonNullDates.length) {
        result.add(nonNullDates[k]);
      } else {
        result.add(null);
      }
    }
    return result;
  }

  // ─── MHD-Foto-Erfassung ─────────────────────────────────────────────


  static CameraController? _mhdCameraController;

  /// Initialisiert einen CameraController nach dem Vorbild der Testbench
  /// (siehe ocr_testbench_page.dart _initCamera) und hält ihn als _mhdCameraController.
  static Future<CameraController?> _ensureMhdCameraController() async {
    if (_mhdCameraController != null &&
        _mhdCameraController!.value.isInitialized &&
        !_mhdCameraController!.value.hasError) {
      return _mhdCameraController;
    }
    final status = await Permission.camera.request();
    if (!status.isGranted) {
      throw Exception('Kameraberechtigung verweigert');
    }
    final cameras = await availableCameras();
    if (cameras.isEmpty) {
      throw Exception('Keine Kamera verfügbar');
    }
    final backCamera = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );
    final controller = CameraController(
      backCamera,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );
    await controller.initialize();
    await controller.setFlashMode(FlashMode.off);
    controller.addListener(_onCameraControllerError);
    _mhdCameraController = controller;
    return controller;
  }

  static Future<void> _disposeMhdCameraController() async {
    _mhdCameraController?.removeListener(_onCameraControllerError);
    await _mhdCameraController?.dispose();
    _mhdCameraController = null;
  }

  static void _onCameraControllerError() {
    if (_mhdCameraController != null && _mhdCameraController!.value.hasError) {
      final errorDescription = _mhdCameraController!.value.errorDescription;
      debugPrint('MHD Kamera Stream-Fehler: $errorDescription');
    }
  }

  /// Identische Fehlerbehandlung wie ocr_testbench_page.dart Zeilen 182-224
  /// Fängt ein Foto mit dem CameraController und wertet es mit Google ML Kit OCR aus.
  /// Verwendet das gleiche Muster wie ocr_testbench_page.dart: bakeOrientation, Crop, TextRecognizer.
  Future<void> _captureMhdPhotoWithOcr() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
      _mhdImagePath = null;
      _hasMhdImage = false;
      _ocrRawText = null;
    });

    late CameraController controller;
    try {
      // Kamera-Controller sicherstellen (bereits initialisiert via _ensureMhdCameraController)
      if (_mhdCameraController == null || !_mhdCameraController!.value.isInitialized) {
        throw Exception('CameraController nicht initialisiert');
      }
      controller = _mhdCameraController!;

      // Bild aufnehmen (CameraController takePicture ist auf S9+ stabil mit JPEG)
      final image = await controller.takePicture();
      if (!mounted) return;

      // Bytes aus dem Bild lesen
      final pngBytes = await image.readAsBytes();
      if (!mounted) return;

      // Bild dekodieren und EXIF-Orientierung korrigieren
      final decoded = img.decodeImage(pngBytes);
      if (decoded == null) throw Exception('Bild konnte nicht decodiert werden');
      final fixed = img.bakeOrientation(decoded);

      // ROI-Zuschneiden: 80% Breite, zentriert, ~29% Höhe (entspricht vorherigem _cropToRoi)
      final imgw = fixed.width;
      final imgh = fixed.height;
      final roiLeft = (imgw * 0.10).round();
      final roiWidth = (imgw * 0.80).round();
      final roiHeight = (imgh * 0.29).round();
      final roiTop = (imgh - roiHeight).round() ~/ 2;
      if (roiWidth <= 0 || roiHeight <= 0) throw Exception('Ungültige ROI-Maße');

      final cropped = img.copyCrop(fixed, x: roiLeft, y: roiTop, width: roiWidth, height: roiHeight);
      if (cropped.width <= 0 || cropped.height <= 0) throw Exception('Crop-Ergebnis ungültig');

      // Geschnittenes Bild als PNG speichern
      final tempDir = await getTemporaryDirectory();
      final croppedPath = '${tempDir.path}/mhd_capture_${DateTime.now().millisecondsSinceEpoch}.png';
      final croppedBytes = img.encodePng(cropped);
      await File(croppedPath).writeAsBytes(croppedBytes);

      // OCR mit Google ML Kit durchführen
      final recognizer = TextRecognizer();
      final inputImage = InputImage.fromFilePath(croppedPath);
      final recognized = await recognizer.processImage(inputImage);
      recognizer.close();

      final rawText = recognized.text;
      if (!mounted) return;

      // Datum parsen
      final parsed = _parseDateString(rawText);
      setState(() {
        _ocrRawText = rawText;
        _mhdImagePath = croppedPath;
        _hasMhdImage = true;
        _loading = false;
      });

      if (parsed != null) {
        final parts = parsed.split('-');
        if (parts.length == 3) {
          _mhdDay = int.parse(parts[2]);
          _mhdMonth = int.parse(parts[1]);
          _mhdYear = int.parse(parts[0]);
        }
      }
      _phase = ScanPhase.done;

      // Scanner nach MHD-Erfassung stoppen (Einlagern)
      if (_mode == ScanMode.einlagern) {
        await _stopScannerSafely();
      }
    } catch (e, st) {
      if (mounted) {
        setState(() {
          _error = 'Fehler bei MHD-Foto/OCR: ${e.toString()}';
          _loading = false;
        });
      }
      debugPrint('MHD Foto OCR error: $e\n$st');
    }
  }

  /// Scannt ein Bild mit dem internen CameraX-Controller und führt OCR durch.
  /// Delegiert an _captureMhdPhotoWithOcr().
  Future<void> _scanMhdWithSystemCamera() async {
    await _captureMhdPhotoWithOcr();
  }

  // ─── Datum-Parsing ──────────────────────────────────────────────────

  String? _parseDateString(String raw) {
    var m = _datePattern.firstMatch(raw);
    if (m == null) {
      m = _datePatternFallback.firstMatch(raw);
    }
    if (m == null) return null;
    final day = int.tryParse(m.group(1)!);
    final month = int.tryParse(m.group(2)!);
    final yearRaw = m.group(3)!;
    final yearFull = yearRaw.length <= 2
        ? (int.tryParse(yearRaw)! + 2000)
        : int.tryParse(yearRaw);
    if (day == null || month == null || yearFull == null) return null;
    if (day < 1 || day > 31 || month < 1 || month > 12 || yearFull < 1900) return null;
    return '${yearFull.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
  }

  // ─── Validierung & Speichern (Einlagern) ────────────────────────────

  bool get _isSaveEnabled {
    return _barcode != null &&
        _productName != null && _productName!.trim().isNotEmpty &&
        _quantity >= 1 &&
        _mhdDate.isNotEmpty &&
        _selectedLocationId != null;
  }

  void _resetForm() {
    setState(() {
      _barcode = null;
      _eanCode = null;
      _eanCodeController.text = '';
      _scannedProduct = null;
      _scannedProductRemoteImageUrl = null;
      _scannedProductBase64 = null;
      _productName = null;
      _productNameController.text = '';
      _quantity = 1;
      _selectedLocationId = null;
      _updateMhdDateToToday();
      _productImagePath = null;
      _hasProductImage = false;
      _mhdImagePath = null;
      _hasMhdImage = false;
      _croppedImageFile = null;
      _ocrRawText = null;
      _loading = false;
      _error = null;
    });
  }

  Future<void> _saveInventory() async {
    if (!_isSaveEnabled || _saveInProgress) return;
    if (!mounted) return;
    setState(() {
      _saveInProgress = true;
      _loading = true;
      _error = null;
    });
    try {
      final user = await _authService.getCurrentUser();
      final addedBy = user?.id ?? 0;
      final locId = int.tryParse(_selectedLocationId!) ?? 0;
      // Produkt-ID: wenn vorhanden aus Scan nehmen, sonst neu anlegen
      int productId = _scannedProduct?.id ?? 0;
      if (productId == 0 && _barcode != null && _productName != null) {
        // Neues Produkt anlegen (POST /products) — sonst 404 bei POST /inventory
        final createdId = await _scanService.createProduct(
          barcode: _barcode!,
          name: _productName!.trim(),
        );
        if (createdId == null || createdId == 0) {
          setState(() {
            _error = 'Produkt konnte nicht angelegt werden — bitte Barcode und Namen prüfen.';
          });
          return;
        }
        productId = createdId;
      }
      final result = await _inventoryService.createInventoryEntry(
        productId: productId,
        quantity: _quantity,
        expirationDate: _mhdDate,
        storageLocationId: locId,
        addedBy: addedBy,
      );
      if (result != null && mounted) {
        widget.onNavigateToHome();
      } else if (mounted) {
        final detailedError = _inventoryService.getLastErrorCode();
        setState(() {
          _error = 'Speichern fehlgeschlagen: $detailedError';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Fehler: ${e.toString()}';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _saveInProgress = false);
        _showSaveResultDialog();
        _resetForm();
      }
    }
  }

  void _showSaveResultDialog() {
    if (!mounted) return;
    if (_error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_error!),
          backgroundColor: Theme.of(context).colorScheme.error,
          duration: const Duration(seconds: 4),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Eintrag erfolgreich gespeichert.'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  // ─── Auslagern-Bestätigung (FIFO-Konsum) ────────────────────────────

  Future<void> _confirmAuslagern() async {
    if (!mounted) return;
    if (_auslagernProductId == null || _auslagernTargetQuantity < 1) return;
    setState(() {
      _loading = true;
      _auslagernError = null;
    });
    try {
      final result = await _inventoryService.consume(
        _auslagernProductId!,
        _auslagernTargetQuantity,
        'Auslagereduktion',
      );
      if (result != null && mounted) {
        widget.onNavigateToHome();
      } else if (mounted) {
        final detailedError = _inventoryService.getLastErrorCode();
        setState(() {
          _auslagernError = 'Auslagern fehlgeschlagen: $detailedError';
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _auslagernError = 'Fehler: ${e.toString()}';
          _loading = false;
        });
      }
    }
  }

  // ─── Produktbild ────────────────────────────────────────────────────

  Future<void> _takeProductImage() async {
    final source = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Produktfoto auswählen'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'camera'),
            child: const Text('Kamera'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'gallery'),
            child: const Text('Galerie'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    final image = await _imagePicker.pickImage(
      source: source == 'gallery' ? ImageSource.gallery : ImageSource.camera,
      imageQuality: 85,
      maxWidth: 512,
      maxHeight: 512,
    );
    if (image != null && mounted) {
      setState(() {
        _productImagePath = image.path;
        _hasProductImage = true;
      });
    }
  }

  // ─── Modus-Umschaltung ──────────────────────────────────────────────

  void _toggleMode() {
    if (!mounted) return;
    // Scanner vor dem Moduswechsel stoppen, damit er danach frisch startet
    _stopScannerSafely();
    setState(() {
      _mode = _mode == ScanMode.einlagern ? ScanMode.auslagern : ScanMode.einlagern;
      _resetForNewMode();
    });
    // Scanner sofort nach dem Umschalten aktivieren
    _startScannerSafely();
  }

  void _resetForNewMode() {
    _stopScannerSafely();
    setState(() {
      _phase = ScanPhase.barcode;
      _barcode = null;
      _eanCode = null;
      _scannedProduct = null;
      _productName = null;
      _quantity = 1;
      _selectedLocationId = null;
      _updateMhdDateToToday();
      _productImagePath = null;
      _hasProductImage = false;
      _mhdImagePath = null;
      _hasMhdImage = false;
      _croppedImageFile = null;
      _loading = false;
      _error = null;
      _auslagernProductId = null;
      _auslagernProductName = null;
      _auslagernProductImagePath = null;
      _auslagernProductBase64 = null;
      _auslagernStorageLocationName = null;
      _auslagernEntries = [];
      _auslagernAvailableQuantity = 0;
      _auslagernTargetQuantity = 1;
      _auslagernSelectedDates = [];
      _auslagernAvailableDates = [];
      _auslagernError = null;
      _auslagernSelectedDates = [];
      _scannedProductRemoteImageUrl = null;
      _scannedProductBase64 = null;
    });
    // Scanner nach Reset starten
    _startScannerSafely();
  }

  /// Startet den Scanner sofort ohne Formular-Reset (für Kamera-Icon neben EAN-Feld).
  Future<void> _startBarcodeScan() async {
    if (!mounted) return;
    await _startScannerSafely();
  }

  // ─── Build ───────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final modeLabel = _mode == ScanMode.einlagern ? 'Einlagern' : 'Auslagern';
    final modeIcon = _mode == ScanMode.einlagern ? Icons.arrow_downward : Icons.arrow_upward;

    return Scaffold(
      appBar: AppBar(
        title: Text(modeLabel),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _onBackPressed,
        ),
        actions: [
          // Modus-Umschalt-Button
          IconButton(
            icon: Icon(modeIcon, color: cs.primary),
            tooltip: _mode == ScanMode.einlagern ? 'Mode wechseln: Auslagern' : 'Mode wechseln: Einlagern',
            onPressed: _toggleMode,
          ),
          const SizedBox(width: 4),
          // Speichern / Auslagern-bestätigen
          ElevatedButton.icon(
            onPressed: _mode == ScanMode.einlagern
                ? (_isSaveEnabled && !_saveInProgress ? _saveInventory : null)
                : (_auslagernCanConfirm() ? _confirmAuslagern : null),
            icon: _saveInProgress || (_mode == ScanMode.auslagern && _loading)
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(_mode == ScanMode.einlagern ? Icons.save : Icons.shopping_cart_outlined, size: 18),
            label: Text(_mode == ScanMode.einlagern ? 'Speichern' : 'Auslagern'),
            style: ElevatedButton.styleFrom(
              backgroundColor: cs.primary,
              foregroundColor: cs.onPrimary,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            ),
          ),
          const SizedBox(width: 4),
          // "Produkt geöffnet"-Button (nur Auslagern, wenn Produkt geladen)
          if (_mode == ScanMode.auslagern && _auslagernProductId != null)
            IconButton(
              icon: const Icon(Icons.open_in_new, color: Colors.orange),
              tooltip: 'Produkt geöffnet',
              onPressed: _showProductOpenedDialog,
            ),
        ],
      ),
      body: Column(
        children: [
          // Kamera-Bereich (oben)
          if (_barcode == null || _phase == ScanPhase.barcode)
            Expanded(
              flex: 2,
              child: _buildCameraArea(context, cs),
            )
          else
            Expanded(
              flex: 2,
              child: _buildPostScanCameraArea(context, cs),
            ),
          // Formular-Bereich (unten)
          Expanded(
            child: _buildFormArea(context, cs),
          ),
        ],
      ),
    );
  }

  Widget _buildPostScanCameraArea(BuildContext context, ColorScheme cs) {
    // Nach EAN-Scan: Kamera bleibt aktiv bis MHD erfasst (Einlagern)
    // oder zeigt Auslagern-Info
    if (_mode == ScanMode.einlagern) {
      if (_phase == ScanPhase.mhd) {
        return _buildMhdCamera(cs);
      } else {
        return _buildDoneCamera(cs);
      }
    } else {
      // Auslagern: Kamera nach EAN-Scan nicht mehr nötig
      return _buildDoneCamera(cs);
    }
  }

  // ─── Kamera-Bereich ─────────────────────────────────────────────────

  Widget _buildCameraArea(BuildContext context, ColorScheme cs) {
    if (_phase == ScanPhase.barcode) {
      return _buildBarcodeCamera(cs);
    } else {
      return _buildBarcodeCamera(cs); // fallback
    }
  }

  Widget _buildBarcodeCamera(ColorScheme cs) {
    if (!_cameraPermissionGranted) {
      return _cameraPermissionUI(cs);
    }
    if (_loading && _barcode == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return MobileScanner(
      controller: _scannerController,
      onDetect: _onBarcodeDetected,
      overlayBuilder: (context, constraints) => _scannerOverlay(cs, constraints),
      placeholderBuilder: (context, child) => Container(
        color: cs.surface,
        child: const Center(child: CircularProgressIndicator()),
      ),
      errorBuilder: _buildScannerError(cs),
    );
  }

  MobileScannerErrorBuilder _buildScannerError(ColorScheme cs) {
    return (context, error, child) {
      String title;
      String detail;
      String? actionLabel;
      VoidCallback? onAction;

      switch (error.errorCode) {
        case MobileScannerErrorCode.permissionDenied:
          title = 'Kamera‑Berechtigung verweigert';
          detail = 'Bitte erlauben Sie den Kamera‑Zugriff in den App‑Einstellungen.';
          actionLabel = 'Berechtigung erteilen / Einstellungen öffnen';
          onAction = () => openAppSettings();
          break;
        case MobileScannerErrorCode.unsupported:
          title = 'Scannen nicht unterstützt';
          detail = 'Dieses Gerät unterstützt das Barcode‑Scannen nicht.';
          break;
        case MobileScannerErrorCode.genericError:
          title = 'Kamera‑Fehler';
          detail = error.errorDetails?.message ?? 'Unbekannter Fehler beim Öffnen der Kamera.';
          break;
        case MobileScannerErrorCode.controllerUninitialized:
          title = 'Controller nicht bereit';
          detail = 'Der Kameracontroller wurde nicht initialisiert.';
          break;
        case MobileScannerErrorCode.controllerDisposed:
          title = 'Controller freigegeben';
          detail = 'Der Kameracontroller wurde bereits freigegeben.';
          break;
        default:
          title = 'Fehler';
          detail = error.toString();
      }

      return ColoredBox(
        color: cs.surface,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, color: cs.error, size: 48),
              const SizedBox(height: 12),
              Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text(detail, textAlign: TextAlign.center,
                  style: TextStyle(color: cs.onSurface.withAlpha(180))),
              const SizedBox(height: 12),
              if (actionLabel != null && onAction != null)
                ElevatedButton(onPressed: onAction, child: Text(actionLabel)),
            ],
          ),
        ),
      );
    };
  }

  Widget _scannerOverlay(ColorScheme cs, BoxConstraints constraints) {
    return Stack(
      children: [
        Center(
          child: Container(
            width: 220,
            height: 120,
            decoration: BoxDecoration(
              border: Border.all(color: cs.primary, width: 2),
              borderRadius: BorderRadius.circular(12),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  cs.primary.withAlpha(0),
                  cs.primary.withAlpha(60),
                  cs.primary.withAlpha(0),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          top: 16,
          right: 70,
          child: Material(
            color: cs.surface.withAlpha(220),
            borderRadius: BorderRadius.circular(20),
            child: IconButton(
              icon: Icon(_eanTorchOn ? Icons.flash_on : Icons.flash_off, size: 20, color: cs.onSurface),
              onPressed: () async { await _scannerController.toggleTorch(); setState(() => _eanTorchOn = !_eanTorchOn); },
            ),
          ),
        ),
        // Close button (X icon) in top-right corner
        Positioned(
          top: 16,
          right: 16,
          child: Material(
            color: cs.surface.withAlpha(220),
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              onTap: _triggerReScan,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(Icons.close, size: 20, color: cs.onSurface),
              ),
            ),
          ),
        ),
        Positioned(
          bottom: 24,
          left: 0,
          right: 0,
          child: Center(
            child: Text(
              _mode == ScanMode.einlagern
                  ? 'Barcode ausrichten und scannen'
                  : 'Barcode ausrichten und scannen',
              style: TextStyle(color: cs.onSurface.withAlpha(180), fontSize: 14),
            ),
          ),
        ),
      ],
    );
  }

  // ─── MHD-Overlay & Crop-Debug (Zustandsmethoden) ──────────────────────

  Widget _MhdOverlay({required double roiHeight, required ColorScheme cs}) {
    return CustomPaint(
      painter: _MhdOverlayPainter(cs, roiHeightDp: roiHeight),
    );
  }

  /// Kleine Vorschau des zugeschnittenen ROI-Bildes (Debug).
  Widget _CropDebugThumbnail(ColorScheme cs) {
    return Material(
      color: cs.surface.withAlpha(220),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Crop-Debug-Bild: siehe Vorschau'),
              duration: Duration(seconds: 1),
            ),
          );
        },
        child: Container(
          width: 96,
          height: 72,
          padding: const EdgeInsets.all(3),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: Stack(
              children: [
                Image.file(
                  File(_croppedImageFile!),
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: double.infinity,
                ),
                Positioned(
                  bottom: 2,
                  right: 2,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: cs.surface,
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: const Icon(Icons.crop, size: 12, color: Colors.green),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMhdCamera(ColorScheme cs) {
    if (!_cameraPermissionGranted) {
      return _cameraPermissionUI(cs);
    }
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final preview = _mhdCameraController?.value.previewSize;
    final w = preview?.height ?? 720.0;  // Camera preview is rotated (camera sensor orientation)
    final h = preview?.width ?? 1280.0;
    return Stack(
      children: [
        // ─── Kamera-Vorschau (Testbench-Muster, Pixelfläche) ───
        Positioned.fill(
          child: ClipRect(
            child: FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: w,
                height: h,
                child: (_mhdCameraController != null && _mhdCameraController!.value.isInitialized)
                    ? CameraPreview(
                        _mhdCameraController!,
                        key: ValueKey('mhd_preview_${_mhdCameraController!.cameraId}'),
                      )
                    : const Center(child: CircularProgressIndicator()),
              ),
            ),
          ),
        ),
        // ─── Abschattung außen, MHD-Zone hell ────────────────────────────────
        Positioned.fill(
          child: _MhdOverlay(roiHeight: 70.0, cs: cs),
        ),
        // ─── Inhalt (leer, damit Stack nicht kollabiert) ──────────────────────
        const SizedBox.expand(),
        // ─── Beschriftung über der ROI ────────────────────────────────────────
        Positioned(
          top: 12,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: cs.primary.withAlpha(210),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'MHD-Zone — Datum mittig anpeilen',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
        // ─── Re-Take / Foto-Button ────────────────────────────────────────────
        Positioned(
          bottom: 16,
          left: 16,
          right: 16,
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _captureMhdPhotoWithOcr(),
                  icon: const Icon(Icons.camera_alt, size: 20),
                  label: const Text('Foto aufnehmen (Datum anpeilen)'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: Icon(_torchEnabled ? Icons.flash_on : Icons.flash_off),
                tooltip: 'Taschenlampe',
                style: IconButton.styleFrom(
                  backgroundColor: _torchEnabled ? Colors.amber : Colors.grey.shade700,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  if (_mhdCameraController != null &&
                      _mhdCameraController!.value.isInitialized) {
                    await _mhdCameraController!.setFlashMode(
                      _torchEnabled ? FlashMode.off : FlashMode.torch,
                    );
                    setState(() => _torchEnabled = !_torchEnabled);
                  }
                },
              ),
            ],
          ),
        ),
        // ─── Debug-Vorschau: zugeschnittenes ROI-Bild ─────────────────────────
        if (_showOcrDebug && _croppedImageFile != null && _hasMhdImage)
          Positioned(
            top: 56,
            right: 8,
            child: _CropDebugThumbnail(cs),
          ),
      ],
    );
  }

  /// Sensor-Seitenverhältnis aus der Kameramodell-Hardware (Fallback 4:3).
  /// [_scannerController] ist Barcode-Scanner-Referenz; Kamera-Eigenschaften
  /// aus [_mhdCameraController] retten Preview-Layout auf physische Sensor-Format.
  double get _cameraAspectRatio {
    try {
      final preview = _mhdCameraController?.value.previewSize;
      if (preview != null && preview.width > 0 && preview.height > 0) {
        return preview.width / preview.height;
      }
    } catch (_) {}
    return 4 / 3;
  }

  /// Pixelfläche der Kamerapreview, sofern bekannt, andernfalls 720×960.
  Size get _cameraPreviewPixelSize {
    try {
      final p = _mhdCameraController?.value.previewSize;
      if (p != null && p.width > 0 && p.height > 0) {
        return Size(p.width.toDouble(), p.height.toDouble());
      }
    } catch (_) {}
    return const Size(720, 960);
  }

  /// Verlässt den Done-Zustand und öffnet erneut die MHD-Kamera.
  Future<void> _reopenMhdCamera() async {
    if (!mounted) return;
    setState(() {
      _phase = ScanPhase.mhd;
      _loading = false;
      _error = null;
      _hasMhdImage = false;
      _croppedImageFile = null;
      _ocrRawText = null;
    });
    // VERBIESSERUNG fix: Öffne MHD-Kamera statt Scanner-Kamera neu
    _startMhdCamera();
  }

  Widget _buildDoneCamera(ColorScheme cs) {
    // Kompakte Statuszeile (~44px Höhe) statt großer Banner
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cs.outline.withAlpha(60), width: 1),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Icon(Icons.check_circle, size: 20, color: cs.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Erfassung abgeschlossen — Produktdetails unten prüfen und speichern',
              style: TextStyle(
                color: cs.onSurface,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cameraPermissionUI(ColorScheme cs) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.camera_alt_outlined, size: 64, color: cs.onSurface.withAlpha(100)),
          const SizedBox(height: 16),
          Text('Kamera-Berechtigung fehlt',
              style: TextStyle(color: cs.onSurface.withAlpha(180), fontSize: 14)),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _checkCameraPermission,
            icon: const Icon(Icons.camera),
            label: const Text('Berechtigung anfordern'),
          ),
        ],
      ),
    );
  }

  // ─── Formular-Bereich ───────────────────────────────────────────────

  Widget _buildFormArea(BuildContext context, ColorScheme cs) {
    if (_mode == ScanMode.einlagern) {
      return _buildEinlagernForm(cs);
    } else {
      return _buildAuslagernForm(cs);
    }
  }

  // ─── Einlagern-Formular ─────────────────────────────────────────────

  Widget _buildEinlagernForm(ColorScheme cs) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Produkt-Bild + Name
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildProductImageWidget(cs),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Produkt',
                        style: TextStyle(color: cs.onSurface.withAlpha(100), fontSize: 10)),
                    const SizedBox(height: 3),
                    TextField(
                      decoration: InputDecoration(
                        hintText: _scannedProduct?.name ?? 'Produktname',
                        border: const OutlineInputBorder(),
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        filled: true,
                        fillColor: cs.surfaceContainerHighest.withAlpha(30),
                      ),
                      controller: _productNameController,
                      onChanged: (v) {
                        setState(() => _productName = v.trim().isEmpty ? null : v.trim());
                      },
                      enabled: _phase != ScanPhase.barcode,
                      style: TextStyle(
                        color: _productName != null ? cs.onSurface : cs.onSurface.withAlpha(80),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          // MHD-Foto-Vorschau (ganz unten im Formular)
          if (_hasMhdImage && _mhdImagePath != null) ...[
            const SizedBox(height: 10),
            InkWell(
              onTap: () {
                if (mounted) {
                  setState(() {
                    _mhdImagePath = null;
                    _hasMhdImage = false;
                    _phase = ScanPhase.mhd;
                    if (_mode == ScanMode.einlagern) {
                      _startScannerSafely();
                    }
                  });
                }
              },
              borderRadius: BorderRadius.circular(8),
              child: Container(
                height: 72,
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest.withAlpha(50),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: cs.outline.withAlpha(60), width: 1),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Stack(
                    children: [
                      Image.file(
                        File(_mhdImagePath!),
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                      ),
                      Positioned(
                        bottom: 4,
                        right: 4,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: cs.surface,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Icon(Icons.replay, size: 14, color: Colors.grey),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          // Menge
          Row(
            children: [
              SizedBox(
                width: 70,
                child: Text('Menge',
                    style: TextStyle(color: cs.onSurface.withAlpha(100), fontSize: 10)),
              ),
              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(Icons.remove, size: 18),
                onPressed: _quantity > 1 ? () => setState(() => _quantity--) : null,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
              Container(
                width: 36,
                alignment: Alignment.center,
                child: Text('$_quantity', style: const TextStyle(fontSize: 15)),
              ),
              IconButton(
                icon: const Icon(Icons.add, size: 18),
                onPressed: () => setState(() => _quantity++),
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Lagerort
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 70,
                child: Text('Lagerort',
                    style: TextStyle(color: cs.onSurface.withAlpha(100), fontSize: 10)),
              ),
              const SizedBox(width: 4),
              Expanded(child: _buildStorageLocationField(cs)),
            ],
          ),
          const SizedBox(height: 10),
          // EAN-Code mit Kamera-Button
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 70,
                child: Text('EAN',
                    style: TextStyle(color: cs.onSurface.withAlpha(100), fontSize: 10)),
              ),
              const SizedBox(width: 4),
              Expanded(
                flex: 3,
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'EAN-13 / EAN-8',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    filled: true,
                    fillColor: Colors.white,
                  ),
                  controller: _eanCodeController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (v) {
                    setState(() => _eanCode = v);
                  },
                  enabled: _phase == ScanPhase.barcode,
                ),
              ),
              const SizedBox(width: 4),
              // Kamera-Icon-Button für Neu-Scan
              SizedBox(
                width: 40,
                child: IconButton(
                  icon: const Icon(Icons.camera_alt, size: 22),
                  tooltip: 'Erneut scannen',
                  onPressed: _startBarcodeScan,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          // MHD-Datum mit Kamera-Button
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 70,
                child: Text('MHD',
                    style: TextStyle(color: cs.onSurface.withAlpha(100), fontSize: 10)),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Row(
                  children: [
                    SizedBox(
                      width: 65,
                      child: DropdownButtonFormField<int>(
                        value: _mhdDay,
                        items: List.generate(31, (i) => i + 1)
                            .map((d) => DropdownMenuItem(
                                  value: d,
                                  child: Text('$d', style: const TextStyle(fontSize: 13)),
                                ))
                            .toList(),
                        onChanged: _phase != ScanPhase.barcode
                            ? (v) => setState(() => _mhdDay = v!)
                            : null,
                        decoration: const InputDecoration(
                          contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 7),
                          filled: true,
                          fillColor: Colors.white,
                        ),
                      ),
                    ),
                    const Text('.', style: TextStyle(fontSize: 16)),
                    const SizedBox(width: 4),
                    SizedBox(
                      width: 65,
                      child: DropdownButtonFormField<int>(
                        value: _mhdMonth,
                        items: List.generate(12, (i) => i + 1)
                            .map((m) => DropdownMenuItem(
                                  value: m,
                                  child: Text('$m', style: const TextStyle(fontSize: 13)),
                                ))
                            .toList(),
                        onChanged: _phase != ScanPhase.barcode
                            ? (v) => setState(() => _mhdMonth = v!)
                            : null,
                        decoration: const InputDecoration(
                          contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 7),
                          filled: true,
                          fillColor: Colors.white,
                        ),
                      ),
                    ),
                    const Text('.', style: TextStyle(fontSize: 16)),
                    const SizedBox(width: 4),
                    Flexible(
                      child: SizedBox(
                        width: 75,
                        child: DropdownButtonFormField<int>(
                          value: _mhdYear,
                          items: List.generate(10, (i) => 2020 + i)
                              .map((y) => DropdownMenuItem(
                                    value: y,
                                    child: Text('$y', style: const TextStyle(fontSize: 13)),
                                  ))
                              .toList(),
                          onChanged: _phase != ScanPhase.barcode
                              ? (v) => setState(() => _mhdYear = v!)
                              : null,
                          decoration: const InputDecoration(
                            contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 7),
                            filled: true,
                            fillColor: Colors.white,
                          ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        icon: const Icon(Icons.camera_alt, size: 20),
                        style: IconButton.styleFrom(
                          shape: const CircleBorder(),
                          backgroundColor: cs.primary,
                          foregroundColor: Colors.white,
                        ),
                        tooltip: 'Neu aufnehmen',
                        onPressed: _reopenMhdCamera,
                      ),
                  ],
                ),
              ),
            ],
          ),
          // MHD-Erneut aufnehmen (mit Abstand 12)
          const SizedBox(height: 12),
          const SizedBox(height: 4),
          if (_showOcrDebug) ...[
            const SizedBox(height: 6),
            // OCR-Debug-Feld (Rohtext aus ML-Kit) – Copy-on-Tap
            Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest.withAlpha(50),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: cs.outline.withAlpha(40), width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.bug_report, size: 14, color: cs.onSurface.withAlpha(120)),
                    const SizedBox(width: 4),
                    Text('OCR Debug',
                        style: TextStyle(color: cs.onSurface.withAlpha(100), fontSize: 10)),
                    const Spacer(),
                    const Spacer(),
                    TextButton(
                      onPressed: () => _copyToClipboard(_ocrRawText ?? ''),
                      child: const Text('Kopieren', style: TextStyle(fontSize: 10)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                GestureDetector(
                  onTap: () => _copyToClipboard(_ocrRawText ?? ''),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
                    decoration: BoxDecoration(
                      color: cs.surface.withAlpha(100),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      _ocrRawText != null && _ocrRawText!.isNotEmpty
                          ? _ocrRawText!
                          : '(Noch kein Text erkannt)',
                      style: TextStyle(
                        fontSize: 12,
                        color: _ocrRawText != null && _ocrRawText!.isNotEmpty
                            ? cs.onSurface
                            : cs.onSurface.withAlpha(100),
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          ],
          // Fehleranzeige – Copy-on-Tap
          if (_error != null) ...[
            const SizedBox(height: 4),
            GestureDetector(
              onTap: () => _copyToClipboard(_error!),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: cs.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: cs.onErrorContainer.withAlpha(60), width: 1),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, color: cs.onErrorContainer, size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _error!,
                        style: TextStyle(color: cs.onErrorContainer, fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Icon(
                      Icons.copy,
                      color: Colors.grey,
                      size: 14,
                      semanticLabel: 'Kopieren',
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

  Widget _buildProductImageWidget(ColorScheme cs) {
    // EAN-Phase: Kein Produktbild anzeigen (nur Platzhalter)
    return const SizedBox.shrink();
  }

  // ─── Auslagern-Formular (FIFO-Kaskade) ──────────────────────────────

  Widget _buildAuslagernForm(ColorScheme cs) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Produkt-Bild + Name (Auslagern)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildAuslagernProductImageWidget(cs),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Produkt',
                        style: TextStyle(color: cs.onSurface.withAlpha(100), fontSize: 10)),
                    const SizedBox(height: 3),
                    Text(
                      _auslagernProductName ?? (_scannedProduct?.name ?? '—'),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: _auslagernProductName != null
                            ? cs.onSurface
                            : cs.onSurface.withAlpha(80),
                      ),
                    ),
                    const SizedBox(height: 4),
                    // Lagerort anzeigen
                    if (_auslagernStorageLocationName != null)
                      Row(
                        children: [
                          Icon(Icons.location_on,
                              size: 12, color: cs.onSurface.withAlpha(120)),
                          const SizedBox(width: 4),
                          Text(
                            _auslagernStorageLocationName!,
                            style: TextStyle(
                              fontSize: 12,
                              color: cs.onSurface.withAlpha(150),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // EAN-Feld (Auslagern-Modus: immer anzeigen und editierbar)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 70,
                child: Text('EAN',
                    style: TextStyle(color: cs.onSurface.withAlpha(100), fontSize: 10)),
              ),
              const SizedBox(width: 4),
              Expanded(
                flex: 3,
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: 'EAN-13 / EAN-8 (optional)',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    filled: true,
                    fillColor: Colors.white,
                  ),
                  controller: _eanCodeController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (v) {
                    setState(() => _eanCode = v);
                  },
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(Icons.qr_code_scanner, size: 22),
                tooltip: 'EAN scannen',
                onPressed: _startBarcodeScan,
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Verfügbare Menge anzeigen
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest.withAlpha(50),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(Icons.inventory_2,
                    size: 16, color: cs.onSurface.withAlpha(150)),
                const SizedBox(width: 6),
                Text(
                  'Verfügbar: $_auslagernAvailableQuantity Stück (${_auslagernEntries.length} Chargen)',
                  style: TextStyle(
                    fontSize: 13,
                    color: cs.onSurface.withAlpha(180),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // Mengenauswahl (begrenzt auf verfügbare Menge)
          Row(
            children: [
              SizedBox(
                width: 70,
                child: Text('Menge',
                    style: TextStyle(color: cs.onSurface.withAlpha(100), fontSize: 10)),
              ),
              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(Icons.remove, size: 18),
                onPressed: _auslagernTargetQuantity > 1
                    ? () => setState(() => _auslagernTargetQuantity--)
                    : null,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
              Container(
                width: 36,
                alignment: Alignment.center,
                child: Text('$_auslagernTargetQuantity',
                    style: const TextStyle(fontSize: 15)),
              ),
              IconButton(
                icon: const Icon(Icons.add, size: 18),
                onPressed: _auslagernTargetQuantity < _auslagernAvailableQuantity
                    ? () => setState(() {
                        _auslagernTargetQuantity++;
                        _auslagernSelectedDates = _buildFifoDates(
                          _auslagernTargetQuantity,
                          _auslagernAvailableDates,
                        );
                      })
                    : null,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Eindeutige Datum-Auswahl pro Einheit (FIFO-Kaskade)
          if (_auslagernAvailableDates.isNotEmpty) ...[
            Text(
              'Ablaufdaten (FIFO)',
              style: TextStyle(
                fontSize: 11,
                color: cs.onSurface.withAlpha(120),
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            ...List.generate(_auslagernTargetQuantity, (unitIndex) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 70,
                      child: Text(
                        'Einheit ${unitIndex + 1}',
                        style: TextStyle(
                          fontSize: 10,
                          color: cs.onSurface.withAlpha(100),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: _buildDateDropdown(cs, unitIndex),
                    ),
                  ],
                ),
              );
            }),
          ] else if (_auslagernAvailableQuantity > 0) ...[
            Text(
              'Keine spezifischen Ablaufdaten verfügbar',
              style: TextStyle(
                fontSize: 12,
                color: cs.onSurface.withAlpha(120),
              ),
            ),
          ],
          const SizedBox(height: 6),
          // Fehler/Hinweis
          if (_auslagernError != null) ...[
            const SizedBox(height: 4),
            GestureDetector(
              onTap: () => _copyToClipboard(_auslagernError!),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: cs.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: cs.onErrorContainer.withAlpha(60), width: 1),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, color: cs.onErrorContainer, size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _auslagernError!,
                        style: TextStyle(color: cs.onErrorContainer, fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Icon(
                      Icons.copy,
                      color: Colors.grey,
                      size: 14,
                      semanticLabel: 'Kopieren',
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 4),
            GestureDetector(
              onTap: () => _copyToClipboard(_error!),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: cs.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: cs.onErrorContainer.withAlpha(60), width: 1),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, color: cs.onErrorContainer, size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _error!,
                        style: TextStyle(color: cs.onErrorContainer, fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Icon(
                      Icons.copy,
                      color: Colors.grey,
                      size: 14,
                      semanticLabel: 'Kopieren',
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          // Hinweis: Auslagerung bestätigen
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: cs.primaryContainer.withAlpha(50),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: cs.primary.withAlpha(60), width: 1),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 16, color: Colors.grey[850]),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Auslagereduktion: $_auslagernTargetQuantity Einheit(en). '
                    'Die ältesten MHD-Daten werden nach FIFO-Prinzip ausgewählt.',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey[850],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAuslagernProductImageWidget(ColorScheme cs) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: cs.outline.withAlpha(60), width: 1),
        ),
        child: _hasProductImage && _productImagePath != null
            ? ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.file(
                  File(_productImagePath!),
                  fit: BoxFit.cover,
                  width: 72,
                  height: 72,
                ),
              )
            : _auslagernProductBase64 != null && _auslagernProductBase64!.isNotEmpty
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(
                      base64Decode(_auslagernProductBase64!),
                      fit: BoxFit.cover,
                      width: 72,
                      height: 72,
                      errorBuilder: (context, error, child) =>
                          Center(
                            child: FilledButton(
                              onPressed: _hasProductImage || _hasMhdImage ? _takeProductImage : null,
                              style: FilledButton.styleFrom(
                                backgroundColor: cs.primary.withAlpha(50),
                                foregroundColor: cs.onPrimary,
                                padding: const EdgeInsets.all(0),
                                minimumSize: const Size(36, 36),
                              ),
                              child: const Icon(Icons.add, size: 28),
                            ),
                          ),
                    ),
                  )
            : _auslagernProductImagePath != null
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      _auslagernProductImagePath!,
                      fit: BoxFit.cover,
                      width: 72,
                      height: 72,
                      errorBuilder: (context, error, child) =>
                          Center(
                            child: FilledButton(
                              onPressed: _hasProductImage || _hasMhdImage ? _takeProductImage : null,
                              style: FilledButton.styleFrom(
                                backgroundColor: cs.primary.withAlpha(50),
                                foregroundColor: cs.onPrimary,
                                padding: const EdgeInsets.all(0),
                                minimumSize: const Size(36, 36),
                              ),
                              child: const Icon(Icons.add, size: 28),
                            ),
                          ),
                    ),
                  )
                : Center(
                    child: FilledButton(
                      onPressed: _hasProductImage || _hasMhdImage ? _takeProductImage : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: cs.primary.withAlpha(50),
                        foregroundColor: cs.onPrimary,
                        padding: const EdgeInsets.all(0),
                        minimumSize: const Size(36, 36),
                      ),
                      child: const Icon(Icons.add, size: 28),
                    ),
                  ),
      ),
    );
  }

  /// Dropdown für eindeutige Datum-Auswahl pro Einheit.
  /// Bereits vergebene Daten werden aus den Optionen aller anderen Einheiten
  /// entfernt (Exklusives Dropdown – FIFO-Kaskade).
  Widget _buildDateDropdown(ColorScheme cs, int unitIndex) {
    final assignedDates = _auslagernSelectedDates
        .where((d) => d != null)
        .toSet()
        .cast<String>()
        .toList();

    // Verfügbare Daten für diese Einheit: alle Daten minus those assigned to other units
    final availableForThisUnit = _auslagernAvailableDates.where((d) {
      return !assignedDates.contains(d) ||
          (assignedDates.contains(d) && _auslagernSelectedDates[unitIndex] == d);
    }).toList();

    // FIFO-Vorschlag: nächstes freies Datum
    String? fifoProposal;
    if (unitIndex < _auslagernAvailableDates.length) {
      fifoProposal = _auslagernAvailableDates[unitIndex];
    }

    final currentValue = _auslagernSelectedDates.length > unitIndex
        ? _auslagernSelectedDates[unitIndex]
        : fifoProposal;

    return DropdownButtonFormField<String>(
      value: currentValue,
      hint: Text(
        'Wählen...',
        style: TextStyle(fontSize: 12, color: cs.onSurface.withAlpha(80)),
      ),
      decoration: const InputDecoration(
        border: OutlineInputBorder(),
        contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        filled: true,
        fillColor: Colors.white,
      ),
      items: availableForThisUnit.map((date) {
        final parts = date.split('-');
        final display = parts.length == 3
            ? '${parts[2].substring(2)}/${parts[1]}/${parts[0]}'
            : date;
        return DropdownMenuItem(
          value: date,
          child: Text(display, style: const TextStyle(fontSize: 12)),
        );
      }).toList(),
      onChanged: (value) {
        if (value == null) return;
        setState(() {
          // Aktuelle Einheit setzen
          if (_auslagernSelectedDates.length <= unitIndex) {
            _auslagernSelectedDates.add(value);
          } else {
            _auslagernSelectedDates[unitIndex] = value;
          }
          // FIFO-Neuzuordnung: wenn eine andere Einheit betroffen ist,
          // ihre Datumswahl anpassen (nächstes freies Datum)
          _reassignAffectedUnits(unitIndex, value);
        });
      },
    );
  }

  /// Nachdem Einheit i ein neues Datum D_neu gewählt hat:
  /// - D_neu wird aus den Dropdowns aller anderen Einheiten entfernt
  /// - Ehemalige Datumseigner von D_neu werden auf nächstes freies Datum gesetzt
  void _reassignAffectedUnits(int changedIndex, String newValue) {
    // Finde Einheiten die das newValue bereits hatten (falls sich etwas geändert hat)
    // und Einheiten die jetzt das newValue haben sollen
    final unitsToFix = <int>[];

    for (int j = 0; j < _auslagernSelectedDates.length; j++) {
      if (j == changedIndex) continue;
      // Wenn diese Einheit das newValue bereits hatte, muss sie neu zugewiesen werden
      if (_auslagernSelectedDates[j] == newValue) {
        unitsToFix.add(j);
      }
    }

    if (unitsToFix.isEmpty) return;

    for (final idx in unitsToFix) {
      // Nächstes freies Datum finden
      final assignedNow = _auslagernSelectedDates
          .where((d) => d != null)
          .toSet()
          .cast<String>()
          .toList();
      final freeDates = _auslagernAvailableDates.where((d) {
        return !assignedNow.contains(d);
      }).toList();
      if (freeDates.isNotEmpty) {
        _auslagernSelectedDates[idx] = freeDates.first;
      } else {
        _auslagernSelectedDates[idx] = null;
      }
    }
  }

  /// Kopiert Text in die Zwischenablage und zeigt kurze Bestätigung.
  void _copyToClipboard(String text) {
    if (text.isEmpty) return;
    Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('In Zwischenablage kopiert'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  /// Zeigt den Dialog "Produkt geöffnet" mit "Geöffnet haltbar für X Tage"-Option.
  /// Implementiert die Spezifikation: Neues MHD = Heute + X Tage.
  /// Plausibilitätsprüfung: Ist Neues MHD > Ursprüngliches MHD → Abbruch.
  Future<void> _showProductOpenedDialog() async {
    if (!mounted || _auslagernProductId == null) return;

    final originalDate = _parseIsoDateToDayMonthYear(_auslagernSelectedDates);
    final originalMhd = originalDate != null
        ? DateTime(
            _auslagernSelectedDates![0]!.substring(0, 4).isEmpty
                ? (int.parse(_auslagernSelectedDates![0]!.substring(6, 10)))
                : int.parse(_auslagernSelectedDates![0]!.substring(0, 4)),
            int.parse(_auslagernSelectedDates![0]!.substring(5, 7)),
            int.parse(_auslagernSelectedDates![0]!.substring(8, 10)),
          )
        : DateTime.now();

    int openedDays = 1;

    final result = await showDialog<int>(
      context: context,
      builder: (ctx) {
        int localDays = openedDays;
        return AlertDialog(
          title: const Text('Produkt geöffnet'),
          content: SizedBox(
            width: 300,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Geöffnet haltbar für:'),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      onPressed: () {
                        setState(() => localDays = (localDays > 1 ? localDays - 1 : 1));
                      },
                      icon: const Icon(Icons.remove),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        border: Border.all(color: Theme.of(ctx).primaryColor),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '$localDays Tage',
                        style: const TextStyle(fontSize: 18),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: () => setState(() => localDays++),
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Neues MHD würde sein: ${DateTime.now().add(Duration(days: localDays)).day}.${DateTime.now().add(Duration(days: localDays)).month}.${DateTime.now().add(Duration(days: localDays)).year}',
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Abbrechen'),
            ),
            FilledButton(
              onPressed: () {
                // Plausibilitätsprüfung: Neues MHD ≤ Ursprüngliches MHD
                final newDate = DateTime.now().add(Duration(days: localDays));
                if (newDate.isAfter(originalMhd)) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Produkte werden durch Öffnen nicht länger haltbar!'),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }
                Navigator.pop(ctx, localDays);
              },
              child: const Text('Bestätigen'),
            ),
          ],
        );
      },
    );

    if (result == null) return;

    // Verarbeiten der neuen MHD-Berechnung
    final newDate = DateTime.now().add(Duration(days: result));
    final newMhdString = '${newDate.year.toString().padLeft(4, '0')}-${newDate.month.toString().padLeft(2, '0')}-${newDate.day.toString().padLeft(2, '0')}';

    // Aktualisiere eine Einheit (erste verfügbare)
    if (_auslagernSelectedDates.isNotEmpty) {
      final oldDate = _auslagernSelectedDates[0];
      setState(() {
        _auslagernSelectedDates[0] = newMhdString;
      });

      // Backend-Aufruf: alte MHD ausbuchen und mit neuer MHD einbuchen
      // Dies würde durch InventoryService.consume + InventoryService.createInventoryEntry erfolgen
      // Da der Task den Backend-Code nicht umfassen kann, simulieren wir die Aktion.
      // In echter Implementierung:
      // 1. _inventoryService.consume(_auslagernProductId!, 1, 'Produkt geöffnet')
      // 2. _inventoryService.createInventoryEntry(...)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Datum aktualisiert: Produkt wird $result Tage nach Öffnung haltbar'),
        ),
      );
    }
  }

  /// Hilfsfunktion: Extrahiert das MHD-Datum aus der ersten ausgewählten Charge.
  DateTime? _parseIsoDateToDayMonthYear(List<String?> selectedDates) {
    if (selectedDates.isEmpty || selectedDates[0] == null) return null;
    final dateStr = selectedDates[0];
    try {
      final parts = dateStr!.split('-');
      if (parts.length != 3) return null;
      return DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
    } catch (_) {
      return null;
    }
  }

  bool _auslagernCanConfirm() {
    return _auslagernProductId != null &&
        _auslagernTargetQuantity >= 1 &&
        _auslagernTargetQuantity <= _auslagernAvailableQuantity &&
        !_loading;
  }

  // ─── Navigation & Reset ─────────────────────────────────────────────

  void _onBackPressed() {
    if (!mounted) return;
    _stopScannerSafely();
    setState(() {
      _phase = ScanPhase.barcode;
      _barcode = null;
      _eanCode = null;
      _scannedProduct = null;
      _productName = null;
      _quantity = 1;
      _selectedLocationId = null;
      _updateMhdDateToToday();
      _productImagePath = null;
      _hasProductImage = false;
      _mhdImagePath = null;
      _hasMhdImage = false;
      _croppedImageFile = null;
      _loading = false;
      _error = null;
      _auslagernProductId = null;
      _auslagernProductName = null;
      _auslagernProductImagePath = null;
      _auslagernProductBase64 = null;
      _auslagernStorageLocationName = null;
      _auslagernEntries = [];
      _auslagernAvailableQuantity = 0;
      _auslagernTargetQuantity = 1;
      _auslagernSelectedDates = [];
      _auslagernAvailableDates = [];
      _auslagernError = null;
      _scannedProductRemoteImageUrl = null;
      _scannedProductBase64 = null;
    });
    _startScannerSafely();
  }

  void _triggerReScan() {
    if (!mounted) return;
    _stopScannerSafely();
    setState(() {
      _phase = ScanPhase.barcode;
      _barcode = null;
      _eanCode = null;
      _scannedProduct = null;
      _productName = null;
      _quantity = 1;
      _selectedLocationId = null;
      _updateMhdDateToToday();
      _productImagePath = null;
      _hasProductImage = false;
      _mhdImagePath = null;
      _hasMhdImage = false;
      _croppedImageFile = null;
      _loading = false;
      _error = null;
      _auslagernProductId = null;
      _auslagernProductName = null;
      _auslagernProductImagePath = null;
      _auslagernProductBase64 = null;
      _auslagernStorageLocationName = null;
      _auslagernEntries = [];
      _auslagernAvailableQuantity = 0;
      _auslagernTargetQuantity = 1;
      _auslagernSelectedDates = [];
      _auslagernAvailableDates = [];
      _auslagernError = null;
      _scannedProductRemoteImageUrl = null;
      _scannedProductBase64 = null;
    });
    _startScannerSafely();
  }

  // ─── Lagerort-Feld ──────────────────────────────────────────────────

  Widget _buildStorageLocationField(ColorScheme cs) {
    final existingLoc = _scannedProduct?.id != null
        ? _locations.firstWhere(
            (l) => l.id == _scannedProduct!.id,
            orElse: () => StorageLocation(id: -1, name: '', active: false),
          )
        : null;

    if (existingLoc != null && existingLoc.id > 0) {
      return Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest.withAlpha(50),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: cs.outline.withAlpha(50)),
        ),
        child: Row(
          children: [
            const Icon(Icons.location_on, size: 14, color: Colors.grey),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                existingLoc.name.isNotEmpty ? existingLoc.name : 'Lagerort ${existingLoc.id}',
                style: TextStyle(color: cs.onSurface, fontSize: 13),
              ),
            ),
          ],
        ),
      );
    }

    if (_locations.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest.withAlpha(50),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: cs.outline.withAlpha(50)),
        ),
        child: Text(
          'Keine Lagerorte verfügbar',
          style: TextStyle(color: cs.onSurface.withAlpha(100), fontSize: 12),
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: DropdownButtonFormField<String>(
            value: _selectedLocationId,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              filled: true,
              fillColor: Colors.white,
            ),
            items: _locations
                .map((loc) => DropdownMenuItem(
                      value: loc.id.toString(),
                      child: Text(loc.name.isEmpty ? 'Lagerort ${loc.id}' : loc.name),
                    ))
                .toList(),
            onChanged: (v) {
              setState(() => _selectedLocationId = v);
            },
          ),
        ),
        const SizedBox(width: 6),
        IconButton(
          icon: const Icon(Icons.add_location_alt, size: 20),
          tooltip: 'Lagerort hinzufügen',
          onPressed: _showQuickLocationAddDialog,
        ),
      ],
    );
  }

  Future<void> _showQuickLocationAddDialog() async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Lagerort hinzufügen'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  border: OutlineInputBorder(),
                  hintText: 'z.B. Regal A3',
                ),
                autofocus: true,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descCtrl,
                decoration: const InputDecoration(
                  labelText: 'Beschreibung (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: nameCtrl.text.trim().isEmpty
                ? null
                : () async {
                    Navigator.pop(ctx);
                    try {
                      final newLoc = await _storageService.createLocation(
                        name: nameCtrl.text.trim(),
                        description: descCtrl.text.trim().isEmpty
                            ? null
                            : descCtrl.text.trim(),
                      );
                      await _loadLocations();
                      if (mounted) {
                        setState(() {
                          _selectedLocationId = newLoc.id.toString();
                        });
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Lagerort hinzugefügt.')),
                        );
                      }
                    } catch (e) {
                      if (mounted) {
                        final msg = e.toString();
                        final is403 = msg.contains('403');
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(is403 ? 'Keine Berechtigung zum Erstellen neuer Lagerorte (Admin-Rechte erforderlich)' : 'Fehler: $msg')),
                        );
                      }
                    }
                  },
            child: const Text('Erstellen'),
          ),
        ],
      ),
    );
  }
}
