import 'package:flutter/material.dart';

import '../core/app_language.dart';
import '../models/brand.dart';
import '../models/shopping_item.dart';
import '../services/foodstock_api_client.dart';
import '../services/offline_cache.dart';
import '../services/outbox.dart';
import '../services/shopping_service.dart';
import 'widgets/tab_loader.dart';
import 'widgets/waiting_bookings.dart';

/// Einkaufsliste. Bedarf und Mengen berechnet das Backend, abhaken geht auch ohne Verbindung.
class ShoppingListPage extends StatefulWidget {
  const ShoppingListPage({super.key});
  @override
  State<ShoppingListPage> createState() => _ShoppingListPageState();
}

class _ShoppingListPageState extends State<ShoppingListPage> {
  final _outbox = Outbox();

  /// Geänderte Haken über dem geladenen Stand [_items]. Ein gesendeter bleibt hier stehen, bis
  /// die Liste neu geladen ist, sonst spränge er kurz zurück.
  final _changed = <int, String>{};
  List<ShoppingItem>? _items;

  Future<void> _toggle(ShoppingItem item, bool done, Future<void> Function() reload) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await _outbox.mark(item, done ? 'on_list' : 'purchased');
      if (result == BookingResult.sent && mounted) await reload();
    } on FoodStockApiException catch (e) {
      if (mounted) setState(() => _changed.remove(item.productId));
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(l10n.shoppingList)),
        body: Column(
          children: [
            const WaitingBookings(),
            Expanded(
              child: TabLoader(
                active: true,
                load: ShoppingService().getItems,
                offline: OfflineCache.readShopping,
                reloadOn: _outbox.changed,
                builder: (context, items, reload) => ListenableBuilder(
                  listenable: _outbox,
                  builder: (context, _) => _list(items, reload),
                ),
              ),
            ),
          ],
        ),
      );

  Widget _list(List<ShoppingItem> items, Future<void> Function() reload) {
    if (!identical(items, _items)) {
      _items = items;
      _changed.clear();
    }
    final marks = _outbox.marks, waiting = _outbox.waiting.where((b) => b.isMark).toSet();
    for (final b in waiting.where((b) => b.rejected)) {
      _changed.remove(b.productId);
    }
    _changed.addAll({for (final b in marks.values) b.productId!: b.listStatus!});
    if (items.isEmpty) return EmptyHint(l10n.shoppingEmpty);
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final item = items[i], done = ShoppingItem.isDone(_changed[item.productId] ?? item.status);
        return CheckboxListTile(
          value: done,
          onChanged: (_) => _toggle(item, done, reload),
          title: Text(
            brandedName(item.name, item.manufacturer),
            style: done ? const TextStyle(decoration: TextDecoration.lineThrough) : null,
          ),
          subtitle: Text([
            amountText(item.quantity, item.unit),
            if (waiting.contains(marks[item.productId])) l10n.stillWaiting,
          ].join(', ')),
        );
      },
    );
  }
}
