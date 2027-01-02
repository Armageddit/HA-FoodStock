import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/product.dart';
import '../../services/foodstock_api_client.dart';
import '../../services/product_service.dart';
import '../../services/server_version.dart';
import 'admin_only.dart';
import 'dialogs.dart';
import 'product_image.dart';
import 'public_picture.dart';
import 'server_address.dart' show MessageBox;

/// Öffnet die Kamera-App des Handys. null, wenn abgebrochen wurde.
Future<Uint8List?> takeProductPhoto() async {
  final shot = await ImagePicker()
      .pickImage(source: ImageSource.camera, maxWidth: 1600, maxHeight: 1600, imageQuality: 85);
  if (shot == null) return null;
  final file = File(shot.path), bytes = await file.readAsBytes();
  await file.delete();
  return bytes;
}

/// Warum [takeProductPhoto] gescheitert ist, null bei einem anderen Fehler.
String? photoProblem(Object error) => switch (error) {
      PlatformException e => 'Die Kamera lässt sich nicht öffnen: ${e.message ?? e.code}',
      FileSystemException e => 'Das Foto lässt sich nicht lesen: ${e.message}',
      _ => null,
    };

/// Das Bild auf der Produktseite. Administratoren können es ändern, das gilt
/// sofort und nicht erst mit „Speichern“.
class ProductImageSection extends StatefulWidget {
  final Product product;

  /// false, solange die Seite mit etwas anderem beschäftigt ist.
  final bool enabled;
  final ValueChanged<bool> onBusy;
  const ProductImageSection({super.key, required this.product, required this.enabled, required this.onBusy});
  @override
  State<ProductImageSection> createState() => _ProductImageSectionState();
}

class _ProductImageSectionState extends State<ProductImageSection> {
  final _products = ProductService();
  late String? _version = widget.product.imageVersion;

  /// Was gerade läuft, null wenn nichts.
  String? _work;
  String? _error, _info;

  /// Aufgenommen, aber noch nicht beim Server.
  Uint8List? _photo;

  int get _id => widget.product.id;

  /// Gibt null zurück und zeigt den Grund, wenn [action] scheitert.
  Future<T?> _run<T>(String work, Future<T> Function() action) async {
    setState(() {
      _work = work;
      _error = _info = null;
    });
    widget.onBusy(true);
    T? result;
    String? error;
    try {
      result = await action();
    } on FoodStockApiException catch (e) {
      error = e.message;
    } catch (e) {
      error = photoProblem(e);
      if (error == null) rethrow;
    }
    if (!mounted) return null;
    setState(() {
      _work = null;
      _error = error;
    });
    widget.onBusy(false);
    return result;
  }

  void _show(Product? changed, String done) {
    if (changed == null || !mounted) return;
    setState(() {
      _version = changed.imageVersion;
      _photo = null;
      _info = done;
    });
  }

  /// Erst ansehen, dann holt es der Server.
  Future<void> _fetch() async {
    final url = await _run('Der Server sucht bei Open Food Facts …', () async {
      await ServerVersion.require();
      final found = (await _products.publicData(_id))?.imageUrl ?? '';
      if (found.isEmpty) throw const FoodStockApiException(404, 'Open Food Facts hat kein Bild zu diesem Produkt.');
      return found;
    });
    if (url == null || !mounted || !await _wants(url) || !mounted) return;
    _show(
      await _run('Der Server holt das Bild. Das dauert bis zu 20 Sekunden.', () => _products.fetchImage(_id)),
      'Bild übernommen.',
    );
  }

  Future<bool> _wants(String url) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: const Text('Dieses Bild nehmen?'),
          content: SizedBox(
            width: double.maxFinite, // Sonst wird der Dialog breiter, sobald das Bild da ist.
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PublicPicture(url),
                if (_version != null) ...[
                  const SizedBox(height: 12),
                  const Text('Das jetzige Bild geht dabei verloren.'),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Abbrechen')),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(_version == null ? 'Übernehmen' : 'Ersetzen'),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _takePhoto() async {
    final photo = await _run('Die Kamera wird geöffnet …', () async {
      await ServerVersion.require(); // Nicht erst nach dem Fotografieren merken, dass es nicht geht.
      return takeProductPhoto();
    });
    if (photo == null || !mounted) return;
    _photo = photo;
    await _upload();
  }

  Future<void> _upload() async => _show(
      await _run('Das Foto wird hochgeladen …', () => _products.uploadImage(_id, _photo!)), 'Foto gespeichert.');

  Future<void> _remove() async {
    final sure = await confirm(context, 'Bild entfernen?', 'Das Bild wird auf dem Server gelöscht.', 'Entfernen');
    if (!sure || !mounted) return;
    _show(await _run('Das Bild wird entfernt …', () => _products.removeImage(_id)), 'Bild entfernt.');
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled && _work == null;
    Widget button(String label, IconData icon, VoidCallback action) =>
        TextButton.icon(onPressed: enabled ? action : null, icon: Icon(icon), label: Text(label));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ProductImage.large(_id, _version),
        if (_work != null) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(),
          const SizedBox(height: 8),
          Text(_work!, textAlign: TextAlign.center),
        ],
        if (_error != null) ...[const SizedBox(height: 12), MessageBox(_error!)],
        if (_info != null) ...[const SizedBox(height: 12), MessageBox(_info!, ok: true)],
        AdminOnly(
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              if (_photo != null) button('Foto noch einmal hochladen', Icons.cloud_upload_outlined, _upload),
              button('Foto aufnehmen', Icons.photo_camera_outlined, _takePhoto),
              if (_version != null) button('Bild entfernen', Icons.hide_image_outlined, _remove),
              if ((widget.product.barcode ?? '').isNotEmpty)
                button('Bild aus Open Food Facts holen', Icons.image_search, _fetch),
            ],
          ),
        ),
      ],
    );
  }
}
