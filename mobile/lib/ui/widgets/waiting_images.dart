import 'package:flutter/material.dart';

import '../../services/new_product_images.dart';
import 'server_address.dart' show MessageBox;
import 'waiting_bookings.dart' show NoteBox;

/// Bilder zu neuen Produkten, die noch fehlen. Unsichtbar, wenn alles geklappt hat.
class WaitingImages extends StatelessWidget {
  const WaitingImages({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: ImageQueue(),
        builder: (context, _) {
          final queue = ImageQueue(), failed = queue.failed, waiting = queue.waiting.length;
          if (failed.isEmpty && waiting == 0) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (waiting > 0)
                  NoteBox(waiting == 1
                      ? '1 Produktbild wird gespeichert, sobald der Server erreichbar ist.'
                      : '$waiting Produktbilder werden gespeichert, sobald der Server erreichbar ist.'),
                for (final job in failed) ...[
                  MessageBox('„${job.title}“ ist eingelagert, aber das Bild fehlt: ${job.error} '
                      'Du kannst es auch später nachholen, unter „Optionen → Produkte“.'),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    children: [
                      TextButton(onPressed: () => queue.dismiss(job), child: const Text('Ohne Bild weiter')),
                      TextButton(onPressed: () => queue.retry(job), child: const Text('Bild noch einmal senden')),
                    ],
                  ),
                ],
              ],
            ),
          );
        },
      );
}
