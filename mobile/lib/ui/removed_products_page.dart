import 'package:flutter/material.dart';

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
      message = '${brandedName(p.name, p.manufacturer)} ist wieder da';
      await reload();
    } on FoodStockApiException catch (e) {
      message = e.message;
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Entfernte Produkte')),
        body: TabLoader(
          active: true,
          load: _load,
          builder: (context, products, reload) => products.isEmpty
              ? const EmptyHint('Keine entfernten Produkte.')
              : ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: products.length,
                  itemBuilder: (context, i) {
                    final p = products[i];
                    return ListTile(
                      title: Text(brandedName(p.name, p.manufacturer)),
                      subtitle: Text('${p.stock} ${p.unit} im Bestand'),
                      trailing: TextButton(
                        onPressed: () => _restore(context, p, reload),
                        child: const Text('Zurückholen'),
                      ),
                    );
                  },
                ),
        ),
      );
}
