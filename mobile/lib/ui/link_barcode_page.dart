import 'package:flutter/material.dart';

import '../models/product.dart';
import '../services/foodstock_api_client.dart';
import '../services/product_service.dart';
import 'widgets/dialogs.dart';
import 'widgets/product_picker.dart';
import 'widgets/server_address.dart' show MessageBox;

/// Ordnet [barcode] einem vorhandenen Produkt zu, zum Beispiel den vom Sechserpack
/// der einzelnen Flasche. Gibt die Stück in dieser Packung zurück, null wenn nicht.
class LinkBarcodePage extends StatefulWidget {
  final String barcode;

  /// Die Packungsgröße, falls sie schon gewählt ist.
  final int? size;
  const LinkBarcodePage({super.key, required this.barcode, this.size});
  @override
  State<LinkBarcodePage> createState() => _LinkBarcodePageState();
}

class _LinkBarcodePageState extends State<LinkBarcodePage> {
  bool _busy = false;
  String? _error;

  Future<void> _pick(Product product) async {
    final size = await askPackageSize(context,
        current: widget.size,
        note: 'Der Barcode ${widget.barcode} gehört dann zu „${productTitle(product)}“. '
            'FoodStock merkt sich die Zahl für diesen Barcode.');
    if (size == null || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final linked = await ProductService().addBarcode(product.id, widget.barcode, size);
      if (mounted) Navigator.pop(context, linked.sizeOf(widget.barcode) ?? size);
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
          appBar: AppBar(title: const Text('Produkt auswählen')),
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
