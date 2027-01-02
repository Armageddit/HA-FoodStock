import 'package:flutter/material.dart';

import '../../models/maintenance_task.dart';
import '../../services/api_config.dart';
import '../../services/foodstock_api_client.dart';
import '../../services/maintenance_service.dart';
import 'tab_loader.dart' show daysUntil, formatDate;

/// „seit 3 Tagen fällig“, „heute fällig“ oder „in 5 Tagen“.
String dueText(DateTime due) => switch (daysUntil(due)) {
      < -1 && final days => 'seit ${-days} Tagen fällig',
      -1 => 'seit gestern fällig',
      0 => 'heute fällig',
      1 => 'morgen',
      final days => 'in $days Tagen',
    };

/// Zeigt [text] statt dem, was gerade noch zu sehen ist.
void showNote(ScaffoldMessengerState messenger, String text, {VoidCallback? undo}) => messenger
  ..clearSnackBars()
  ..showSnackBar(SnackBar(
    content: Text(text),
    duration: Duration(seconds: undo == null ? 4 : 8),
    persist: false,
    action: undo == null ? null : SnackBarAction(label: 'Rückgängig', onPressed: undo),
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

  Widget completeLabel(MaintenanceTask t) => Text(_doneToday(t) ? 'Heute erledigt' : 'Erledigt');

  Future<void> complete(MaintenanceTask t, {DateTime? day}) async {
    if (!_tapped.add(t)) return;
    setState(() {});
    final messenger = ScaffoldMessenger.of(context), server = ApiConfig.baseUrl;
    try {
      final done = await MaintenanceService().complete(t, day: day);
      final next = done.task.dueDate;
      showNote(
        messenger,
        '„${t.name}“ erledigt.${next == null ? '' : ' Nächstes Mal am ${formatDate(next)}.'}',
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
      message = '„${t.name}“ ist wieder offen${due == null ? '' : ', Termin ${formatDate(due)}'}.';
    } on FoodStockApiException catch (e) {
      message = _problem(e);
    }
    showNote(messenger, message);
    MaintenanceService.changed.value++;
  }

  static String _problem(FoodStockApiException e) => [
        e.message,
        if (e.isOffline) 'Bitte mit Verbindung noch einmal versuchen, doppelt zählt es nicht.',
        if (e.statusCode >= 500 && e.statusCode != 503)
          'Ob es angekommen ist, ist offen. Ein zweiter Versuch zählt nicht doppelt.',
      ].join(' ');
}
