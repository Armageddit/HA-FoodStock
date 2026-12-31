import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../services/api_config.dart';
import '../../services/product_images.dart';

/// Produktbild, solange es keins gibt oder zu bekommen ist ein Platzhalter.
///
/// In einer Liste lädt es erst, wenn es zu sehen ist: [Image] wartet beim
/// schnellen Blättern von selbst.
class ProductImage extends StatelessWidget {
  final int? productId;

  /// `imageVersion` des Produkts, null ohne Bild.
  final String? version;
  final double width, height;
  final BoxFit fit;

  const ProductImage(this.productId, this.version, {super.key, double size = 48})
      : width = size,
        height = size,
        fit = BoxFit.cover;

  /// Das ganze Bild über die volle Breite, der Platzhalter bleibt niedrig.
  const ProductImage.large(this.productId, this.version, {super.key})
      : width = double.infinity,
        height = version == null ? 96 : 220,
        fit = BoxFit.contain;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final empty = Center(child: Icon(Icons.image_outlined, size: height * 0.45, color: colors.outline));
    return Container(
      width: width,
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: colors.surfaceContainerHighest, borderRadius: BorderRadius.circular(8)),
      child: switch ((productId, version)) {
        (final id?, final version?) => Image(
            image: _Picture((
              server: ApiConfig.baseUrl,
              id: id,
              version: version,
              pixels: (height * MediaQuery.devicePixelRatioOf(context)).round(),
            )),
            fit: fit,
            excludeFromSemantics: true,
            frameBuilder: (_, image, frame, _) => frame == null ? empty : image,
            errorBuilder: (_, _, _) => empty,
          ),
        _ => empty,
      },
    );
  }
}

typedef _Key = ({String server, int id, String version, int pixels});

/// Bild aus [ProductImages], schon beim Dekodieren auf die gezeigte Größe
/// verkleinert. Fertige Bilder hält Flutter unter dem [_Key] im Speicher.
class _Picture extends ImageProvider<_Key> {
  final _Key key;
  const _Picture(this.key);

  @override
  Future<_Key> obtainKey(ImageConfiguration configuration) => SynchronousFuture(key);

  @override
  ImageStreamCompleter loadImage(_Key key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(codec: _load(key, decode), scale: 1);

  static Future<ui.Codec> _load(_Key key, ImageDecoderCallback decode) async {
    // Sonst bliebe ein Fehler oder ein altes Bild stehen, bis die App neu startet.
    void retryLater() => scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(key));
    try {
      final (bytes, current) = await ProductImages.load(key.server, key.id, key.version);
      if (!current) retryLater();
      return await decode(await ui.ImmutableBuffer.fromUint8List(bytes), getTargetSize: (width, height) {
        // Die kurze Seite füllt den Rahmen. Bei sehr schmalen Bildern zählt die lange.
        final scale = min(key.pixels / min(width, height), 4 * key.pixels / max(width, height));
        if (scale >= 1) return ui.TargetImageSize(width: width, height: height);
        return ui.TargetImageSize(width: max(1, (width * scale).round()), height: max(1, (height * scale).round()));
      });
    } catch (_) {
      retryLater();
      rethrow;
    }
  }
}
