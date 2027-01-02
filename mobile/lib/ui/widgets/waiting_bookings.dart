import 'package:flutter/material.dart';

import '../../models/product.dart';
import '../../services/outbox.dart';
import '../outbox_page.dart';
import 'tab_loader.dart' show formatDate;

String countBookings(int n) => n == 1 ? '1 Buchung' : '$n Buchungen';

/// Für alles rund ums Abmelden. Leer, wenn nichts wartet.
String keptBookings(int n) => switch (n) {
      0 => '',
      1 => '1 Buchung wartet noch auf diesem Handy. Sie bleibt erhalten.',
      _ => '$n Buchungen warten noch auf diesem Handy. Sie bleiben erhalten.',
    };

/// Sendet, was für [product] noch wartet. Bleibt etwas, kommt der Grund zurück,
/// und [consequence] sagt darin, was das bedeutet. [name] benennt das Produkt.
Future<String?> sendWaitingFor(Product product, {String name = 'dieses Produkt', required String consequence}) async {
  final outbox = Outbox();
  await outbox.flush();
  final left = outbox.about(product.id, product.barcodes);
  if (left.isEmpty) return null;
  final rejected = left.where((b) => b.rejected).firstOrNull;
  return [
    '${countBookings(left.length)} für $name ${left.length == 1 ? 'ist' : 'sind'} noch nicht beim Server. $consequence',
    ?rejected?.error ?? left.first.error ?? outbox.stopped?.message,
    if (rejected != null) 'Tippe auf der Startseite auf die wartenden Buchungen, um sie zu klären.',
  ].join('\n');
}

/// „3 Buchungen warten“, führt zur Liste. Unsichtbar, wenn nichts wartet.
class WaitingBookings extends StatefulWidget {
  /// Meldung zur letzten Buchung, steht unter der Anzahl.
  final String? note;
  const WaitingBookings({super.key, this.note});
  @override
  State<WaitingBookings> createState() => _WaitingBookingsState();
}

class _WaitingBookingsState extends State<WaitingBookings> {
  final _outbox = Outbox();

  @override
  void initState() {
    super.initState();
    _outbox.load().catchError((Object e) => debugPrint('Warteschlange nicht lesbar: $e'));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _outbox,
        builder: (context, _) {
          final waiting = _outbox.waiting, elsewhere = _outbox.elsewhere;
          if (waiting.isEmpty && elsewhere.isEmpty) return const SizedBox.shrink();
          final rejected = waiting.where((b) => b.rejected).length;
          final failed = waiting.where((b) => b.error != null).length;
          final cs = Theme.of(context).colorScheme;
          final state = rejected > 0
              ? '$rejected abgelehnt, bitte ansehen'
              : _outbox.current != null
                  ? 'Wird synchronisiert …'
                  : waiting.isEmpty
                      ? 'Antippen zum Ansehen'
                      : failed > 0
                          ? 'Beim Senden gab es einen Fehler. Es wird erneut versucht.'
                          : '${waiting.length == 1 ? 'Wird' : 'Werden'} gesendet, sobald der Server erreichbar ist';
          return Card(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            color: rejected > 0 ? cs.errorContainer : cs.secondaryContainer,
            child: ListTile(
              dense: true,
              textColor: rejected > 0 ? cs.onErrorContainer : cs.onSecondaryContainer,
              iconColor: rejected > 0 ? cs.onErrorContainer : cs.onSecondaryContainer,
              leading: Icon(rejected > 0 ? Icons.error_outline : Icons.cloud_upload_outlined),
              title: Text(waiting.isEmpty
                  ? '${countBookings(elsewhere.length)} für eine andere Serveradresse'
                  : '${countBookings(waiting.length)} ${waiting.length == 1 ? 'wartet' : 'warten'}'),
              subtitle: Text([?widget.note, if (widget.note == null || rejected > 0) state].join('\n')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const OutboxPage())),
            ),
          );
        },
      );
}

/// Hinweis, der weder Fehler noch Erfolg ist, meist zum Betrieb ohne Verbindung.
class NoteBox extends StatelessWidget {
  final String text;
  final IconData icon;
  const NoteBox(this.text, {super.key, this.icon = Icons.cloud_off});

  /// „Keine Verbindung. Stand von heute, 14:05 Uhr.“
  NoteBox.asOf(DateTime time, {super.key})
      : text = 'Keine Verbindung. Stand von ${formatMoment(time)}.',
        icon = Icons.cloud_off;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final foreground = dark ? Colors.amber.shade100 : const Color(0xFF4E3600);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF3D2F00) : Colors.amber.shade100,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: foreground, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(color: foreground))),
        ],
      ),
    );
  }
}

String formatMoment(DateTime t, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final today = t.year == n.year && t.month == n.month && t.day == n.day;
  final clock = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')} Uhr';
  return '${today ? 'heute' : formatDate(t)}, $clock';
}
