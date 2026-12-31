import 'package:flutter/material.dart';

import '../models/brand.dart';
import '../models/shopping_item.dart';
import '../services/foodstock_api_client.dart';
import '../services/shopping_service.dart';
import 'widgets/tab_loader.dart';

/// Einkaufsliste. Bedarf und Mengen berechnet das Backend.
class ShoppingListPage extends StatelessWidget {
  final bool active;
  const ShoppingListPage({super.key, required this.active});

  Future<void> _toggle(BuildContext context, ShoppingItem item, Future<void> Function() reload) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ShoppingService().setStatus(item.productId, _done(item) ? 'on_list' : 'purchased');
      await reload();
    } on FoodStockApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  static bool _done(ShoppingItem i) => i.status == 'purchased' || i.status == 'stocked';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Einkaufsliste')),
      body: TabLoader(
        active: active,
        load: ShoppingService().getItems,
        builder: (context, items, reload) => items.isEmpty
            ? const EmptyHint('Nichts einzukaufen. Produkte erscheinen hier, sobald ihr Sollbestand unterschritten ist. '
                'Den Sollbestand stellst du unter „Produkte“ ein.')
            : ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: items.length,
                itemBuilder: (context, i) => CheckboxListTile(
                  value: _done(items[i]),
                  onChanged: (_) => _toggle(context, items[i], reload),
                  title: Text(
                    brandedName(items[i].name, items[i].manufacturer),
                    style: _done(items[i]) ? const TextStyle(decoration: TextDecoration.lineThrough) : null,
                  ),
                  subtitle: Text('${items[i].quantity} ${items[i].unit}'),
                ),
              ),
      ),
    );
  }
}
