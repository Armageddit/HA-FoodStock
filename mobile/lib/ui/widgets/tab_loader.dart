import 'package:flutter/material.dart';

import '../../core/app_language.dart';
import '../../core/app_theme.dart';
import '../../models/inventory_entry.dart';
import '../../services/foodstock_api_client.dart';
import 'server_address.dart';
import 'waiting_bookings.dart' show NoteBox;

/// Lädt Daten, sobald der Tab sichtbar wird oder die App zurückkehrt, und zeigt
/// Laden, Fehler und Inhalt einheitlich an. Herunterziehen lädt neu.
class TabLoader<T> extends StatefulWidget {
  final bool active;
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;

  /// Der gemerkte Stand und seine Uhrzeit, wenn der Server nicht erreichbar ist.
  final Future<(T, DateTime)?> Function()? offline;

  /// Steht unter der Fehlermeldung, wenn gar nichts zu laden war.
  final Widget? instead;

  /// Lädt neu, sobald sich hier etwas meldet.
  final Listenable? reloadOn;

  const TabLoader(
      {super.key,
      required this.active,
      required this.load,
      required this.builder,
      this.offline,
      this.instead,
      this.reloadOn});

  @override
  State<TabLoader<T>> createState() => _TabLoaderState<T>();
}

class _TabLoaderState<T> extends State<TabLoader<T>> {
  T? _data;
  DateTime? _asOf; // gesetzt, wenn _data der gemerkte Stand ist
  String? _error;
  int _request = 0;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _reload);
    widget.reloadOn?.addListener(_reload);
    if (widget.active) _load();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    widget.reloadOn?.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    if (widget.active) _load();
  }

  @override
  void didUpdateWidget(covariant TabLoader<T> old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    // Ohne Verbindung dauert jede Anfrage bis zum Zeitlimit. Nicht darauf warten.
    if (!FoodStockApiClient().reachable) await _showOffline(request);
    T? data;
    String? error;
    try {
      data = await widget.load();
    } on FoodStockApiException catch (e) {
      if (e.isOffline && await _showOffline(request)) return;
      error = e.message;
    } catch (e) {
      error = l10n.unexpectedError(error: e);
    }
    if (!mounted || request != _request) return;
    setState(() {
      if (data != null) {
        _data = data;
        _asOf = null;
      }
      _error = error;
    });
  }

  Future<bool> _showOffline(int request) async {
    final saved = await widget.offline?.call();
    if (saved == null) return false;
    if (mounted && request == _request) {
      setState(() {
        _data = saved.$1;
        _asOf = saved.$2;
        _error = null;
      });
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final data = _data, error = _error;
    if (data == null && error == null) return const Center(child: CircularProgressIndicator());
    if (data == null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              MessageBox(error!),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () {
                  setState(() => _error = null);
                  _load();
                },
                icon: const Icon(Icons.refresh),
                label: Text(l10n.tryAgain),
              ),
              ?widget.instead,
            ],
          ),
        ),
      );
    }
    return Column(
      children: [
        if (error != null) Padding(padding: const EdgeInsets.all(8), child: MessageBox(l10n.notCurrent(error: error))),
        if (_asOf != null)
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: NoteBox.asOf(_asOf!)),
        Expanded(child: RefreshIndicator(onRefresh: _load, child: widget.builder(context, data, _load))),
      ],
    );
  }
}

/// Text in der Mitte, der sich trotzdem herunterziehen lässt.
class EmptyHint extends StatelessWidget {
  final String text;
  const EmptyHint(this.text, {super.key});
  @override
  Widget build(BuildContext context) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 96, 24, 24),
        children: [Text(text, textAlign: TextAlign.center)],
      );
}

String formatDate(DateTime d) =>
    l10n.date(d: d.day, dd: _two(d.day), m: '${d.month}', mm: _two(d.month), yyyy: d.year);

String _two(int n) => '$n'.padLeft(2, '0');

/// Im Englischen nur der Kalender: Eingetippt wäre 01/02/2027 nicht eindeutig.
DatePickerEntryMode get dateEntryMode =>
    l10n.localeName == 'en' ? DatePickerEntryMode.calendarOnly : DatePickerEntryMode.calendar;

int daysUntil(DateTime d, {DateTime? now}) {
  final n = now ?? DateTime.now();
  return DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(n.year, n.month, n.day)).inDays;
}

/// Ampelfarbe für ein MHD.
Color expiryColor(BuildContext context, DateTime? date) =>
    StatusColors.of(context).forDays(date == null ? null : daysUntil(date));

String expiryText(DateTime? date) {
  if (date == null) return l10n.noDate;
  final days = daysUntil(date);
  final when = switch (days) {
    < -1 => l10n.expiredDays(n: -days),
    -1 => l10n.expiredYesterday,
    0 => l10n.expiresToday,
    _ => l10n.daysLeft(n: days),
  };
  return '${formatDate(date)}, $when';
}

/// Benennt eine Packung kurz, z. B. „MHD 12.05.2031, Keller“.
String packageText(InventoryEntry e, String? place) =>
    [e.expirationDate == null ? l10n.noDate : l10n.bestBefore(date: formatDate(e.expirationDate!)), ?place].join(', ');
