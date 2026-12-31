import 'package:flutter/material.dart';

import '../../services/foodstock_api_client.dart';
import 'server_address.dart';

/// Lädt Daten, sobald der Tab sichtbar wird, und zeigt Laden, Fehler und
/// Inhalt einheitlich an. Herunterziehen lädt neu.
class TabLoader<T> extends StatefulWidget {
  final bool active;
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;

  const TabLoader({super.key, required this.active, required this.load, required this.builder});

  @override
  State<TabLoader<T>> createState() => _TabLoaderState<T>();
}

class _TabLoaderState<T> extends State<TabLoader<T>> {
  T? _data;
  String? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    if (widget.active) _load();
  }

  @override
  void didUpdateWidget(covariant TabLoader<T> old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    T? data;
    String? error;
    try {
      data = await widget.load();
    } on FoodStockApiException catch (e) {
      error = e.message;
    } catch (e) {
      error = 'Unerwarteter Fehler: $e';
    }
    if (!mounted || request != _request) return;
    setState(() {
      if (data != null) _data = data;
      _error = error;
    });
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
                label: const Text('Erneut versuchen'),
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      children: [
        if (error != null) Padding(padding: const EdgeInsets.all(8), child: MessageBox('Nicht aktuell: $error')),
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
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

int daysUntil(DateTime d, {DateTime? now}) {
  final n = now ?? DateTime.now();
  return DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(n.year, n.month, n.day)).inDays;
}

/// Ampelfarbe für ein MHD.
Color expiryColor(DateTime? date) {
  if (date == null) return Colors.grey;
  final days = daysUntil(date);
  if (days < 0) return Colors.red.shade900;
  if (days <= 3) return Colors.red;
  if (days <= 7) return Colors.orange.shade800;
  if (days <= 14) return Colors.amber.shade800;
  return Colors.green.shade700;
}

String expiryText(DateTime? date) {
  if (date == null) return 'ohne MHD';
  final days = daysUntil(date);
  final when = switch (days) {
    < -1 => 'seit ${-days} Tagen abgelaufen',
    -1 => 'gestern abgelaufen',
    0 => 'läuft heute ab',
    1 => 'noch 1 Tag',
    _ => 'noch $days Tage',
  };
  return '${formatDate(date)}, $when';
}
