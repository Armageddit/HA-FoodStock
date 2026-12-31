import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../../models/brand.dart';
import '../../models/product.dart';
import '../../services/foodstock_api_client.dart';
import '../../services/product_service.dart';
import 'dialogs.dart';
import 'server_address.dart' show MessageBox, SmallSpinner;

/// Gezählter Bestand und der, den das Backend nach der Korrektur meldet.
typedef StockCorrection = ({int counted, int stock});

/// Fragt den gezählten Bestand und den Grund ab und bucht die Differenz zu [stock].
class CorrectStockDialog extends StatefulWidget {
  final Product product;
  final int stock;
  const CorrectStockDialog({super.key, required this.product, required this.stock});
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
          delta: _delta, reason: _reason.text.trim(), operationId: _operationId);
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
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        scrollable: true,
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
                    min: widget.stock > _maxDelta ? widget.stock - _maxDelta : 0,
                    max: widget.stock + _maxDelta,
                    onChanged: (v) => setState(() => _counted = v),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Text(
              switch (_delta) {
                0 => 'So viel steht schon in FoodStock.',
                < 0 => '$change weniger.',
                _ => '$change mehr, ohne MHD.',
              },
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleSmall,
            ),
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
            // Einen kürzeren Grund lehnt das Backend ab.
            onPressed: _saving || _delta == 0 || _reason.text.trim().length < 3 ? null : _submit,
            child: _saving ? const SmallSpinner() : Text(_unclear ? 'Erneut versuchen' : 'Korrigieren'),
          ),
        ],
      ),
    );
  }
}
