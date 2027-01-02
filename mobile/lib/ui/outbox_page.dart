import 'package:flutter/material.dart';

import '../core/app_language.dart';
import '../models/pending_booking.dart';
import '../services/api_config.dart';
import '../services/outbox.dart';
import 'widgets/server_address.dart' show MessageBox, SmallSpinner;
import 'widgets/tab_loader.dart' show EmptyHint, formatDate;
import 'widgets/waiting_bookings.dart';

/// Buchungen, die der Server noch nicht hat.
class OutboxPage extends StatefulWidget {
  const OutboxPage({super.key});
  @override
  State<OutboxPage> createState() => _OutboxPageState();
}

class _OutboxPageState extends State<OutboxPage> {
  final _outbox = Outbox();

  Future<void> _discard(PendingBooking b) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.discardEntryQuestion),
        content: Text([
          l10n.discardEntry(entry: _title(b)),
          if (b.taken)
            l10n.discardTaken
          else if (!b.rejected)
            l10n.discardMaybeSent,
        ].join(' ')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.keep)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.discard)),
        ],
      ),
    );
    if (sure == true) await _outbox.discard(b);
  }

  static String _title(PendingBooking b) => b.isOpening
      ? l10n.openedTitle(title: b.title)
      : b.addId != null
          ? l10n.storeTitle(n: b.quantity, title: b.title)
          : l10n.takeOutTitle(n: b.quantity, title: b.title);

  static String _details(PendingBooking b) => [
        if (b.inventoryId != null) l10n.fromPackage(package: b.packageText ?? l10n.packageNumber(n: b.inventoryId!)),
        if (b.addId != null)
          b.expirationDate == null ? l10n.noDate : l10n.bestBefore(date: formatDate(b.expirationDate!)),
        if (b.addId != null && b.locationName != null) b.locationName!,
        if (b.alreadyTaken case final n? when n > 0) l10n.alreadyTaken(n: n),
        if (b.photo != null) l10n.withOwnPhoto else if (b.publicImage) l10n.withPublicPicture,
        l10n.bookedAt(time: formatMoment(b.createdAt)),
      ].join(', ');

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(l10n.waitingEntries)),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: _outbox,
            builder: (context, _) {
              final waiting = _outbox.waiting, elsewhere = _outbox.elsewhere;
              final busy = _outbox.current != null;
              if (waiting.isEmpty && elsewhere.isEmpty) return EmptyHint(l10n.allSent);
              return Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (_outbox.stopped != null && !busy && waiting.isNotEmpty) ...[
                          MessageBox(_outbox.stopped!.message),
                          const SizedBox(height: 12),
                        ],
                        for (final b in waiting) _card(b),
                        for (final server in {for (final b in elsewhere) b.server}) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
                            child: Text(
                                l10n.waitingForAddress(server: server)),
                          ),
                          for (final b in elsewhere.where((b) => b.server == server)) _card(b),
                        ],
                      ],
                    ),
                  ),
                  if (_outbox.canSend)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                        onPressed: busy ? null : _outbox.flush,
                        icon: busy ? const SmallSpinner() : const Icon(Icons.cloud_upload_outlined),
                        label: Text(busy ? l10n.sending : l10n.sendNow),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      );

  Widget _card(PendingBooking b) {
    final sending = _outbox.current == b;
    final note = b.rejected
        ? l10n.refused(error: b.error!)
        : b.error != null
            ? l10n.willRetry(error: b.error!)
            : _outbox.isBlocked(b)
                ? l10n.waitsForRefused
                : b.taken
                    ? l10n.takenNotPutBack
                    : null;
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading: Icon(b.isOpening ? Icons.lunch_dining : (b.addId != null ? Icons.south : Icons.north)),
            title: Text(_title(b)),
            subtitle: Text(_details(b)),
            trailing: sending
                ? const SmallSpinner()
                : b.rejected
                    ? null
                    : IconButton(
                        tooltip: l10n.discard,
                        onPressed: () => _discard(b),
                        icon: const Icon(Icons.delete_outline),
                      ),
          ),
          if (note != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: b.error != null ? MessageBox(note) : NoteBox(note, icon: Icons.hourglass_empty),
            ),
          if (b.rejected)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                children: [
                  TextButton(onPressed: sending ? null : () => _discard(b), child: Text(l10n.discard)),
                  if (b.server == ApiConfig.baseUrl)
                    FilledButton.tonal(
                      onPressed: sending ? null : () => _outbox.retry(b),
                      child: Text(l10n.sendAgain),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
