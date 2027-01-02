import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../services/public_images.dart';

/// So hoch steht ein Bild, das beurteilt werden soll.
const previewHeight = 200.0;

/// Der Rahmen um ein Bild, das zur Wahl steht. Er ist immer mindestens gleich
/// hoch, damit beim Laden nichts verrutscht.
class PreviewFrame extends StatelessWidget {
  final Widget child;
  const PreviewFrame({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: previewHeight, minWidth: double.infinity),
        alignment: Alignment.center,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
        ),
        child: child,
      );

  /// Ganz zu sehen und schon beim Dekodieren verkleinert.
  static Widget picture(BuildContext context, Uint8List bytes, {required String label, ImageErrorWidgetBuilder? onError}) =>
      Image.memory(
        bytes,
        height: previewHeight,
        fit: BoxFit.contain,
        cacheHeight: (previewHeight * MediaQuery.devicePixelRatioOf(context)).round(),
        semanticLabel: label,
        errorBuilder: onError,
      );
}

/// Das Bild von Open Food Facts zum Ansehen. Kommt es nicht, bleibt die Wahl
/// trotzdem möglich: Dem Produkt gibt es der Server.
class PublicPicture extends StatefulWidget {
  final String url;
  const PublicPicture(this.url, {super.key});
  @override
  State<PublicPicture> createState() => _PublicPictureState();
}

class _PublicPictureState extends State<PublicPicture> {
  late Future<Uint8List> _image = PublicImages.load(widget.url);

  @override
  void didUpdateWidget(PublicPicture old) {
    super.didUpdateWidget(old);
    if (widget.url != old.url) _image = PublicImages.load(widget.url);
  }

  @override
  Widget build(BuildContext context) => PreviewFrame(
        child: FutureBuilder(
          future: _image,
          builder: (context, image) => switch (image) {
            AsyncSnapshot(connectionState: != ConnectionState.done) => _loading(),
            AsyncSnapshot(:final data?) => PreviewFrame.picture(context, data,
                label: 'Bild von Open Food Facts', onError: (_, _, _) => _failed()),
            _ => _failed(),
          },
        ),
      );

  Widget _loading() => const Padding(
        padding: EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [CircularProgressIndicator(), SizedBox(height: 12), Text('Bild wird geladen …')],
        ),
      );

  Widget _failed() => Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Das Bild lässt sich gerade nicht anzeigen. Du kannst es trotzdem nehmen, der Server holt es selbst.',
              textAlign: TextAlign.center,
            ),
            TextButton.icon(
              onPressed: () => setState(() {
                _image = PublicImages.load(widget.url, again: true);
              }),
              icon: const Icon(Icons.refresh),
              label: const Text('Noch einmal laden'),
            ),
          ],
        ),
      );
}
