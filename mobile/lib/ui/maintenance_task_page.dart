import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/maintenance_task.dart';
import '../services/api_config.dart';
import '../services/foodstock_api_client.dart';
import '../services/maintenance_service.dart';
import '../services/offline_cache.dart';
import 'maintenance_form_page.dart';
import 'widgets/admin_only.dart';
import 'widgets/completes_tasks.dart';
import 'widgets/dialogs.dart';
import 'widgets/tab_loader.dart';
import 'widgets/waiting_bookings.dart' show formatMoment;

/// „01.01.2027 von arma“ oder „noch nie“.
String doneText(MaintenanceTask t) => switch (t.lastDoneOn) {
      null => 'noch nie',
      final day => [formatDate(day), if (t.lastDoneBy case final who?) 'von $who'].join(' '),
    };

/// Eine Aufgabe mit ihrem Verlauf. Bearbeiten und entfernen können nur Administratoren.
class MaintenanceTaskPage extends StatefulWidget {
  final int id;
  const MaintenanceTaskPage(this.id, {super.key});
  @override
  State<MaintenanceTaskPage> createState() => _MaintenanceTaskPageState();
}

/// Die Aufgabe ist null, wenn es sie nicht mehr gibt, der Verlauf, wenn er nicht zu laden war.
typedef _Details = (MaintenanceTask?, List<MaintenanceEntry>?);

class _MaintenanceTaskPageState extends State<MaintenanceTaskPage> with CompletesTasks {
  bool _busy = false;

  MaintenanceTask? _find(List<MaintenanceTask> tasks) => tasks.where((t) => t.id == widget.id).firstOrNull;

  Future<_Details> _load() async {
    final task = _find(await MaintenanceService().getTasks());
    return (task, task == null ? null : await MaintenanceService().getHistory(widget.id));
  }

  Future<(_Details, DateTime)?> _offline() async {
    final saved = await OfflineCache.readMaintenance();
    return saved == null ? null : ((_find(saved.$1), null), saved.$2);
  }

  Future<void> _completeEarlier(MaintenanceTask t) async {
    final now = DateTime.now(), today = DateTime(now.year, now.month, now.day);
    final last = t.lastDoneOn;
    final day = await showDatePicker(
      context: context,
      initialDate: today,
      // Der Server nimmt nur Tage nach dem letzten Eintrag an.
      firstDate: last == null ? DateTime(now.year - 10) : DateTime(last.year, last.month, last.day + 1),
      lastDate: today,
      helpText: 'Wann wurde es erledigt?',
    );
    if (day != null && mounted) await complete(t, day: day);
  }

  Future<void> _undo(MaintenanceTask t, MaintenanceEntry e) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await confirm(
      context,
      'Eintrag vom ${formatDate(e.doneOn)} zurücknehmen?',
      'Danach gilt wieder der Termin davor. Wurde der Termin seitdem von Hand geändert, bleibt er so.',
      'Zurücknehmen',
    )) {
      return;
    }
    if (!mounted || _busy) return;
    setState(() => _busy = true);
    await CompletesTasks.undoEntry(messenger, t, e.id);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _edit(MaintenanceTask t) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => MaintenanceFormPage(task: t)));

  Future<void> _remove(MaintenanceTask t) async {
    final messenger = ScaffoldMessenger.of(context), navigator = Navigator.of(context), server = ApiConfig.baseUrl;
    if (!await confirm(context, 'Aufgabe „${t.name}“ entfernen?',
            'Sie steht dann nicht mehr unter „Wartung“. Ihr Verlauf bleibt auf dem Server erhalten.', 'Entfernen') ||
        !mounted ||
        _busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      await MaintenanceService().remove(t.id);
      showNote(messenger, '„${t.name}“ entfernt.',
          undo: () => server == ApiConfig.baseUrl ? _restore(messenger, t) : null);
      // Ist „Zurück“ schon getippt, schlösse es die Seite dahinter.
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) navigator.pop();
    } on FoodStockApiException catch (e) {
      showNote(messenger, e.message);
    }
    if (mounted) setState(() => _busy = false);
    MaintenanceService.changed.value++;
  }

  static Future<void> _restore(ScaffoldMessengerState messenger, MaintenanceTask t) async {
    try {
      await MaintenanceService().restore(t.id);
      showNote(messenger, '„${t.name}“ ist wieder da.');
    } on FoodStockApiException catch (e) {
      final server = ApiConfig.baseUrl;
      showNote(messenger, '„${t.name}“ ist noch entfernt. ${e.message}',
          undo: () => server == ApiConfig.baseUrl ? _restore(messenger, t) : null);
    }
    MaintenanceService.changed.value++;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Aufgabe')),
        body: TabLoader<_Details>(
          active: true,
          load: _load,
          offline: _offline,
          reloadOn: MaintenanceService.changed,
          builder: (context, data, _) => switch (data.$1) {
            null => const EmptyHint('Diese Aufgabe gibt es nicht mehr.'),
            final task => _details(task, data.$2),
          },
        ),
      );

  Widget _details(MaintenanceTask t, List<MaintenanceEntry>? history) {
    final texts = Theme.of(context).textTheme, due = t.dueDate;
    final color = due == null ? null : StatusColors.of(context).forDays(daysUntil(due));
    final open = canComplete(t) && !_busy;
    Widget fact(IconData icon, String label, String value) => ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon),
          title: Text(label),
          subtitle: Text(value),
        );
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      // Unten Platz, damit eine Meldung den letzten Knopf nicht verdeckt.
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t.name, style: texts.headlineSmall),
          const SizedBox(height: 4),
          Text(due == null ? 'erledigt' : '${formatDate(due)}, ${dueText(due)}',
              style: texts.titleMedium?.copyWith(color: color)),
          const SizedBox(height: 8),
          if (t.note case final note?) fact(Icons.notes, 'Hinweis', note),
          fact(Icons.repeat, 'Wiederholen', t.interval?.text ?? 'einmalig'),
          fact(Icons.event_available_outlined, 'Zuletzt erledigt', doneText(t)),
          const SizedBox(height: 8),
          if (due != null) ...[
            FilledButton.icon(
              onPressed: open ? () => complete(t) : null,
              icon: const Icon(Icons.check),
              label: completeLabel(t),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: open ? () => _completeEarlier(t) : null,
              child: const Text('An einem anderen Tag erledigt'),
            ),
          ],
          AdminOnly(
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                TextButton.icon(
                  onPressed: _busy ? null : () => _edit(t),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Bearbeiten'),
                ),
                TextButton.icon(
                  onPressed: _busy ? null : () => _remove(t),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Entfernen'),
                ),
              ],
            ),
          ),
          const Divider(height: 32),
          Text('Verlauf', style: texts.titleMedium),
          if (history == null)
            const Padding(padding: EdgeInsets.only(top: 8), child: Text('Ohne Verbindung nicht zu sehen.'))
          else if (history.isEmpty)
            const Padding(padding: EdgeInsets.only(top: 8), child: Text('Noch kein Eintrag.'))
          else ...[
            for (final e in history) _entry(t, e),
            if (history.length >= MaintenanceService.historyLimit)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Hier stehen nur die letzten ${MaintenanceService.historyLimit} Einträge.'),
              ),
          ],
        ],
      ),
    );
  }

  Widget _entry(MaintenanceTask t, MaintenanceEntry e) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(e.undone ? Icons.undo : Icons.check),
            title: Text('${formatDate(e.doneOn)} von ${e.username}'),
            subtitle: switch ((e.undone, daysUntil(e.doneOn, now: e.recordedAt))) {
              (true, _) => const Text('Rückgängig gemacht'),
              (_, 0) => null,
              _ => Text('Eingetragen ${formatMoment(e.recordedAt)}'),
            },
          ),
          if (e.canUndo)
            Padding(
              padding: const EdgeInsets.only(left: 28),
              child: TextButton.icon(
                onPressed: _busy ? null : () => _undo(t, e),
                icon: const Icon(Icons.undo),
                label: const Text('Rückgängig'),
              ),
            ),
        ],
      );
}
