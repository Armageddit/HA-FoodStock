import 'package:flutter/material.dart';

import '../services/product_service.dart';
import 'inventory_list.dart' show SearchField;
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
              builder: (context, all, _) {
                final products = all
                    .where((p) => '${p.name} ${p.manufacturer ?? ''} ${p.barcode ?? ''}'.toLowerCase().contains(_search))
                    .toList();
                if (products.isEmpty) return EmptyHint(all.isEmpty ? 'Noch keine Produkte.' : 'Kein Treffer.');
                return ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: products.length,
                  itemBuilder: (context, i) {
                    final p = products[i];
                    final details = [p.manufacturer, p.barcode].whereType<String>().join(', ');
                    return ListTile(
                      title: Text(p.name),
                      subtitle: details.isEmpty ? null : Text(details),
                      trailing: Text('${p.stock} ${p.unit}'),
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
