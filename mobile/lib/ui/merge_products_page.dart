import 'package:flutter/material.dart';

import '../models/product.dart';
import '../services/foodstock_api_client.dart';
import '../services/product_merge.dart';
import '../services/product_service.dart';
import 'widgets/product_image.dart';
import 'widgets/product_picker.dart';
import 'widgets/server_address.dart' show MessageBox, SmallSpinner;
import 'widgets/waiting_bookings.dart' show sendWaitingFor;

/// [product] ist das gebliebene, wie es jetzt ist. [gone] ist darin aufgegangen.
typedef MergedProducts = ({Product product, Product gone});

/// Auswahl, welches Produkt in [target] aufgeht.
class MergeProductsPage extends StatelessWidget {
  final Product target;
  const MergeProductsPage({super.key, required this.target});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Zusammenführen')),
        body: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Text('Welches Produkt gehört zu „${productTitle(target)}“ und soll darin aufgehen?'),
              ),
              Expanded(
                child: ProductPicker(
                  except: target.id,
                  onPicked: (source) async {
                    final merged = await askToMerge(context, target: target, source: source);
                    if (merged != null && context.mounted) Navigator.pop(context, merged);
                  },
                ),
              ),
            ],
          ),
        ),
      );
}

/// Zeigt, was beim Zusammenführen passiert, und tut es nach der Bestätigung.
/// [reason] steht darüber. Gibt null zurück, wenn nichts geschehen ist.
Future<MergedProducts?> askToMerge(BuildContext context,
        {required Product target, required Product source, String? reason}) =>
    showDialog<MergedProducts>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _MergeDialog(target, source, reason),
    );

class _MergeDialog extends StatefulWidget {
  final Product target, source;
  final String? reason;
  const _MergeDialog(this.target, this.source, this.reason);
  @override
  State<_MergeDialog> createState() => _MergeDialogState();
}

class _MergeDialogState extends State<_MergeDialog> {
  late Product _target = widget.target, _source = widget.source;

  /// Erst wenn der Stand vom Server da ist, lässt sich bestätigen.
  bool _ready = false, _busy = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  /// Was für das verschwindende Produkt noch wartet, fände es später nicht mehr.
  Future<void> _prepare() async {
    String? error;
    try {
      error = await sendWaitingFor(_source,
          name: '„${productTitle(_source)}“', consequence: 'Erst danach lässt es sich zusammenführen.');
      if (error == null) {
        final target = await ProductService().getProduct(_target.id);
        final source = await ProductService().getProduct(_source.id);
        if (!mounted) return;
        _target = target;
        _source = source;
      }
    } on FoodStockApiException catch (e) {
      error = e.message;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _ready = error == null;
      _error = error;
    });
  }

  Future<void> _merge() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final merged = await mergeProducts(_target, _source);
      if (mounted) Navigator.pop(context, (product: merged, gone: _source));
    } on FoodStockApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = [
          e.message,
          if (e.isOffline || e.statusCode >= 500)
            'Ob es geklappt hat, ist offen. Ein zweiter Versuch zählt nichts doppelt.',
        ].join('\n');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 12);
    final theme = Theme.of(context);
    return PopScope(
      canPop: !_busy || !_ready,
      child: AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        title: const Text('Ein Produkt daraus machen?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.reason != null) ...[Text(widget.reason!), gap],
            if (_ready) ...[
              // Zuerst, damit es auch bei großer Schrift ohne Blättern zu sehen ist.
              Text(
                'Das lässt sich nicht rückgängig machen.',
                style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.error),
              ),
              gap,
              _product('Bleibt', _target),
              gap,
              _product('Verschwindet', _source),
              gap,
              if (_source.unit != _target.unit) ...[
                MessageBox('Achtung, verschiedene Einheiten: „${productTitle(_source)}“ zählt in ${_source.unit}, '
                    '„${productTitle(_target)}“ in ${_target.unit}. Die Zahlen werden trotzdem einfach zusammengezählt.'),
                gap,
              ],
              Text(_stockText),
              gap,
              const Text('Auch der Verlauf und die Barcodes gehen mit.'),
            ] else if (_busy)
              const Center(child: CircularProgressIndicator()),
            if (_error != null) ...[if (_ready) gap, MessageBox(_error!)],
          ],
        ),
        actions: [
          TextButton(
            onPressed: _busy && _ready ? null : () => Navigator.pop(context),
            child: const Text('Abbrechen'),
          ),
          if (_ready)
            FilledButton(
              onPressed: _busy ? null : _merge,
              child: _busy ? const SmallSpinner() : const Text('Zusammenführen'),
            ),
        ],
      ),
    );
  }

  Widget _product(String label, Product p) => Row(
        children: [
          ProductImage(p.id, p.imageVersion),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme.of(context).textTheme.labelLarge),
                Text(productTitle(p)),
                Text('${p.active ? '' : 'Entfernt, '}${p.stock} ${p.unit} im Bestand',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ],
      );

  String get _stockText {
    final more = _source.stock, after = 'danach sind es ${_target.stock + more} ${_target.unit}';
    if (more == 0) return 'Am Bestand ändert sich nichts.';
    if (more < 0) return 'Dort wurden ${-more} ${_source.unit} mehr entnommen als eingelagert, $after.';
    return '$more ${_source.unit} ${more == 1 ? 'kommt' : 'kommen'} dazu, $after. '
        'Zählt ein Sechserpack dort als 1, bleibt das so. Die Menge kannst du danach mit „Korrigieren“ ändern.';
  }
}
