import 'package:flutter/material.dart';

import '../../core/app_language.dart';
import '../../models/brand.dart';
import '../../models/product.dart';
import '../../services/product_service.dart';
import '../inventory_list.dart' show SearchField;
import 'product_image.dart';
import 'tab_loader.dart';

String productTitle(Product p) => brandedName(p.name, p.manufacturer);

/// Sucht in Name, Marke und allen Barcodes und sortiert nach dem Anzeigenamen.
List<Product> findProducts(List<Product> all, String search) => all
    .where((p) => [p.name, ?p.manufacturer, ...p.barcodes].join(' ').toLowerCase().contains(search))
    .toList()
  ..sort((a, b) => productTitle(a).toLowerCase().compareTo(productTitle(b).toLowerCase()));

/// Ein Produkt in einer Liste, mit Bild, Barcode und Bestand.
class ProductTile extends StatelessWidget {
  final Product product;
  final String? note; // weitere Zeile
  final VoidCallback? onTap;
  const ProductTile(this.product, {super.key, this.note, this.onTap});

  @override
  Widget build(BuildContext context) {
    final codes = product.barcodes, more = codes.length - 1;
    final stock = amountText(product.stock, product.unit);
    // Bei großer Schrift bliebe daneben kaum Platz für den Namen.
    final below = MediaQuery.textScalerOf(context).scale(10) > 14;
    final details = [
      if (below) stock,
      if (codes.isNotEmpty) more > 0 ? l10n.barcodeAndMore(barcode: codes.first, n: more) : codes.first,
      ?note,
    ];
    return ListTile(
      leading: ProductImage(product.id, product.imageVersion),
      title: Text(productTitle(product)),
      subtitle: details.isEmpty ? null : Text(details.join('\n')),
      trailing: below ? null : Text(stock),
      onTap: onTap,
    );
  }
}

/// Auswahl aus der Produktliste mit Suche, füllt den Platz, den sie bekommt.
class ProductPicker extends StatefulWidget {
  /// Dieses Produkt steht nicht zur Wahl.
  final int? except;

  /// Bis das fertig ist, lässt sich nichts anderes antippen.
  final Future<void> Function(Product) onPicked;
  const ProductPicker({super.key, this.except, required this.onPicked});
  @override
  State<ProductPicker> createState() => _ProductPickerState();
}

class _ProductPickerState extends State<ProductPicker> {
  String _search = '';
  bool _picking = false;

  Future<void> _pick(Product product) async {
    if (_picking) return; // Zweimal getippt.
    _picking = true;
    FocusScope.of(context).unfocus();
    await widget.onPicked(product);
    _picking = false;
  }

  @override
  Widget build(BuildContext context) => Column(
        children: [
          SearchField(onChanged: (v) => setState(() => _search = v)),
          Expanded(
            child: TabLoader(
              active: true,
              load: ProductService().getProducts,
              builder: (context, all, _) {
                final others = all.where((p) => p.id != widget.except).toList();
                final products = findProducts(others, _search);
                if (products.isEmpty) return EmptyHint(others.isEmpty ? l10n.noProducts : l10n.noMatch);
                return ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: products.length,
                  itemBuilder: (_, i) => ProductTile(products[i], onTap: () => _pick(products[i])),
                );
              },
            ),
          ),
        ],
      );
}
