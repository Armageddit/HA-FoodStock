import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/maintenance_task.dart';
import 'api_config.dart';
import 'auth_service.dart';
import 'foodstock_api_client.dart';
import 'inventory_service.dart' show isoDate;
import 'offline_cache.dart';

/// Was nach dem Erledigen oder Zurücknehmen gilt. [entryId] ist der Eintrag im Verlauf.
typedef MaintenanceResult = ({int entryId, MaintenanceTask task});

/// Wartungsaufgaben, ab Server 1.0.6. Erledigen dürfen alle, anlegen, ändern und
/// entfernen nur Administratoren.
class MaintenanceService {
  /// Meldet jede Änderung an den Aufgaben, auch eine vermutete.
  static final changed = ValueNotifier(0);

  /// So viele Einträge aus dem Verlauf werden geladen.
  static const historyLimit = 100;

  /// Angefangenes Erledigen, dessen Antwort fehlt: der Stand der Aufgabe vorher und
  /// die Vorgangsnummer. Solange sich die Aufgabe nicht ändert, gilt beides weiter.
  /// So trägt der Server auch nach einer verlorenen Antwort nur einmal ein.
  static final _unconfirmed = <_Attempt, (_TaskState, String)>{};

  final FoodStockApiClient _api = FoodStockApiClient();

  Future<List<MaintenanceTask>> getTasks() async {
    final server = ApiConfig.baseUrl;
    final list = await OfflineCache.fetch(OfflineCache.maintenance);
    final tasks = [for (final t in list) MaintenanceTask.fromJson(t as Map<String, dynamic>)];
    final states = {for (final t in tasks) t.id: _state(t)};
    _unconfirmed.removeWhere((key, attempt) => key.$1 == server && states[key.$2] != attempt.$1);
    return tasks;
  }

  /// Trägt [task] als erledigt ein, ohne [day] für heute nach der Uhr des Servers.
  Future<MaintenanceResult> complete(MaintenanceTask task, {DateTime? day}) async {
    final key = (ApiConfig.baseUrl, task.id, day), state = _state(task);
    // Steht ein Versuch für einen anderen Tag noch offen, zählten sonst am Ende beide.
    bool other(Object? k) => k != key && k is _Attempt && k.$1 == key.$1 && k.$2 == key.$2;
    if (_unconfirmed.keys.any(other)) {
      final now = (await getTasks()).where((t) => t.id == task.id).firstOrNull;
      if (now == null || _state(now) != state) throw const FoodStockApiException(409, 'Die Aufgabe hat sich inzwischen geändert. Bitte noch einmal ansehen.');
      _unconfirmed.removeWhere((k, _) => other(k));
    }
    final known = _unconfirmed[key];
    final operation = known != null && known.$1 == state ? known.$2 : const Uuid().v4();
    _unconfirmed[key] = (state, operation);
    try {
      final result = await _result(() => _api.postJson('/maintenance/${task.id}/done', {
            'done_on': ?(day == null ? null : isoDate(day)),
            'client_operation_id': operation,
          }));
      _unconfirmed.remove(key);
      return result;
    } on FoodStockApiException catch (e) {
      // Dann ist sicher nichts eingetragen.
      if (e.statusCode >= 400 && e.statusCode < 500) _unconfirmed.remove(key);
      rethrow;
    }
  }

  /// Nimmt den letzten Eintrag zurück. Ein zweiter Versuch ändert nichts mehr.
  Future<MaintenanceResult> undo(int taskId, int entryId) =>
      _result(() => _api.postJson('/maintenance/$taskId/history/$entryId/undo', const {}));

  /// Wer die Aufgabe wann erledigt hat, neueste zuerst.
  Future<List<MaintenanceEntry>> getHistory(int taskId) async {
    final list = await _api.getJson('/maintenance/$taskId/history?limit=$historyLimit') as List<dynamic>;
    return [for (final e in list) MaintenanceEntry.fromJson(e as Map<String, dynamic>)];
  }

  Future<MaintenanceTask> create(
          {required String name, String? note, MaintenanceInterval? interval, required DateTime dueDate}) =>
      _save(() => _api.postJson('/maintenance', {
            'name': name,
            'note': note,
            ..._intervalFields(interval),
            'due_date': isoDate(dueDate),
          }));

  /// Schickt nur, was sich gegenüber [old] ändert. Sonst würde zum Beispiel ein neuer
  /// Name den Termin zurückdrehen, wenn jemand die Aufgabe gerade erledigt hat.
  /// [tried] sind frühere Versuche ohne Antwort: Vielleicht gilt schon einer davon.
  Future<MaintenanceTask> update(MaintenanceTask old,
      {required String name,
      String? note,
      MaintenanceInterval? interval,
      DateTime? dueDate,
      Iterable<MaintenanceTask> tried = const []}) async {
    bool changes(bool Function(MaintenanceTask) differs) => differs(old) || tried.any(differs);
    final fields = {
      if (changes((t) => t.name != name)) 'name': name,
      if (changes((t) => t.note != note)) 'note': note,
      if (changes((t) => t.interval != interval)) ..._intervalFields(interval),
      if (dueDate != null && changes((t) => t.dueDate != dueDate)) 'due_date': isoDate(dueDate),
    };
    return fields.isEmpty ? old : await _save(() => _api.patchJson('/maintenance/${old.id}', fields));
  }

  /// Das Backend löscht nicht, sondern blendet die Aufgabe aus.
  Future<void> remove(int id) async {
    final server = ApiConfig.baseUrl;
    await AuthService().asAdmin(() => _api.deleteJson('/maintenance/$id'));
    await OfflineCache.rememberTask({'id': id, 'active': false}, server);
  }

  Future<void> restore(int id) => _save(() => _api.patchJson('/maintenance/$id', {'active': true}));

  static Map<String, Object?> _intervalFields(MaintenanceInterval? interval) =>
      {'interval_count': interval?.count, 'interval_unit': interval?.unit.name};

  Future<MaintenanceTask> _save(Future<dynamic> Function() request) async {
    final server = ApiConfig.baseUrl, data = await AuthService().asAdmin(request);
    if (data is! Map<String, dynamic> || data['id'] is! int) throw _unexpected;
    final task = MaintenanceTask.fromJson(data);
    await OfflineCache.rememberTask(data, server);
    return task;
  }

  /// Erledigt ist erst, was FoodStock bestätigt, siehe `InventoryService`.
  static Future<MaintenanceResult> _result(Future<dynamic> Function() request) async {
    final server = ApiConfig.baseUrl;
    if (await request() case {'completion_id': final int id, 'task': final Map<String, dynamic> task}) {
      await OfflineCache.rememberTask(task, server);
      return (entryId: id, task: MaintenanceTask.fromJson(task));
    }
    throw _unexpected;
  }

  static const _unexpected = FoodStockApiException(200, 'Unerwartete Antwort. Ist das die FoodStock-Adresse?');

  static _TaskState _state(MaintenanceTask t) => (t.dueDate, t.lastDoneOn);
}

/// Was erledigt werden sollte, ohne Tag für heute.
typedef _Attempt = (String server, int task, DateTime? day);
typedef _TaskState = (DateTime? dueDate, DateTime? lastDoneOn);
