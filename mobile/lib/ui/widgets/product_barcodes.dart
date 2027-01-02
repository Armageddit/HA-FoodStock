import 'package:flutter/material.dart';

import '../../core/app_language.dart';
import '../../models/product.dart';
import '../../models/product_barcode.dart';
import '../../services/api_config.dart';
import '../../services/auth_service.dart';
import '../../services/foodstock_api_client.dart';
import '../../services/product_service.dart';
import '../../services/scan_service.dart';
import '../merge_products_page.dart';
import '../read_barcode_page.dart';
import 'barcode_size_dialog.dart';
import 'dialogs.dart';
import 'product_picker.dart' show productTitle;
import 'server_address.dart' show MessageBox;

/// „6 Stück pro Packung“
String sizeText(int? size) => l10n.perPackage(amount: l10n.pieces(n: size ?? 1));

/// Alle Barcodes eines Produkts, eingeklappt nur kurz zusammengefasst.
///
/// Was Administratoren an den weiteren ändern, gilt sofort und nicht erst mit
/// „Speichern“. Den Hauptbarcode bearbeitet die Seite selbst, in [main].
class ProductBarcodes extends StatefulWidget {
  final Product product;
  final List<Widget> main;

  /// false, solange die Seite mit etwas anderem beschäftigt ist.
  final bool enabled;
  final ValueChanged<bool> onBusy;
  final ValueChanged<Product> onChanged, onMerged;
  const ProductBarcodes(
      {super.key,
      required this.product,
      required this.main,
      required this.enabled,
      required this.onBusy,
      required this.onChanged,
      required this.onMerged});
  @override
  State<ProductBarcodes> createState() => _ProductBarcodesState();
}

class _ProductBarcodesState extends State<ProductBarcodes> {
  final _products = ProductService();
  bool _working = false;
  String? _error, _info;

  Product get _product => widget.product;
  List<ProductBarcode> get _extra => _product.extraBarcodes ?? const [];

  /// Gibt null zurück und zeigt den Grund, wenn [action] scheitert. [onConflict]
  /// kann ein 409 übernehmen, mit true ist es erledigt.
  Future<void> _run(Future<Product> Function() action, String done,
      {Future<bool> Function(FoodStockApiException)? onConflict}) async {
    setState(() {
      _working = true;
      _error = _info = null;
    });
    widget.onBusy(true);
    Product? changed;
    FoodStockApiException? failure;
    try {
      changed = await action();
    } on FoodStockApiException catch (e) {
      failure = e;
      // Jemand anders war schneller. Dann zeigen, was jetzt gilt.
      if (e.statusCode == 404) changed = await _reload();
    }
    if (!mounted) return;
    widget.onBusy(false);
    setState(() => _working = false);
    if (changed != null) widget.onChanged(changed);
    if (failure?.statusCode == 409 && onConflict != null && await onConflict(failure!)) return;
    if (!mounted) return;
    setState(() {
      _error = failure?.message;
      if (failure == null) _info = done;
    });
  }

  Future<Product?> _reload() async {
    try {
      return await _products.getProduct(_product.id);
    } on FoodStockApiException catch (_) {
      return null; // Der erste Fehler sagt schon genug.
    }
  }

  bool _opening = false;

  /// Zweimal getippt soll nur eine Seite öffnen, sonst liefen auch zwei Kameras.
  VoidCallback _once(Future<void> Function() action) => () async {
        if (_opening) return;
        _opening = true;
        await action();
        _opening = false;
      };

  Future<void> _add() async {
    final code = await Navigator.push(context, MaterialPageRoute<String>(builder: (_) => const ReadBarcodePage()));
    if (code == null || !mounted) return;
    setState(() => _error = _info = null);
    if (_product.barcodes.contains(code)) {
      setState(() => _info = l10n.barcodeAlreadyHere(barcode: code));
      return;
    }
    final size = await askBarcodeSize(context,
        title: l10n.addBarcode, text: l10n.addBarcodeHint(barcode: code));
    if (size == null || !mounted) return;
    await _run(
      () async {
        final changed = await _products.addBarcode(_product.id, code, size);
        // Ein Versuch ohne Antwort kann ihn schon mit einer anderen Größe eingetragen haben.
        return changed.sizeOf(code) == size ? changed : _products.setBarcodeSize(_product.id, code, size);
      },
      l10n.barcodeAdded(barcode: code, size: sizeText(size)),
      onConflict: (e) => _offerMerge(code, size, e),
    );
  }

  /// Der Barcode gehört zu einem anderen Produkt. Meist ist es dasselbe noch einmal.
  Future<bool> _offerMerge(String code, int size, FoodStockApiException conflict) async {
    final Product other;
    try {
      final found = (await ScanService().lookup(code)).product;
      if (found?.id == null || found!.id == _product.id) return false;
      other = await _products.getProduct(found.id!);
    } on FoodStockApiException catch (_) {
      return false;
    }
    if (!mounted) return true;
    final merged = await askToMerge(context,
        target: _product,
        source: other,
        reason: l10n.sameProduct(message: conflict.message));
    if (!mounted) return true;
    if (merged == null) return false;
    await _merged(merged, (code, size)); // Nach dieser Größe war gerade gefragt, sie gilt.
    return true;
  }

  Future<void> _merge() async {
    setState(() => _error = _info = null);
    final merged = await Navigator.push(
        context, MaterialPageRoute<MergedProducts>(builder: (_) => MergeProductsPage(target: _product)));
    if (merged != null && mounted) await _merged(merged, merged.size);
  }

  /// Zeigt, was jetzt hier enthalten ist, und setzt dann die genannte Packungsgröße.
  Future<void> _merged(MergedProducts merged, (String, int)? size) async {
    final product = merged.product;
    widget.onMerged(product);
    final done = l10n.mergedHere(product: productTitle(merged.gone), amount: amountText(product.stock, product.unit));
    setState(() => _info = done);
    final (code, count) = size ?? ('', 0);
    if (size == null || product.sizeOf(code) == count) return;
    await _run(() => _products.setBarcodeSize(product.id, code, count),
        '$done\n${l10n.barcodeSize(barcode: code, size: sizeText(count))}');
    if (!mounted || _error == null) return;
    setState(() {
      _info = done;
      _error = l10n.sizeNotSaved(n: count, error: _error!, barcode: code);
    });
  }

  Future<void> _resize(ProductBarcode extra) async {
    final size = await askPackageSize(context,
        current: extra.packageSize,
        note: l10n.remembersForOneBarcode(app: ApiConfig.productName, barcode: extra.barcode));
    if (size == null || size == extra.packageSize || !mounted) return;
    await _run(() => _products.setBarcodeSize(_product.id, extra.barcode, size),
        l10n.barcodeSize(barcode: extra.barcode, size: sizeText(size)));
  }

  Future<void> _remove(ProductBarcode extra) async {
    final sure = await confirm(
        context,
        l10n.removeBarcodeQuestion,
        l10n.removeBarcodeHint(barcode: extra.barcode),
        l10n.remove);
    if (!sure || !mounted) return;
    await _run(() => _products.removeBarcode(_product.id, extra.barcode), l10n.barcodeRemoved(barcode: extra.barcode));
  }

  String get _summary {
    final codes = _product.barcodes;
    if (codes.isEmpty) return l10n.noBarcodeYet;
    if (codes.length == 1) return '${codes.single}, ${sizeText(_product.sizeOf(codes.single))}';
    final sizes = {for (final code in codes) _product.sizeOf(code) ?? 1}.toList()..sort();
    return sizes.length == 1
        ? l10n.barcodesSame(n: codes.length, amount: l10n.pieces(n: sizes.single))
        : l10n.barcodesDifferent(
            n: codes.length, first: sizes.sublist(0, sizes.length - 1).join(', '), last: l10n.pieces(n: sizes.last));
  }

   @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final main = _product.barcode ?? '';
    return ValueListenableBuilder(
      valueListenable: AuthService.user,
      builder: (context, _, _) {
        final admin = AuthService.isAdmin, enabled = widget.enabled && !_working;
        return ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(top: 8, bottom: 8),
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          shape: const Border(),
          leading: const Icon(Icons.qr_code_2),
          title: Text(l10n.barcodes),
          subtitle: Text(_summary),
          children: [
            if (admin) ...widget.main else if (main.isNotEmpty) _row(main, _product.packageSize, l10n.mainBarcode),
            if (admin && _extra.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(l10n.furtherBarcodes, style: theme.textTheme.titleSmall),
            ],
            for (final extra in _extra)
              _row(extra.barcode, extra.packageSize, null, menu: admin ? _menu(extra, enabled) : null),
            if (!admin && _product.barcodes.isEmpty) Text(l10n.noBarcode),
            if (_working) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator()),
            if (_error != null) ...[const SizedBox(height: 12), MessageBox(_error!)],
            if (_info != null) ...[const SizedBox(height: 12), MessageBox(_info!, ok: true)],
            if (admin)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(
                  spacing: 8,
                  children: [
                    TextButton.icon(
                      onPressed: enabled ? _once(_add) : null,
                      icon: const Icon(Icons.add),
                      label: Text(l10n.addBarcode),
                    ),
                    TextButton.icon(
                      onPressed: enabled ? _once(_merge) : null,
                      icon: const Icon(Icons.merge),
                      label: Text(l10n.mergeWithOther),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _row(String code, int? size, String? label, {Widget? menu}) => ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(code),
        subtitle: Text([?label, sizeText(size)].join(', ')),
        trailing: menu,
      );

  Widget _menu(ProductBarcode extra, bool enabled) => PopupMenuButton<void>(
        enabled: enabled,
        tooltip: l10n.changeBarcode(barcode: extra.barcode),
        color: Theme.of(context).colorScheme.surfaceContainerHigh, // Sonst schwarz auf schwarz im Dunkelmodus.
        itemBuilder: (_) => [
          PopupMenuItem(onTap: () => _resize(extra), child: Text(l10n.changeSize)),
          PopupMenuItem(onTap: () => _remove(extra), child: Text(l10n.remove)),
        ],
      );
}
