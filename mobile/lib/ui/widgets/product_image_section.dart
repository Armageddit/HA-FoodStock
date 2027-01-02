import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/app_language.dart';
import '../../models/product.dart';
import '../../services/api_config.dart';
import '../../services/foodstock_api_client.dart';
import '../../services/product_images.dart';
import '../../services/product_service.dart';
import '../../services/server_version.dart';
import '../crop_photo_page.dart';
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
      PlatformException e => l10n.cameraNotOpening(error: e.message ?? e.code),
      FileSystemException e => l10n.photoNotReadable(error: e.message),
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
    final url = await _run(l10n.searchingPicture, () async {
      await ServerVersion.require();
      final found = (await _products.publicData(_id))?.imageUrl ?? '';
      if (found.isEmpty) throw FoodStockApiException(404, l10n.noPublicPicture);
      return found;
    });
    if (url == null || !mounted || !await _wants(url) || !mounted) return;
    _show(
      await _run(l10n.fetchingPicture, () => _products.fetchImage(_id)),
      l10n.pictureAccepted,
    );
  }

  Future<bool> _wants(String url) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: Text(l10n.takeThisPicture),
          content: SizedBox(
            width: double.maxFinite, // Sonst wird der Dialog breiter, sobald das Bild da ist.
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PublicPicture(url),
                if (_version != null) ...[
                  const SizedBox(height: 12),
                  Text(l10n.pictureReplaced),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(_version == null ? l10n.accept : l10n.replace),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _takePhoto() async {
    final photo = await _run(l10n.cameraOpening, () async {
      await ServerVersion.require(); // Nicht erst nach dem Fotografieren merken, dass es nicht geht.
      return takeProductPhoto();
    });
    if (photo == null || !mounted) return;
    _photo = photo;
    await _upload();
  }

  Future<void> _upload() async => _show(
      await _run(l10n.photoUploading, () => _products.uploadImage(_id, _photo!)), l10n.photoSaved);

  /// Schneidet das Bild zu, das gerade da ist. Ein Foto, das noch nicht beim Server ist, geht vor.
  Future<void> _crop() async {
    final whole = _photo ??
        await _run(l10n.pictureLoading, () async {
          await ServerVersion.require();
          // Auf einem anderen Handy kann es inzwischen ein neues geben. Das alte darf es nicht ersetzen.
          _version = (await _products.getProduct(_id)).imageVersion;
          if (_version == null) throw FoodStockApiException(404, l10n.noPicture);
          final (bytes, current) = await ProductImages.load(ApiConfig.baseUrl, _id, _version!);
          if (!current) throw FoodStockApiException(0, l10n.noConnection);
          return bytes;
        });
    if (whole == null || !mounted) return;
    final cut = await cropPhoto(context, whole);
    if (cut == null || !mounted) return;
    _photo = cut;
    await _upload();
  }

  Future<void> _remove() async {
    final sure = await confirm(context, l10n.removePictureQuestion, l10n.removePictureHint, l10n.remove);
    if (!sure || !mounted) return;
    _show(await _run(l10n.pictureRemoving, () => _products.removeImage(_id)), l10n.pictureRemoved);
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
              if (_photo != null) button(l10n.uploadAgain, Icons.cloud_upload_outlined, _upload),
              button(l10n.takePhoto, Icons.photo_camera_outlined, _takePhoto),
              if (_photo != null || _version != null) button(l10n.crop, Icons.crop, _crop),
              if (_version != null) button(l10n.removePicture, Icons.hide_image_outlined, _remove),
              if (widget.product.barcodes.isNotEmpty)
                button(l10n.fetchPicture, Icons.image_search, _fetch),
            ],
          ),
        ),
      ],
    );
  }
}
