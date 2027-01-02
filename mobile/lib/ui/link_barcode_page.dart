import 'package:flutter/material.dart';

import '../core/app_language.dart';
import '../models/product.dart';
import '../services/foodstock_api_client.dart';
import '../services/product_service.dart';
import 'widgets/barcode_size_dialog.dart';
import 'widgets/dialogs.dart';
import 'widgets/product_barcodes.dart' show sizeText;
import 'widgets/product_picker.dart';
import 'widgets/server_address.dart' show MessageBox;

/// Ordnet [barcode] einem vorhandenen Produkt zu, zum Beispiel den vom Sechserpack
/// der einzelnen Flasche. Gibt die Stück in dieser Packung zurück, null wenn nicht.
class LinkBarcodePage extends StatefulWidget {
  final String barcode;

  /// Die Packungsgröße, falls sie schon gewählt ist. Dann wird nicht noch einmal gefragt.
  final int? size;

  /// Was Open Food Facts dazu nennt.
  final int? suggestion;
  const LinkBarcodePage({super.key, required this.barcode, this.size, this.suggestion});
  @override
  State<LinkBarcodePage> createState() => _LinkBarcodePageState();
}

class _LinkBarcodePageState extends State<LinkBarcodePage> {
  bool _busy = false;
  String? _error;

  Future<void> _pick(Product product) async {
    final title = l10n.assignBarcode;
    final name = productTitle(product);
    var size = widget.size;
    if (size == null) {
      size = await askBarcodeSize(context,
          title: title,
          text: l10n.assignBarcodeTo(barcode: widget.barcode, product: name),
          suggestion: widget.suggestion);
    } else if (!await confirm(context, l10n.assignBarcodeQuestion,
        l10n.assignBarcodeToSize(barcode: widget.barcode, product: name, size: sizeText(size)), l10n.assign)) {
      return;
    }
    if (size == null || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final linked = await ProductService().addBarcode(product.id, widget.barcode, size);
      if (mounted) closeWith(context, linked.sizeOf(widget.barcode) ?? size);
    } on FoodStockApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_busy,
        child: Scaffold(
          appBar: AppBar(title: Text(l10n.chooseProduct)),
          body: SafeArea(
            top: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_busy) const LinearProgressIndicator(),
                if (_error != null)
                  Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: MessageBox(_error!)),
                Expanded(child: ProductPicker(onPicked: _pick)),
              ],
            ),
          ),
        ),
      );
}
