import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/maintenance_task.dart';
import '../services/foodstock_api_client.dart';
import '../services/maintenance_service.dart';
import '../services/offline_cache.dart';
import 'widgets/completes_tasks.dart' show showNote;
import 'widgets/dialogs.dart' show confirmLeaving;
import 'widgets/server_address.dart' show MessageBox, SmallSpinner;
import 'widgets/tab_loader.dart' show formatDate;

/// Legt eine Aufgabe an oder ändert [task]. Nur für Administratoren.
class MaintenanceFormPage extends StatefulWidget {
  final MaintenanceTask? task;
  const MaintenanceFormPage({super.key, this.task});
  @override
  State<MaintenanceFormPage> createState() => _MaintenanceFormPageState();
}

class _MaintenanceFormPageState extends State<MaintenanceFormPage> {
  late final _old = widget.task;
  late final _name = TextEditingController(text: _old?.name);
  late final _note = TextEditingController(text: _old?.note);
  late final _count = TextEditingController(text: '${_old?.interval?.count ?? 1}');
  late IntervalUnit _unit = _old?.interval?.unit ?? IntervalUnit.month;
  late bool _repeats = _old == null || _old.interval != null;

  /// Davon aus wird gerechnet. Beim Bearbeiten steht es fest.
  late DateTime? _last = _old?.lastDoneOn;

  /// Von Hand gewählter Termin. Solange er null ist, gilt der vorgeschlagene.
  DateTime? _chosen;
  bool _saving = false, _checked = false;

  /// Versuche ohne Antwort. Vielleicht ist einer davon angekommen.
  final _tried = <MaintenanceTask>[];

  /// Gab es schon vorher. Eine gleiche darunter ist nicht die eigene.
  late final Future<Set<int>> _before;
  String? _error;
  late final Object _start;

  @override
  void initState() {
    super.initState();
    // Weicht der Termin vom ausgerechneten ab, hat ihn schon jemand von Hand gewählt.
    if (_last == null || _proposal != _old?.dueDate) _chosen = _old?.dueDate;
    _start = _entered;
    _before = OfflineCache.readMaintenance().then((saved) => {...?saved?.$1.map((t) => t.id)});
  }

  Object get _entered => (_name.text, _note.text, _count.text, _unit, _repeats, _last, _chosen);

  @override
  void dispose() {
    for (final text in [_name, _note, _count]) {
      text.dispose();
    }
    super.dispose();
  }

  /// Null bei einmaligen Aufgaben und solange die Zahl nicht stimmt.
  MaintenanceInterval? get _interval {
    final count = int.tryParse(_count.text) ?? 0;
    return !_repeats || count < 1 || count > MaintenanceInterval.maxCount ? null : MaintenanceInterval(count, _unit);
  }

  DateTime? get _proposal => _interval?.after(_last ?? _today);
  DateTime? get _due => _chosen ?? _proposal ?? _old?.dueDate;

  static DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  /// Eine erledigte einmalige Aufgabe darf ohne neuen Termin bleiben.
  bool get _finished => _old != null && _old.dueDate == null && !_repeats;

  String? get _nameProblem => _name.text.trim().isEmpty ? 'Bitte einen Namen eingeben' : null;
  String? get _countProblem => _repeats && _interval == null ? '1 bis ${MaintenanceInterval.maxCount}' : null;
  String? get _dueProblem => _due == null && !_finished ? 'Bitte einen Termin wählen' : null;

  Future<DateTime?> _pick(DateTime? current, {required DateTime first, required DateTime last, required String help}) {
    FocusScope.of(context).unfocus();
    var initial = current ?? _today;
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    return showDatePicker(context: context, initialDate: initial, firstDate: first, lastDate: last, helpText: help);
  }

  Future<void> _pickDue() async {
    final picked = await _pick(_due,
        first: DateTime(_today.year - 10), last: DateTime(_today.year + 50, 12, 31), help: 'Nächster Termin');
    if (picked != null && mounted) setState(() => _chosen = picked);
  }

  Future<void> _pickLast() async {
    final picked =
        await _pick(_last, first: DateTime(_today.year - 10), last: _today, help: 'Zuletzt erledigt am');
    if (picked != null && mounted) setState(() => _last = picked);
  }

  Future<void> _save() async {
    setState(() => _checked = true);
    if (_saving || [_nameProblem, _countProblem, _dueProblem].any((p) => p != null)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final name = _name.text.trim(), text = _note.text.trim(), note = text.isEmpty ? null : text;
    final interval = _interval, service = MaintenanceService();
    var due = _due, sending = false;
    MaintenanceTask entered(DateTime? due) =>
        MaintenanceTask(id: _old?.id ?? 0, name: name, note: note, interval: interval, dueDate: due);
    try {
      // Anders als beim Erledigen gibt es beim Anlegen keine Vorgangsnummer. Nach einer
      // verlorenen Antwort zeigt erst die Liste, ob die Aufgabe schon da ist.
      final before = await _before;
      final old = _old ?? (_tried.isEmpty ? null : (await service.getTasks()).where((t) => _isTried(t, before)).firstOrNull);
      final tried = [..._tried];
      if (_old != null && _chosen == null && (due != _old.dueDate || _tried.isNotEmpty)) {
        // Hat sie gerade jemand erledigt oder das zurückgenommen, zählt der neue Abstand ab dem richtigen Tag.
        final now = (await service.getTasks()).where((t) => t.id == _old.id).firstOrNull;
        if (now != null && now.lastDoneOn != _last) {
          due = now.lastDoneOn == null ? now.dueDate : interval?.after(now.lastDoneOn!);
          tried.add(entered(now.dueDate));
        }
      }
      sending = true;
      final saved = old == null
          ? await service.create(name: name, note: note, interval: interval, dueDate: due!)
          : await service.update(old, name: name, note: note, interval: interval, dueDate: due, tried: tried);
      MaintenanceService.changed.value++;
      if (!mounted) return;
      showNote(
          messenger,
          !saved.active
              ? '„$name“ wurde inzwischen entfernt.'
              : _old == null
                  ? '„$name“ angelegt.'
                  : '„$name“ gespeichert.');
      Navigator.pop(context);
    } catch (e) {
      final problem = e is FoodStockApiException ? e : null;
      final open = sending && (problem == null || problem.isOffline || problem.statusCode >= 500 && problem.statusCode != 503);
      if (open) {
        _tried.add(entered(due));
        // Nach „Zurück“ soll die Liste zeigen, was wirklich gilt.
        MaintenanceService.changed.value++;
      }
      if (!mounted) return;
      final message = problem?.message ?? 'Unerwartete Antwort. Ist das die FoodStock-Adresse?';
      setState(() {
        _saving = false;
        _error = open ? '$message\nOb es angekommen ist, ist offen. Du kannst noch einmal speichern.' : message;
      });
    }
  }

  bool _isTried(MaintenanceTask t, Set<int> before) =>
      t.lastDoneOn == null &&
      !before.contains(t.id) &&
      _tried.any((a) => t.name == a.name && t.note == a.note && t.interval == a.interval && t.dueDate == a.dueDate);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(_old == null ? 'Neue Aufgabe' : 'Aufgabe bearbeiten')),
        body: PopScope(
          canPop: !_saving && _entered == _start,
          onPopInvokedWithResult: (didPop, _) async {
            if (!didPop && !_saving && await confirmLeaving(context) && context.mounted) Navigator.pop(context);
          },
          child: AbsorbPointer(
            absorbing: _saving,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _name,
                    maxLength: 120,
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Name',
                      hintText: 'z. B. Wasserfilter wechseln',
                      errorText: _checked ? _nameProblem : null,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _note,
                    minLines: 1,
                    maxLines: 5,
                    inputFormatters: [LengthLimitingTextInputFormatter(1000)],
                    textCapitalization: TextCapitalization.sentences,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Hinweis (freiwillig)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Wiederholen'),
                    subtitle: Text(_repeats
                        ? 'Nach „Erledigt“ kommt der nächste Termin von selbst.'
                        : 'Einmalige Aufgabe, nach „Erledigt“ ist sie fertig.'),
                    value: _repeats,
                    onChanged: (v) => setState(() => _repeats = v),
                  ),
                  if (_repeats) ...[
                    const SizedBox(height: 8),
                    _intervalFields(),
                    if (_old == null)
                      _dateTile(
                        Icons.event_available_outlined,
                        'Zuletzt erledigt am',
                        _last == null ? 'Freiwillig, nur um den Termin auszurechnen' : formatDate(_last!),
                        _pickLast,
                        reset: _last == null ? null : ('Datum entfernen', () => setState(() => _last = null)),
                      ),
                  ],
                  _dateTile(
                    Icons.event_outlined,
                    'Nächster Termin',
                    _due == null ? (_finished ? 'Keiner, die Aufgabe ist erledigt' : 'Bitte wählen') : formatDate(_due!),
                    _pickDue,
                    error: _checked ? _dueProblem : null,
                    reset: _chosen == null || _proposal == null || _chosen == _proposal
                        ? null
                        : ('Termin aus dem Abstand ausrechnen', () => setState(() => _chosen = null)),
                  ),
                  if (_error != null) ...[const SizedBox(height: 12), MessageBox(_error!)],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: _saving ? const SmallSpinner() : Text(_old == null ? 'Anlegen' : 'Speichern'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _intervalFields() => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: TextField(
              controller: _count,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Alle',
                errorText: _countProblem,
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: DropdownButtonFormField<IntervalUnit>(
              initialValue: _unit,
              isExpanded: true,
              decoration: const InputDecoration(border: OutlineInputBorder()),
              items: [
                for (final u in IntervalUnit.values)
                  DropdownMenuItem(value: u, child: Text(_interval?.count == 1 ? u.one : u.many)),
              ],
              onChanged: (u) => setState(() => _unit = u!),
            ),
          ),
        ],
      );

  Widget _dateTile(IconData icon, String label, String value, VoidCallback onTap,
          {String? error, (String, VoidCallback)? reset}) =>
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon),
        title: Text(label),
        subtitle: Text(error ?? value,
            style: error == null ? null : TextStyle(color: Theme.of(context).colorScheme.error)),
        trailing: reset == null
            ? const Icon(Icons.chevron_right)
            : IconButton(tooltip: reset.$1, icon: const Icon(Icons.clear), onPressed: reset.$2),
        onTap: onTap,
      );
}
