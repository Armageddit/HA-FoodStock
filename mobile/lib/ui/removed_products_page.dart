import 'package:flutter/material.dart';

import '../core/app_language.dart';
import '../models/brand.dart';
import '../models/product.dart';
import '../services/foodstock_api_client.dart';
import '../services/product_service.dart';
import 'widgets/tab_loader.dart';

/// Entfernte Produkte. Sie sind nur ausgeblendet und lassen sich zurückholen.
class RemovedProductsPage extends StatelessWidget {
  const RemovedProductsPage({super.key});

  static Future<List<Product>> _load() async =>
      (await ProductService().getAllProducts()).where((p) => !p.active).toList();

  Future<void> _restore(BuildContext context, Product p, Future<void> Function() reload) async {
    final messenger = ScaffoldMessenger.of(context);
    String message;
    try {
      await ProductService().restore(p.id, p.name);
      message = l10n.isBackShort(name: brandedName(p.name, p.manufacturer));
      await reload();
    } on FoodStockApiException catch (e) {
      message = e.message;
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(l10n.removedProducts)),
        body: TabLoader(
          active: true,
          load: _load,
          builder: (context, products, reload) => products.isEmpty
              ? EmptyHint(l10n.noRemovedProducts)
              : ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: products.length,
                  itemBuilder: (context, i) {
                    final p = products[i];
                    return ListTile(
                      title: Text(brandedName(p.name, p.manufacturer)),
                      subtitle: Text(inStock(p.stock, p.unit)),
                      trailing: TextButton(
                        onPressed: () => _restore(context, p, reload),
                        child: Text(l10n.restore),
                      ),
                    );
                  },
                ),
        ),
      );
}
