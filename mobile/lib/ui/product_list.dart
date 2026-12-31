import 'package:flutter/material.dart';

import '../models/brand.dart';
import '../models/product.dart';
import '../services/product_service.dart';
import 'inventory_list.dart' show SearchField;
import 'product_page.dart';
import 'widgets/tab_loader.dart';

/// Alle bekannten Produkte, auch solche ohne Bestand.
class ProductListPage extends StatefulWidget {
  final bool active;
  const ProductListPage({super.key, required this.active});
  @override
  State<ProductListPage> createState() => _ProductListPageState();
}

class _ProductListPageState extends State<ProductListPage> {
  String _search = '';

  static String _title(Product p) => brandedName(p.name, p.manufacturer);

  Future<void> _edit(Product product, Future<void> Function() reload) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => ProductPage(product: product)),
    );
    if (saved == true) await reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Produkte')),
      body: Column(
        children: [
          SearchField(onChanged: (v) => setState(() => _search = v)),
          Expanded(
            child: TabLoader(
              active: widget.active,
              load: ProductService().getProducts,
              builder: (context, all, reload) {
                final products = all
                    .where((p) => '${p.name} ${p.manufacturer ?? ''} ${p.barcode ?? ''}'.toLowerCase().contains(_search))
                    .toList()
                  ..sort((a, b) => _title(a).toLowerCase().compareTo(_title(b).toLowerCase()));
                if (products.isEmpty) return EmptyHint(all.isEmpty ? 'Noch keine Produkte.' : 'Kein Treffer.');
                return ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: products.length,
                  itemBuilder: (context, i) {
                    final p = products[i];
                    final barcode = p.barcode ?? '';
                    return ListTile(
                      title: Text(_title(p)),
                      subtitle: barcode.isEmpty ? null : Text(barcode),
                      trailing: Text('${p.stock} ${p.unit}'),
                      onTap: () => _edit(p, reload),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
