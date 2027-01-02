import 'package:flutter/material.dart';

import '../core/app_language.dart';
import '../models/product.dart';
import '../services/api_config.dart';
import '../services/foodstock_api_client.dart';
import '../services/product_merge.dart';
import '../services/product_service.dart';
import 'widgets/dialogs.dart';
import 'widgets/package_question.dart';
import 'widgets/product_barcodes.dart' show sizeText;
import 'widgets/product_image.dart';
import 'widgets/product_picker.dart';
import 'widgets/server_address.dart' show MessageBox, SmallSpinner;
import 'widgets/waiting_bookings.dart' show sendWaitingFor;

/// [product] ist das gebliebene, wie es jetzt ist. [gone] ist darin aufgegangen. [size]
/// nennt zu einem seiner Barcodes die Packungsgröße, wenn sie noch zu ändern ist.
typedef MergedProducts = ({Product product, Product gone, (String, int)? size});

/// Auswahl, welches Produkt in [target] aufgeht.
class MergeProductsPage extends StatelessWidget {
  final Product target;
  const MergeProductsPage({super.key, required this.target});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(l10n.merge)),
        body: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Text(l10n.mergeWhich(product: productTitle(target))),
              ),
              Expanded(
                child: ProductPicker(
                  except: target.id,
                  onPicked: (source) async {
                    final merged = await askToMerge(context, target: target, source: source, askSize: true);
                    if (merged != null && context.mounted) closeWith(context, merged);
                  },
                ),
              ),
            ],
          ),
        ),
      );
}

/// Zeigt, was beim Zusammenführen passiert, und tut es nach der Bestätigung.
/// [reason] steht darüber. Mit [askSize] lässt sich zu einem Barcode, der bei [source] mit
/// 1 Stück steht, die Packungsgröße nennen. Gibt null zurück, wenn nichts geschehen ist.
Future<MergedProducts?> askToMerge(BuildContext context,
        {required Product target, required Product source, String? reason, bool askSize = false}) =>
    showDialog<MergedProducts>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _MergeDialog(target, source, reason, askSize),
    );

class _MergeDialog extends StatefulWidget {
  final Product target, source;
  final String? reason;
  final bool askSize;
  const _MergeDialog(this.target, this.source, this.reason, this.askSize);
  @override
  State<_MergeDialog> createState() => _MergeDialogState();
}

class _MergeDialogState extends State<_MergeDialog> {
  late Product _target = widget.target, _source = widget.source;

  /// Erst wenn der Stand vom Server da ist, lässt sich bestätigen.
  bool _ready = false, _busy = true;
  String? _error;

  /// Die genannte Packungsgröße zu [_single].
  int? _size;

  /// Ein Sechserpack, der als eigenes Produkt angelegt war, steht oft mit 1 Stück da und
  /// schlüge danach weiter 1 vor. Oft stimmt die 1 aber auch.
  String? get _single =>
      widget.askSize ? _source.barcodes.where((code) => _source.sizeOf(code) == 1).firstOrNull : null;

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
          name: productTitle(_source), consequence: l10n.mergeAfterwards);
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
      final code = _single, size = _size;
      if (!mounted) return;
      closeWith(context, (product: merged, gone: _source, size: code == null || size == null ? null : (code, size)));
    } on FoodStockApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = [
          e.message,
          if (e.isOffline || e.statusCode >= 500)
            l10n.unclearMerge,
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
        title: Text(l10n.mergeQuestion),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.reason != null) ...[Text(widget.reason!), gap],
            if (_ready) ...[
              // Zuerst, damit es auch bei großer Schrift ohne Blättern zu sehen ist.
              Text(
                l10n.cannotUndo,
                style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.error),
              ),
              gap,
              _product(l10n.stays, _target),
              gap,
              _product(l10n.goes, _source),
              gap,
              if (_source.unit != _target.unit) ...[
                MessageBox(l10n.differentUnits(
                    source: productTitle(_source),
                    sourceUnit: unitText(_source.unit),
                    target: productTitle(_target),
                    targetUnit: unitText(_target.unit))),
                gap,
              ],
              Text(_stockText),
              gap,
              if (_lostText case final text?) ...[Text(text), gap],
              Text(l10n.mergeRest),
              if (_single case final code?) ...[gap, ..._sizeQuestion(code)],
            ] else if (_busy)
              const Center(child: CircularProgressIndicator()),
            if (_error != null) ...[if (_ready) gap, MessageBox(_error!)],
          ],
        ),
        actions: [
          TextButton(
            onPressed: _busy && _ready ? null : () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          if (_ready)
            FilledButton(
              onPressed: _busy ? null : _merge,
              child: _busy ? const SmallSpinner() : Text(l10n.merge),
            ),
        ],
      ),
    );
  }

  List<Widget> _sizeQuestion(String code) => _size == null
      ? [
          Text(l10n.mergeSize(barcode: code, amount: l10n.pieces(n: 1))),
          const SizedBox(height: 8),
          PackageQuestion(
            enabled: !_busy,
            onAnswer: (size) => setState(() => _size = size),
            onOther: () async {
              final size = await askPackageSize(context,
                  current: null, note: l10n.remembersForBarcode(app: ApiConfig.productName));
              if (size != null && mounted) setState(() => _size = size);
            },
          ),
        ]
      : [
          Text(l10n.barcodeSizeAfter(barcode: code, size: sizeText(_size))),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _busy ? null : () => setState(() => _size = null),
              icon: const Icon(Icons.edit_outlined),
              label: Text(l10n.change),
            ),
          ),
        ];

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
                Text(p.active ? inStock(p.stock, p.unit) : l10n.removedWithStock(stock: inStock(p.stock, p.unit)),
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ],
      );

  /// Es gelten die Werte vom gebliebenen. Die des anderen sieht danach niemand mehr.
  String? get _lostText {
    final lost = [
      if (_source.minimumStock > 0) l10n.minimumIs(n: _source.minimumStock),
      if (_source.idealStock case final ideal?) l10n.idealIs(n: ideal),
    ];
    return switch (lost) {
      [] => null,
      [final one] => l10n.mergeLosesOne(what: one, product: productTitle(_source)),
      _ => l10n.mergeLosesBoth(minimum: lost.first, ideal: lost.last, product: productTitle(_source)),
    };
  }

  String get _stockText {
    final more = _source.stock, after = amountText(_target.stock + more, _target.unit);
    if (more == 0) return l10n.mergeStockSame;
    if (more < 0) return l10n.mergeStockLess(amount: amountText(-more, _source.unit), after: after);
    return l10n.mergeStockMore(n: more, amount: amountText(more, _source.unit), after: after);
  }
}
