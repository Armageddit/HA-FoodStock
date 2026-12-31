import 'package:flutter/material.dart';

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

  Future<void> _send(Future<void> Function() action) async {
    await action();
    // Dahinter steht inzwischen die Anmeldung, danach geht es von selbst weiter.
    if (mounted && (_outbox.stopped?.isUnauthorized ?? false)) Navigator.popUntil(context, (r) => r.isFirst);
  }

  Future<void> _discard(PendingBooking b) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Buchung verwerfen?'),
        content: Text([
          '„${_title(b)}“ wird nicht mehr gesendet.',
          if (b.taken)
            'Das Stück ist auf dem Server schon entnommen und wird dann nicht mit neuem MHD zurückgebucht.'
          else if (!b.rejected)
            'Hat der Server sie doch schon bekommen, bleibt sie dort gebucht.',
        ].join(' ')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Behalten')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Verwerfen')),
        ],
      ),
    );
    if (sure == true) await _outbox.discard(b);
  }

  static String _title(PendingBooking b) => b.isOpening
      ? '${b.title} geöffnet'
      : '${b.quantity} × ${b.title} ${b.addId != null ? 'einlagern' : 'auslagern'}';

  static String _details(PendingBooking b) => [
        if (b.inventoryId != null) 'aus der Packung ${b.packageText ?? 'Nr. ${b.inventoryId}'}',
        if (b.addId != null) b.expirationDate == null ? 'ohne MHD' : 'MHD ${formatDate(b.expirationDate!)}',
        if (b.addId != null && b.locationName != null) b.locationName!,
        'gebucht ${formatMoment(b.createdAt)}',
      ].join(', ');

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Wartende Buchungen')),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: _outbox,
            builder: (context, _) {
              final waiting = _outbox.waiting, elsewhere = _outbox.elsewhere;
              final busy = _outbox.current != null;
              if (waiting.isEmpty && elsewhere.isEmpty) return const EmptyHint('Alles gesendet, nichts wartet mehr.');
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
                                'Wartet auf die Adresse $server. Gesendet wird erst, wenn sie wieder eingestellt ist.'),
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
                        onPressed: busy ? null : () => _send(_outbox.flush),
                        icon: busy ? const SmallSpinner() : const Icon(Icons.cloud_upload_outlined),
                        label: Text(busy ? 'Wird synchronisiert …' : 'Jetzt senden'),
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
        ? 'Abgelehnt: ${b.error}'
        : b.error != null
            ? 'Wird erneut versucht: ${b.error}'
            : _outbox.isBlocked(b)
                ? 'Wartet auf die abgelehnte Buchung davor'
                : b.taken
                    ? 'Entnommen, noch nicht zurückgebucht'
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
                        tooltip: 'Verwerfen',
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
                  TextButton(onPressed: sending ? null : () => _discard(b), child: const Text('Verwerfen')),
                  if (b.server == ApiConfig.baseUrl)
                    FilledButton.tonal(
                      onPressed: sending ? null : () => _send(() => _outbox.retry(b)),
                      child: const Text('Erneut senden'),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
