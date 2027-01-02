import 'package:flutter/material.dart';

import '../../core/app_language.dart';
import '../../models/maintenance_task.dart';
import '../../services/api_config.dart';
import '../../services/foodstock_api_client.dart';
import '../../services/maintenance_service.dart';
import 'tab_loader.dart' show daysUntil, formatDate;

/// „seit 3 Tagen fällig“, „heute fällig“ oder „in 5 Tagen“.
String dueText(DateTime due) => switch (daysUntil(due)) {
      < -1 && final days => l10n.dueSinceDays(n: -days),
      -1 => l10n.dueSinceYesterday,
      0 => l10n.dueToday,
      1 => l10n.tomorrow,
      final days => l10n.inDays(n: days),
    };

/// Zeigt [text] statt dem, was gerade noch zu sehen ist.
void showNote(ScaffoldMessengerState messenger, String text, {VoidCallback? undo}) => messenger
  ..clearSnackBars()
  ..showSnackBar(SnackBar(
    content: Text(text),
    duration: Duration(seconds: undo == null ? 4 : 8),
    persist: false,
    action: undo == null ? null : SnackBarAction(label: l10n.undo, onPressed: undo),
  ));

/// Erledigen und Zurücknehmen für alle Seiten, die Wartungsaufgaben zeigen.
mixin CompletesTasks<T extends StatefulWidget> on State<T> {
  /// Schon angetippt. Gemeint ist der geladene Stand, nicht die Aufgabe: Nach dem
  /// Neuladen ist es ein anderes Objekt. So geht ein zweiter Tipp auch dann ins
  /// Leere, wenn die Antwort da ist, aber noch der alte Termin dasteht.
  final _tapped = <MaintenanceTask>{};

  /// Am selben Tag nimmt der Server keinen zweiten Eintrag an.
  static bool _doneToday(MaintenanceTask t) => t.lastDoneOn != null && daysUntil(t.lastDoneOn!) >= 0;

  bool canComplete(MaintenanceTask t) => t.dueDate != null && !_tapped.contains(t) && !_doneToday(t);

  Widget completeLabel(MaintenanceTask t) => Text(_doneToday(t) ? l10n.doneToday : l10n.done);

  Future<void> complete(MaintenanceTask t, {DateTime? day}) async {
    if (!_tapped.add(t)) return;
    setState(() {});
    final messenger = ScaffoldMessenger.of(context), server = ApiConfig.baseUrl;
    try {
      final done = await MaintenanceService().complete(t, day: day);
      final next = done.task.dueDate;
      showNote(
        messenger,
        next == null ? l10n.taskDone(name: t.name) : l10n.taskDoneNext(name: t.name, date: formatDate(next)),
        // Die Meldung überlebt den Wechsel auf eine andere Seite, auch den zu den Einstellungen.
        undo: () => server == ApiConfig.baseUrl ? undoEntry(messenger, t, done.entryId) : null,
      );
    } on FoodStockApiException catch (e) {
      _tapped.remove(t);
      showNote(messenger, _problem(e));
    }
    if (mounted) setState(() {});
    MaintenanceService.changed.value++;
  }

  /// Auch noch aus der Meldung heraus, wenn die Seite schon zu ist.
  static Future<void> undoEntry(ScaffoldMessengerState messenger, MaintenanceTask t, int entryId) async {
    String message;
    try {
      final due = (await MaintenanceService().undo(t.id, entryId)).task.dueDate;
      message = due == null
          ? l10n.taskOpen(name: t.name)
          : l10n.taskOpenDue(name: t.name, date: formatDate(due));
    } on FoodStockApiException catch (e) {
      message = _problem(e);
    }
    showNote(messenger, message);
    MaintenanceService.changed.value++;
  }

  static String _problem(FoodStockApiException e) => [
        e.message,
        if (e.isOffline) l10n.tryOnlineAgain,
        if (e.statusCode >= 500 && e.statusCode != 503)
          l10n.unclearTask,
      ].join(' ');
}
