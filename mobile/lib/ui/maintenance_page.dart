import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/maintenance_task.dart';
import '../services/auth_service.dart';
import '../services/maintenance_service.dart';
import '../services/offline_cache.dart';
import 'maintenance_form_page.dart';
import 'maintenance_task_page.dart';
import 'widgets/admin_only.dart';
import 'widgets/completes_tasks.dart';
import 'widgets/tab_loader.dart';

/// Wartungsaufgaben, nach Fälligkeit gruppiert.
class MaintenancePage extends StatefulWidget {
  const MaintenancePage({super.key});
  @override
  State<MaintenancePage> createState() => _MaintenancePageState();
}

class _MaintenancePageState extends State<MaintenancePage> with CompletesTasks {
  /// Mit der Rolle, denn sie kann sich seit der Anmeldung geändert haben. Lässt sie
  /// sich nicht laden, bleibt der bisherige Stand.
  static Future<List<MaintenanceTask>> _load() async {
    final role = AuthService().loadUser().then<void>((_) {}, onError: (Object _) {});
    final tasks = await MaintenanceService().getTasks();
    await role;
    return tasks;
  }

  static String _group(MaintenanceTask t) => switch (t.dueDate) {
        null => 'Erledigt',
        final due => switch (daysUntil(due)) { <= 0 => 'Fällig', <= 7 => 'Demnächst', _ => 'Später' },
      };

  Future<void> _push(Widget page) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Wartung')),
        floatingActionButton: AdminOnly(
          child: FloatingActionButton.extended(
            onPressed: () => _push(const MaintenanceFormPage()),
            icon: const Icon(Icons.add),
            label: const Text('Neue Aufgabe'),
          ),
        ),
        body: TabLoader(
          active: true,
          load: _load,
          offline: OfflineCache.readMaintenance,
          reloadOn: MaintenanceService.changed,
          builder: (context, tasks, _) => tasks.isEmpty ? _empty() : _list(tasks),
        ),
      );

  Widget _empty() => ValueListenableBuilder(
        valueListenable: AuthService.user,
        builder: (_, _, _) => EmptyHint([
          'Noch keine Aufgaben.',
          'Hier steht, was regelmäßig dran ist, zum Beispiel „Wasserfilter wechseln, alle 4 Wochen“. '
              'Nach „Erledigt“ rechnet FoodStock den nächsten Termin aus.',
          if (!AuthService.isAdmin) 'Anlegen können sie nur Administratoren.',
        ].join('\n\n')),
      );

  Widget _list(List<MaintenanceTask> tasks) => ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 96),
        itemCount: tasks.length,
        itemBuilder: (context, i) {
          final group = _group(tasks[i]);
          // Der Server sortiert nach Termin, also steht jede Gruppe am Stück.
          if (i > 0 && group == _group(tasks[i - 1])) return _entry(tasks[i]);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text(group, style: Theme.of(context).textTheme.titleSmall),
              ),
              _entry(tasks[i]),
            ],
          );
        },
      );

  Widget _entry(MaintenanceTask t) {
    final due = t.dueDate;
    final color = due == null ? null : StatusColors.of(context).forDays(daysUntil(due));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          leading: Icon(due == null ? Icons.check_circle_outline : Icons.build_outlined, color: color),
          title: Text(t.name),
          subtitle: Text.rich(TextSpan(children: [
            due == null
                ? TextSpan(text: doneText(t))
                : TextSpan(text: '${formatDate(due)}, ${dueText(due)}', style: TextStyle(color: color)),
            if (t.interval case final interval?) TextSpan(text: '\n${interval.text}'),
          ])),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _push(MaintenanceTaskPage(t.id)),
        ),
        // Unter dem Text, damit auch in großer Schrift beides Platz hat.
        if (due != null)
          Padding(
            padding: const EdgeInsets.only(left: 56, right: 16, bottom: 8),
            child: FilledButton.tonalIcon(
              onPressed: canComplete(t) ? () => complete(t) : null,
              icon: const Icon(Icons.check),
              label: completeLabel(t),
            ),
          ),
      ],
    );
  }
}
