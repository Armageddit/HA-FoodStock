import '../core/app_language.dart';
import 'transaction.dart' show localTime;

/// Zeiteinheiten für den Abstand, benannt wie im Backend.
enum IntervalUnit {
  day,
  week,
  month,
  year;

  String get one => _word(1);
  String get many => _word(2);

  String _word(int n) => switch (this) {
        day => l10n.daysWord(n: n),
        week => l10n.weeksWord(n: n),
        month => l10n.monthsWord(n: n),
        year => l10n.yearsWord(n: n),
      };
}

/// Abstand zwischen zwei Terminen, z. B. 4 Wochen.
class MaintenanceInterval {
  static const maxCount = 999; // Grenze des Backends

  final int count;
  final IntervalUnit unit;
  const MaintenanceInterval(this.count, this.unit);

  /// „alle 4 Wochen“ oder „jeden Monat“.
  String get text => switch (unit) {
        IntervalUnit.day => l10n.everyDays(n: count),
        IntervalUnit.week => l10n.everyWeeks(n: count),
        IntervalUnit.month => l10n.everyMonths(n: count),
        IntervalUnit.year => l10n.everyYears(n: count),
      };

  /// Der nächste Termin nach [day], gerechnet wie im Backend: Gibt es den Tag im
  /// Zielmonat nicht, gilt dessen letzter.
  DateTime after(DateTime day) {
    final months = switch (unit) { IntervalUnit.month => count, IntervalUnit.year => 12 * count, _ => 0 };
    if (months == 0) return DateTime(day.year, day.month, day.day + count * (unit == IntervalUnit.week ? 7 : 1));
    final last = DateTime(day.year, day.month + months + 1, 0).day;
    return DateTime(day.year, day.month + months, day.day < last ? day.day : last);
  }

  @override
  bool operator ==(Object other) => other is MaintenanceInterval && other.count == count && other.unit == unit;
  @override
  int get hashCode => Object.hash(count, unit);
}

/// Eine Aufgabe aus `GET /maintenance`.
class MaintenanceTask {
  final int id;
  final String name;
  final String? note;

  /// Null bei einer einmaligen Aufgabe.
  final MaintenanceInterval? interval;

  /// Null, wenn eine einmalige Aufgabe erledigt ist.
  final DateTime? dueDate;
  final DateTime? lastDoneOn;
  final String? lastDoneBy;

  /// Falsch, wenn sie inzwischen entfernt ist.
  final bool active;

  const MaintenanceTask({
    required this.id,
    required this.name,
    this.note,
    this.interval,
    this.dueDate,
    this.lastDoneOn,
    this.lastDoneBy,
    this.active = true,
  });

  factory MaintenanceTask.fromJson(Map<String, dynamic> json) {
    final count = json['interval_count'] as int?, unit = json['interval_unit'] as String?;
    return MaintenanceTask(
      id: json['id'] as int,
      name: json['name'] as String,
      note: json['note'] as String?,
      interval: count == null || unit == null ? null : MaintenanceInterval(count, IntervalUnit.values.byName(unit)),
      dueDate: DateTime.tryParse(json['due_date'] as String? ?? ''),
      lastDoneOn: DateTime.tryParse(json['last_done_on'] as String? ?? ''),
      lastDoneBy: json['last_done_by'] as String?,
      active: json['active'] as bool? ?? true,
    );
  }
}

/// Ein Eintrag im Verlauf einer Aufgabe.
class MaintenanceEntry {
  final int id;
  final DateTime doneOn;
  final String username;
  final DateTime recordedAt; // Ortszeit
  final bool undone;

  /// Ob der angemeldete Benutzer diesen Eintrag zurücknehmen darf und kann.
  final bool canUndo;

  const MaintenanceEntry({
    required this.id,
    required this.doneOn,
    required this.username,
    required this.recordedAt,
    required this.undone,
    required this.canUndo,
  });

  factory MaintenanceEntry.fromJson(Map<String, dynamic> json) => MaintenanceEntry(
        id: json['id'] as int,
        doneOn: DateTime.parse(json['done_on'] as String),
        username: json['username'] as String,
        recordedAt: localTime(json['recorded_at'] as String),
        undone: json['undone'] as bool,
        canUndo: json['can_undo'] as bool,
      );
}
