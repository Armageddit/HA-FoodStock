import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../../models/brand.dart';
import '../../models/inventory_entry.dart';
import '../../models/product.dart';
import '../../scan/fefo.dart';
import '../../services/foodstock_api_client.dart';
import '../../services/product_service.dart';
import '../../services/server_version.dart';
import 'dialogs.dart';
import 'server_address.dart' show MessageBox, SmallSpinner;
import 'tab_loader.dart' show formatDate, packageText;

/// Gezählter Bestand und der, den das Backend nach der Korrektur meldet.
typedef StockCorrection = ({int counted, int stock});

/// Fragt den gezählten Bestand und den Grund ab und bucht die Differenz zu [stock].
/// Stehen mehr Packungen in der Liste als gezählt, muss klar sein, welche fehlen.
class CorrectStockDialog extends StatefulWidget {
  final Product product;
  final int stock;

  /// Was unter „Bestand“ steht. Zusammen kann es mehr sein als [stock], weil
  /// Server bis 1.0.3 beim Verringern keine Packung austragen.
  final List<InventoryEntry> packages;
  final Map<int, String> places;
  const CorrectStockDialog(
      {super.key, required this.product, required this.stock, required this.packages, required this.places});
  @override
  State<CorrectStockDialog> createState() => _CorrectStockDialogState();
}

class _CorrectStockDialogState extends State<CorrectStockDialog> {
  static const _reasons = ['Nachgezählt', 'Weggeworfen', 'Verschenkt'];
  static const _maxDelta = 1000; // Grenze des Backends

  /// Gilt für alle Versuche in diesem Dialog, damit das Backend nur einmal bucht.
  final _operationId = const Uuid().v4();
  late final _reason = TextEditingController()..addListener(() => setState(() {}));
  late int _counted = widget.stock < 0 ? 0 : widget.stock;
  bool _saving = false;

  /// Der letzte Versuch ist vielleicht angekommen. Dann darf sich nichts mehr
  /// ändern, sonst passt die Eingabe nicht zur schon gebuchten Korrektur.
  bool _unclear = false;
  String? _error;

  int get _delta => _counted - widget.stock;
  late final _listed = _sum(widget.packages);

  /// So viel steht zu viel in der Liste. Ältere Server können es nicht austragen.
  int get _surplus => ServerVersion.isRecent ? max(0, _listed - _counted) : 0;

  /// Packungen mit demselben MHD und Lagerort sehen gleich aus und stehen in einer Zeile.
  late final List<List<InventoryEntry>> _rows = () {
    final rows = <(DateTime?, int?), List<InventoryEntry>>{};
    for (final e in widget.packages) {
      (rows[(e.expirationDate, e.storageLocationId)] ??= []).add(e);
    }
    return rows.values.toList();
  }();

  /// Wie viel je Zeile fehlt. Vorgeschlagen ist das früheste MHD.
  late List<int> _gone = _proposal();
  List<int> _proposal() {
    final plan = fefoPlan(widget.packages, _surplus);
    return [for (final row in _rows) plan.where((p) => row.contains(p.$1)).fold(0, (sum, p) => sum + p.$2)];
  }

  bool get _mustChoose => _surplus > 0 && _surplus < _listed && _rows.length > 1;
  int get _chosen => _gone.fold(0, (sum, n) => sum + n);

  /// Einen kürzeren Grund lehnt das Backend ab.
  bool get _complete =>
      (_delta != 0 || _surplus > 0) && _chosen == _surplus && _reason.text.trim().length >= 3;

  List<(InventoryEntry, int)> get _packages =>
      [for (final (i, row) in _rows.indexed) ...fefoPlan(row, _gone[i])];

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final stock = await ProductService().correctStock(widget.product.id,
          delta: _delta, reason: _reason.text.trim(), operationId: _operationId, packages: _packages);
      if (mounted) Navigator.pop(context, (counted: _counted, stock: stock));
    } on FoodStockApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _unclear = _unclear || e.isOffline || e.statusCode >= 500;
        _error = _unclear
            ? '${e.message}\nOb die Korrektur angekommen ist, ist offen. „Erneut versuchen“ bucht sie nicht doppelt.'
            : e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final change = 'Von ${widget.stock} auf $_counted ${p.unit}, also ${_delta.abs()}';
    final canReduce = ServerVersion.isRecent || widget.stock <= 0;
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        title: const Text('Bestand korrigieren'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Wie viel ${brandedName(p.name, p.manufacturer)} ist wirklich da?'),
            const SizedBox(height: 12),
            if (!_unclear) ...[
              IgnorePointer(
                ignoring: _saving,
                child: Center(
                  child: QuantityStepper(
                    value: _counted,
                    min: !canReduce ? widget.stock : max(0, widget.stock - _maxDelta),
                    max: widget.stock + _maxDelta,
                    onChanged: (v) => setState(() {
                      _counted = v;
                      _gone = _proposal();
                    }),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Text(
              switch (_delta) {
                0 when _surplus > 0 =>
                  'So viel steht schon in FoodStock, unter „Bestand“ aber noch $_listed ${p.unit}.',
                0 => 'So viel steht schon in FoodStock.',
                < 0 => '$change weniger.',
                _ when _surplus > 0 => '$change mehr. Unter „Bestand“ stehen noch $_listed ${p.unit}.',
                _ => '$change mehr, ohne MHD.',
              },
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            if (!canReduce) ...[
              const SizedBox(height: 8),
              Text(ServerVersion.tooOld('Zum Verringern'), style: Theme.of(context).textTheme.bodySmall),
            ],
            if (_mustChoose) ..._choosePackages(context),
            const SizedBox(height: 16),
            TextField(
              controller: _reason,
              readOnly: _saving || _unclear,
              inputFormatters: [LengthLimitingTextInputFormatter(1000)],
              decoration: const InputDecoration(labelText: 'Grund', border: OutlineInputBorder()),
            ),
            if (!_unclear) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final reason in _reasons)
                    ActionChip(label: Text(reason), onPressed: _saving ? null : () => _reason.text = reason),
                ],
              ),
            ],
            if (_error != null) ...[const SizedBox(height: 12), MessageBox(_error!)],
          ],
        ),
        actions: [
          TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Abbrechen')),
          FilledButton(
            onPressed: _saving || !_complete ? null : _submit,
            child: _saving ? const SmallSpinner() : Text(_unclear ? 'Erneut versuchen' : 'Korrigieren'),
          ),
        ],
      ),
    );
  }

  List<Widget> _choosePackages(BuildContext context) {
    final theme = Theme.of(context), unit = widget.product.unit;
    if (_unclear) {
      return [
        const SizedBox(height: 8),
        for (final (e, quantity) in _packages)
          Text('$quantity × ${packageText(e, widget.places[e.storageLocationId])}', textAlign: TextAlign.center),
      ];
    }
    return [
      const SizedBox(height: 16),
      Text(_surplus == 1 ? 'Welche fehlt?' : 'Welche $_surplus fehlen?', style: theme.textTheme.titleMedium),
      for (final (i, row) in _rows.indexed)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(switch (row.first.expirationDate) { null => 'ohne MHD', final d => 'MHD ${formatDate(d)}' }),
                    Text(
                      [?widget.places[row.first.storageLocationId], '${_sum(row)} $unit'].join(', '),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IgnorePointer(
                ignoring: _saving,
                child: QuantityStepper(
                  value: _gone[i],
                  min: 0,
                  max: _sum(row),
                  onChanged: (v) => setState(() => _gone[i] = v),
                ),
              ),
            ],
          ),
        ),
      const SizedBox(height: 8),
      Text(
        'Ausgewählt: $_chosen von $_surplus',
        style: _chosen == _surplus ? null : TextStyle(color: theme.colorScheme.error),
      ),
    ];
  }

  static int _sum(List<InventoryEntry> row) => row.fold(0, (sum, e) => sum + e.quantity);
}
