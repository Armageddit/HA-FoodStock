import 'package:flutter/material.dart';

import '../core/app_language.dart';
import '../models/product.dart';
import '../services/auth_service.dart';
import '../services/new_product_images.dart';
import '../services/outbox.dart';
import '../services/product_service.dart';
import 'inventory_list.dart' show SearchField;
import 'product_page.dart';
import 'removed_products_page.dart';
import 'widgets/admin_only.dart';
import 'widgets/product_picker.dart';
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
        title: Text(l10n.products),
        actions: [
          AdminOnly(
            child: PopupMenuButton<void>(
              // Sonst schwarz auf schwarz im Dunkelmodus.
              color: Theme.of(context).colorScheme.surfaceContainerHigh,
              itemBuilder: (_) => [
                PopupMenuItem(onTap: _showRemoved, child: Text(l10n.removedProducts)),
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
                final products = findProducts(all, _search);
                if (products.isEmpty) return EmptyHint(all.isEmpty ? l10n.noProducts : l10n.noMatch);
                return ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: products.length,
                  itemBuilder: (context, i) {
                    final p = products[i];
                    final surplus = AuthService.isAdmin ? p.surplus ?? 0 : 0;
                    return ProductTile(
                      p,
                      note: surplus > 0 ? l10n.tooMuchListed(amount: amountText(surplus, p.unit)) : null,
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
