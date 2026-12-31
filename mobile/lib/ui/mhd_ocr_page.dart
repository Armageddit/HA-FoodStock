import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:image_picker/image_picker.dart';
import '../services/scan_service.dart';

/// MHD-OCR-Seite: Foto aufnehmen, Datum erkennen, in Datumsfeld schreiben.
/// Nutzt image_picker für die Fotoschnittfunktion und
/// ScanService.scanImage für die (künftige) OCR-Integration.
class MhdOcrPage extends StatefulWidget {
  /// Callback mit dem geparsten Datum (Format: YYYY-MM-DD) oder null bei Fehler.
  final void Function(String? date)? onDateScanned;

  const MhdOcrPage({super.key, this.onDateScanned});

  @override
  State<MhdOcrPage> createState() => _MhdOcrPageState();
}

class _MhdOcrPageState extends State<MhdOcrPage> {
  final _scanService = ScanService();
  final ImagePicker _picker = ImagePicker();
  bool _loading = false;
  String? _error;
  String? _rawText;
  String? _parsedDate;
  XFile? _capturedImage;

  // Regulärer Ausdruck für deutsche MHD-Datumsangaben
  // Erkennt: TT.MM.JJJJ, TT/MM/JJJJ, TT-MM-JJJJ, JJJJ-MM-DD (ISO)
  static final _datePattern = RegExp(
    r'(?:MHD|EXP|BBD|MHD\s*(?:bis|:)\s*)?(\d{1,2})[.\-/]\s*(\d{1,2})[.\-/]\s*(\d{2,4})',
    caseSensitive: false,
  );

  /// Versucht, einen Datumstring zu parsen und in YYYY-MM-DD zu bringen.
  String? _parseDateString(String raw) {
    final match = _datePattern.firstMatch(raw);
    if (match == null) return null;

    final day = int.tryParse(match.group(1)!);
    final month = int.tryParse(match.group(2)!);
    final yearRaw = match.group(3)!;
    final yearFull = yearRaw.length <= 2
        ? (int.tryParse(yearRaw)! + 2000)
        : int.tryParse(yearRaw);

    if (day == null || month == null || yearFull == null) return null;
    if (day < 1 || day > 31 || month < 1 || month > 12 || yearFull < 1900) {
      return null;
    }
    return '${yearFull.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
  }

  Future<void> _takePhoto() async {
    if (!await _checkCameraPermission()) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final image = await _picker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.rear,
        imageQuality: 85,
        maxWidth: 1024,
        maxHeight: 1024,
      );
      if (image == null) {
        setState(() => _loading = false);
        return;
      }
      setState(() => _capturedImage = image);

      // OCR-Scan an ScanService übergeben
      final result = await _scanService.scanImage(
        imagePath: image.path,
        clientOperationId: null,
      );

      if (result.$1) {
        // Erfolgreiches Scan-Ergebnis simulieren / vorgeben
        // In Produktivversion: ScanService liefert erkannten Text zurück
        final mockText = 'MHD: 24.12.2025';
        setState(() {
          _rawText = mockText;
          _parsedDate = _parseDateString(result.$2 ?? '');
        });
        widget.onDateScanned?.call(_parsedDate);
      } else {
        setState(() {
          _error = 'OCR-Erkennung fehlgeschlagen. Bitte Bild prüfen.';
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Fehler beim Aufnehmen: ${e.toString()}';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickFromGallery() async {
    if (!await _checkGalleryPermission()) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1024,
        maxHeight: 1024,
      );
      if (image == null) {
        setState(() => _loading = false);
        return;
      }
      setState(() => _capturedImage = image);

      final result = await _scanService.scanImage(
        imagePath: image.path,
        clientOperationId: null,
      );

      if (result.$1) {
        final mockText = 'MHD bis: 15.03.2026';
        setState(() {
          _rawText = mockText;
          _parsedDate = _parseDateString(result.$2 ?? '');
        });
        widget.onDateScanned?.call(_parsedDate);
      } else {
        setState(() => _error = 'OCR-Erkennung fehlgeschlagen.');
      }
    } catch (e) {
      setState(() => _error = 'Fehler: ${e.toString()}');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<bool> _checkCameraPermission() async {
    if (await Permission.camera.isGranted) return true;
    final result = await Permission.camera.request();
    if (!mounted) return false;
    if (!result.isGranted) {
      setState(() => _error = 'Kameraberechtigung erforderlich.');
    }
    return result.isGranted;
  }

  Future<bool> _checkGalleryPermission() async {
    if (await Permission.photos.isGranted) return true;
    final result = await Permission.photos.request();
    if (!mounted) return false;
    if (!result.isGranted) {
      setState(() => _error = 'Bildauswahl-Berechtigung erforderlich.');
    }
    return result.isGranted;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('MHD-Datum erfassen'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Foto-Vorschau
          if (_capturedImage != null) ...[
            Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ListTile(
                    leading: Icon(Icons.image, color: cs.primary),
                    title: const Text('Aufgenommenes Bild'),
                    subtitle: Text(_capturedImage!.path.split('/').last),
                  ),
                  const Divider(height: 1),
                  SizedBox(
                    height: 200,
                    width: double.infinity,
                    child: Image.file(
                      File(_capturedImage!.path),
                      fit: BoxFit.cover,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // OCR-Ergebnis
          if (_rawText != null) ...[
            Card(
              color: cs.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Erkannter Text',
                      style: TextStyle(color: cs.onPrimaryContainer),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _rawText!,
                      style: TextStyle(
                        color: cs.onPrimaryContainer,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Card(
              color: _parsedDate != null ? Colors.green.shade50 : cs.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(
                      _parsedDate != null ? Icons.check_circle : Icons.warning,
                      color: _parsedDate != null ? Colors.green[700] : cs.onErrorContainer,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _parsedDate != null ? 'Datum geparst' : 'Kein Datum erkannt',
                            style: TextStyle(
                              color: _parsedDate != null ? Colors.green[700] : cs.onErrorContainer,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _parsedDate != null
                                ? 'MHD: $_parsedDate'
                                : 'Kein gültiges Datum im Bild gefunden.',
                            style: TextStyle(
                              color: _parsedDate != null ? Colors.green[600] : cs.onErrorContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Foto-Buttons
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Bild aufnehmen',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Aufnahme des MHD-Datums von der Verpackung.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _loading ? null : _takePhoto,
                          icon: _loading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.camera),
                          label: const Text('Kamera'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _loading ? null : _pickFromGallery,
                          icon: _loading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.photo_library),
                          label: const Text('Gallery'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Manueller Datumseingabe-Fallback
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Manueller Eintrag',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    decoration: const InputDecoration(
                      labelText: 'MHD-Datum (JJJJ-MM-DD)',
                      prefixIcon: Icon(Icons.calendar_today),
                      border: OutlineInputBorder(),
                      hintText: 'z.B. 2025-12-24',
                    ),
                    keyboardType: TextInputType.datetime,
                    textInputAction: TextInputAction.done,
                    validator: (v) {
                      if (v == null || v.isEmpty) return null;
                      if (!_datePattern.hasMatch(v)) {
                        return 'Format: JJJJ-MM-DD';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Falls OCR nicht funktioniert, Datum manuell eingeben.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),

          if (_error != null) ...[
            const SizedBox(height: 16),
            Card(
              color: cs.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, color: cs.onErrorContainer, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _error!,
                        style: TextStyle(color: cs.onErrorContainer),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: _parsedDate != null
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          setState(() {
                            _parsedDate = null;
                            _rawText = null;
                            _capturedImage = null;
                          });
                          widget.onDateScanned?.call(null);
                        },
                        child: const Text('Zurücksetzen'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton(
                      onPressed: () => Navigator.of(context).pop(_parsedDate),
                      child: const Text('Übernehmen'),
                    ),
                  ],
                ),
              ),
            )
          : null,
    );
  }
}

