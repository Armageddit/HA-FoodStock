import 'package:flutter/material.dart';

import '../../core/app_language.dart';
import '../../services/new_product_images.dart';
import 'dialogs.dart' show confirm;
import 'server_address.dart' show MessageBox;
import 'waiting_bookings.dart' show NoteBox;

/// Bilder zu neuen Produkten, die noch fehlen. Unsichtbar, wenn alles geklappt hat.
class WaitingImages extends StatelessWidget {
  const WaitingImages({super.key});

  /// Die Meldung des Servers endet nicht immer mit einem Punkt.
  static String _sentence(String text) => RegExp(r'[.!?。]$').hasMatch(text) ? text : '$text.';

  static Future<void> _discard(BuildContext context, List<ImageJob> jobs) async {
    final sure = await confirm(context, l10n.discardPictures,
        l10n.discardPicturesHint, l10n.discard);
    if (!sure) return;
    for (final job in jobs) {
      await ImageQueue().dismiss(job);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: ImageQueue(),
        builder: (context, _) {
          final queue = ImageQueue(), failed = queue.failed, waiting = queue.waiting.length;
          final elsewhere = queue.elsewhere;
          if (failed.isEmpty && waiting == 0 && elsewhere.isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (waiting > 0)
                  NoteBox(l10n.picturesWaiting(n: waiting)),
                for (final job in failed) ...[
                  MessageBox(l10n.pictureMissing(product: job.title, error: _sentence(job.error!))),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    children: [
                      TextButton(onPressed: () => queue.dismiss(job), child: Text(l10n.continueWithoutPicture)),
                      TextButton(onPressed: () => queue.retry(job), child: Text(l10n.sendPictureAgain)),
                    ],
                  ),
                ],
                for (final server in {for (final j in elsewhere) j.server}) ...[
                  NoteBox(l10n.picturesForAddress(server: server)),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => _discard(context, [for (final j in elsewhere) if (j.server == server) j]),
                      child: Text(l10n.discardPicturesButton),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      );
}
