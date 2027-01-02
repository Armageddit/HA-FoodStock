import 'package:flutter/material.dart';

import '../models/brand.dart';
import '../models/product.dart';
import '../services/auth_service.dart';
import '../services/new_product_images.dart';
import '../services/outbox.dart';
import '../services/product_service.dart';
import 'inventory_list.dart' show SearchField;
import 'product_page.dart';
import 'removed_products_page.dart';
import 'widgets/admin_only.dart';
import 'widgets/product_image.dart';
import 'widgets/tab_loader.dart';

/// Alle bekannten Produkte, auch solche ohne Bestand.
class ProductListPage extends StatefulWidget {
  const ProductListPage({super.key});
  @override
  State<ProductListPage> createState() => _ProductListPageState();
}

class _ProductListPageState extends State<ProductListPage> {
  String _search = '';

  final _changes = Listenable.merge([Outbox().changed, ImageQueue().changed]);

  /// Zählt hoch, wenn entfernte Produkte zurückgekommen sein können. Die Liste lädt dann neu.
  int _version = 0;

  static String _title(Product p) => brandedName(p.name, p.manufacturer);

  Future<void> _edit(Product product, Future<void> Function() reload) async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ProductPage(product: product)));
    await reload(); // Auch ohne „Speichern“ kann der Bestand korrigiert sein.
  }

  Future<void> _showRemoved() async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const RemovedProductsPage()));
    if (mounted) setState(() => _version++);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Produkte'),
        actions: [
          AdminOnly(
            child: PopupMenuButton<void>(
              // Sonst schwarz auf schwarz im Dunkelmodus.
              color: Theme.of(context).colorScheme.surfaceContainerHigh,
              itemBuilder: (_) => [
                PopupMenuItem(onTap: _showRemoved, child: const Text('Entfernte Produkte')),
              ],
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          SearchField(onChanged: (v) => setState(() => _search = v)),
          Expanded(
            child: TabLoader(
              key: ValueKey(_version),
              active: true,
              load: ProductService().getProducts,
              reloadOn: _changes,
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
                    final surplus = AuthService.isAdmin ? p.surplus ?? 0 : 0;
                    final details = [
                      if (p.barcode case final code? when code.isNotEmpty) code,
                      if (surplus > 0) 'Unter „Bestand“ stehen $surplus ${p.unit} zu viel. Bitte korrigieren.',
                    ];
                    return ListTile(
                      leading: ProductImage(p.id, p.imageVersion),
                      title: Text(_title(p)),
                      subtitle: details.isEmpty ? null : Text(details.join('\n')),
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
