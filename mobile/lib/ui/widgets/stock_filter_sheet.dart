import 'package:flutter/material.dart';

import '../../core/app_language.dart';
import '../stock_filter.dart';
import 'tab_loader.dart' show dateEntryMode;

/// Filter für „Bestand“. Jede Auswahl gilt sofort und wird an [onChanged] gemeldet.
/// Meldet sich [changes], hat sich der Bestand geändert und alles wird neu gefragt.
Future<void> showStockFilter(
  BuildContext context, {
  required StockFilter filter,
  required Listenable changes,
  required Map<int, String> Function() places,
  required bool Function() hasAdded,
  required int Function(StockFilter) count,
  required ValueChanged<StockFilter> onChanged,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _StockFilterSheet(filter, changes, places, hasAdded, count, onChanged),
    );

class _StockFilterSheet extends StatefulWidget {
  final StockFilter filter;
  final Listenable changes;
  final Map<int, String> Function() places;

  /// Erst ab Server 1.0.5 ist bekannt, wann etwas eingelagert wurde.
  final bool Function() hasAdded;

  /// So viele Produkte zeigt ein Filter.
  final int Function(StockFilter) count;
  final ValueChanged<StockFilter> onChanged;
  const _StockFilterSheet(this.filter, this.changes, this.places, this.hasAdded, this.count, this.onChanged);
  @override
  State<_StockFilterSheet> createState() => _StockFilterSheetState();
}

class _StockFilterSheetState extends State<_StockFilterSheet> {
  late StockFilter _filter = widget.filter;

  void _set(StockFilter filter) {
    setState(() => _filter = filter);
    widget.onChanged(filter);
  }

  Future<void> _pickRange(String title, DateTime first, DateTime last, ValueChanged<DateRule> use) async {
    final range = await showDateRangePicker(
        context: context, firstDate: first, lastDate: last, initialEntryMode: dateEntryMode, helpText: title);
    if (range != null && mounted) use(DateRule.between(range.start, range.end));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: widget.changes, builder: (context, _) => _content(context));

  Widget _content(BuildContext context) {
    final hasAdded = widget.hasAdded();
    final today = DateUtils.dateOnly(DateTime.now());
    final count = widget.count(_filter);
    final places = widget.places().entries.toList()
      ..sort((a, b) => a.value.toLowerCase().compareTo(b.value.toLowerCase()));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _section(l10n.storageLocation, [
                  for (final (id, name) in [for (final p in places) (p.key as int?, p.value), (null, l10n.noLocation)])
                    FilterChip(
                      label: Text(name),
                      selected: _filter.places.contains(id),
                      onSelected: (on) => _set(_filter.withPlaces(
                          on ? {..._filter.places, id} : {for (final p in _filter.places) if (p != id) p})),
                    ),
                ]),
                _dates(l10n.expiryDate, DateRule.expiry, _filter.expiry, (rule) => _set(_filter.withExpiry(rule)),
                    DateTime(today.year - 10), DateTime(today.year + 30)),
                if (hasAdded)
                  _dates(l10n.stored, DateRule.added, _filter.added, (rule) => _set(_filter.withAdded(rule)),
                      DateTime(2020), today),
                _section(l10n.sortBy, [
                  for (final order in StockOrder.values)
                    if (order != StockOrder.added || hasAdded)
                      ChoiceChip(
                        label: Text(order.label),
                        selected: _filter.order == order,
                        onSelected: (_) => _set(_filter.withOrder(order)),
                      ),
                ]),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: OverflowBar(
            alignment: MainAxisAlignment.spaceBetween,
            overflowAlignment: OverflowBarAlignment.end,
            spacing: 12,
            children: [
              TextButton(
                onPressed: _filter.count == 0 ? null : () => _set(StockFilter(order: _filter.order)),
                child: Text(l10n.reset),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l10n.showProducts(n: count)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Noch einmal antippen hebt die Auswahl auf.
  Widget _dates(String title, List<DateRule> rules, DateRule? current, ValueChanged<DateRule?> use, DateTime first,
      DateTime last) {
    final own = current != null && !rules.contains(current);
    return _section(title, [
      for (final rule in rules)
        ChoiceChip(
          label: Text(rule.label),
          selected: rule == current,
          onSelected: (on) => use(on ? rule : null),
        ),
      ChoiceChip(
        label: Text(own ? current.label : l10n.choosePeriod),
        selected: own,
        onSelected: (on) => on ? _pickRange(title, first, last, use) : use(null),
      ),
    ]);
  }

  Widget _section(String title, List<Widget> chips) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Wrap(spacing: 8, children: chips),
          ],
        ),
      );
}
