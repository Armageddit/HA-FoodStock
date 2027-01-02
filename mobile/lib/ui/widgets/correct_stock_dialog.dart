import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../../core/app_language.dart';
import '../../models/brand.dart';
import '../../models/inventory_entry.dart';
import '../../models/product.dart';
import '../../scan/fefo.dart';
import '../../services/api_config.dart';
import '../../services/foodstock_api_client.dart';
import '../../services/inventory_service.dart';
import '../../services/product_service.dart';
import '../../services/server_version.dart';
import 'dialogs.dart';
import 'server_address.dart' show MessageBox, SmallSpinner;
import 'tab_loader.dart' show formatDate, packageText;

/// Bestand vor der Korrektur, der gezählte und der, den das Backend danach meldet.
typedef StockCorrection = ({int before, int counted, int stock});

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
  /// Im Verlauf stehen sie in jeder Sprache deutsch. Zu sehen ist die Übersetzung, auch dort.
  static Map<String, String> get _reasons => {
        l10n.reasonCounted: 'Nachgezählt',
        l10n.reasonThrownAway: 'Weggeworfen',
        l10n.reasonGivenAway: 'Verschenkt',
      };
  static const _maxDelta = 1000; // Grenze des Backends

  /// Gilt für alle Versuche in diesem Dialog, damit das Backend nur einmal bucht.
  final _operationId = const Uuid().v4();
  late final _reason = TextEditingController()..addListener(() => setState(() {}));
  late int _stock = widget.stock;
  late List<InventoryEntry> _packages = widget.packages;
  late int _counted = max(0, _stock);
  bool _saving = false;

  /// Der letzte Versuch ist vielleicht angekommen. Dann darf sich nichts mehr
  /// ändern, sonst passt die Eingabe nicht zur schon gebuchten Korrektur.
  bool _unclear = false;
  String? _error;

  int get _delta => _counted - _stock;
  int get _listed => _sum(_packages);

  /// So viel steht zu viel in der Liste. Ältere Server können es nicht austragen.
  int get _surplus => ServerVersion.isRecent ? max(0, _listed - _counted) : 0;

  /// Packungen mit demselben MHD und Lagerort sehen gleich aus und stehen in einer Zeile.
  List<List<InventoryEntry>> get _rows {
    final rows = <(DateTime?, int?), List<InventoryEntry>>{};
    for (final e in _packages) {
      (rows[(e.expirationDate, e.storageLocationId)] ??= []).add(e);
    }
    return rows.values.toList();
  }

  /// Wie viel je Zeile fehlt. Vorgeschlagen ist das früheste MHD.
  late List<int> _gone = _proposal();
  List<int> _proposal() {
    final plan = fefoPlan(_packages, _surplus);
    return [for (final row in _rows) plan.where((p) => row.contains(p.$1)).fold(0, (sum, p) => sum + p.$2)];
  }

  bool get _mustChoose => _surplus > 0 && _surplus < _listed && _rows.length > 1;
  int get _chosen => _gone.fold(0, (sum, n) => sum + n);

  String get _reasonToSend => _reasons[_reason.text.trim()] ?? _reason.text.trim();
  static const _minReason = 3; // Einen kürzeren Grund lehnt das Backend ab.

  bool get _complete => (_delta != 0 || _surplus > 0) && _chosen == _surplus && _reasonToSend.length >= _minReason;

  List<(InventoryEntry, int)> get _missing =>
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
          delta: _delta, reason: _reasonToSend, operationId: _operationId, packages: _missing);
      if (mounted) Navigator.pop(context, (before: _stock, counted: _counted, stock: stock));
    } on FoodStockApiException catch (e) {
      // Dann ist sicher nichts gebucht. Meist hat inzwischen jemand anders etwas entnommen.
      final refused = const {404, 409, 422}.contains(e.statusCode);
      final reloaded = refused && await _reload();
      if (!mounted) return;
      setState(() {
        _saving = false;
        _unclear = !refused && (_unclear || e.isOffline || e.statusCode >= 500);
        _error = [
          e.message,
          if (reloaded) l10n.stockReloaded,
          if (_unclear)
            l10n.unclearCorrection,
        ].join('\n');
      });
    }
  }

  Future<bool> _reload() async {
    try {
      final product = await ProductService().getProduct(widget.product.id);
      final packages = await InventoryService().getInventoryForProduct(widget.product.id);
      if (!mounted) return false;
      setState(() {
        _stock = product.stock;
        _packages = packages;
        _gone = _proposal();
      });
      return true;
    } on FoodStockApiException catch (_) {
      return false; // Der Grund der Ablehnung sagt schon genug.
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final change = l10n.stockChange(before: _stock, after: amountText(_counted, p.unit), n: _delta.abs());
    final canReduce = ServerVersion.isRecent || _stock <= 0;
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        title: Text(l10n.correctStock),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.howMuchReally(name: brandedName(p.name, p.manufacturer))),
            const SizedBox(height: 12),
            if (!_unclear) ...[
              IgnorePointer(
                ignoring: _saving,
                child: Center(
                  child: QuantityStepper(
                    value: _counted,
                    min: !canReduce ? _stock : max(0, _stock - _maxDelta),
                    max: _stock + _maxDelta,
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
                  l10n.sameButListed(app: ApiConfig.productName, listed: amountText(_listed, p.unit)),
                0 => l10n.sameStock(app: ApiConfig.productName),
                < 0 => l10n.changeLess(change: change),
                _ when _surplus > 0 => l10n.changeMoreListed(change: change, listed: amountText(_listed, p.unit)),
                _ => l10n.changeMore(change: change),
              },
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            if (!canReduce) ...[
              const SizedBox(height: 8),
              Text(ServerVersion.tooOld(l10n.forReducing), style: Theme.of(context).textTheme.bodySmall),
            ],
            if (_mustChoose) ..._choosePackages(context),
            const SizedBox(height: 16),
            TextField(
              controller: _reason,
              readOnly: _saving || _unclear,
              inputFormatters: [LengthLimitingTextInputFormatter(1000)],
              decoration: InputDecoration(
                labelText: l10n.reason,
                helperText: _reasonToSend.isNotEmpty && _reasonToSend.length < _minReason ? l10n.atLeast(n: _minReason) : null,
                border: const OutlineInputBorder(),
              ),
            ),
            if (!_unclear) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final reason in _reasons.keys)
                    ActionChip(label: Text(reason), onPressed: _saving ? null : () => _reason.text = reason),
                ],
              ),
            ],
            if (_error != null) ...[const SizedBox(height: 12), MessageBox(_error!)],
          ],
        ),
        actions: [
          TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: Text(l10n.cancel)),
          FilledButton(
            onPressed: _saving || !_complete ? null : _submit,
            child: _saving ? const SmallSpinner() : Text(_unclear ? l10n.tryAgain : l10n.correct),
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
        for (final (e, quantity) in _missing)
          Text('$quantity × ${packageText(e, widget.places[e.storageLocationId])}', textAlign: TextAlign.center),
      ];
    }
    return [
      const SizedBox(height: 16),
      Text(_surplus == 1 ? l10n.whichMissingOne : l10n.whichMissing(n: _surplus), style: theme.textTheme.titleMedium),
      for (final (i, row) in _rows.indexed)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(switch (row.first.expirationDate) {
                      null => l10n.noDate,
                      final d => l10n.bestBeforeOn(date: formatDate(d)),
                    }),
                    Text(
                      [?widget.places[row.first.storageLocationId], amountText(_sum(row), unit)].join(', '),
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
        l10n.chosenOf(n: _chosen, all: _surplus),
        style: _chosen == _surplus ? null : TextStyle(color: theme.colorScheme.error),
      ),
    ];
  }

  static int _sum(List<InventoryEntry> row) => row.fold(0, (sum, e) => sum + e.quantity);
}
