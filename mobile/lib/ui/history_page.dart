import 'package:flutter/material.dart';

import '../models/brand.dart';
import '../models/product.dart';
import '../models/transaction.dart';
import '../services/product_service.dart';
import '../services/transaction_service.dart';
import 'inventory_list.dart' show SearchField;
import 'widgets/tab_loader.dart';

/// Wer wann was gebucht hat, neueste Buchung zuerst.
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});
  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  String _search = '';

  /// Marke und Einheit stehen nicht im Verlauf, sondern nur beim Produkt.
  static Future<(List<Transaction>, Map<int, Product>)> _load() async {
    final bookings = await TransactionService().getTransactions();
    final products = await ProductService().getAllProducts();
    return (bookings, {for (final p in products) p.id: p});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Änderungsverlauf')),
        body: Column(
          children: [
            SearchField(onChanged: (v) => setState(() => _search = v)),
            Expanded(
              child: TabLoader(active: true, load: _load, builder: (context, data, _) => _list(data.$1, data.$2)),
            ),
          ],
        ),
      );

  Widget _list(List<Transaction> all, Map<int, Product> products) {
    String title(Transaction t) => brandedName(t.productName, products[t.productId]?.manufacturer);
    final shown = all.where((t) => title(t).toLowerCase().contains(_search)).toList();
    final cut = all.length >= TransactionService.limit;
    if (shown.isEmpty && !cut) return EmptyHint(all.isEmpty ? 'Noch keine Buchungen.' : 'Kein Treffer.');
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: shown.length + (cut ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == shown.length) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Hier stehen nur die letzten ${TransactionService.limit} Buchungen.',
              textAlign: TextAlign.center,
            ),
          );
        }
        final t = shown[i];
        final day = _day(t.createdAt);
        final entry = _entry(t, title(t), products[t.productId]?.unit ?? '');
        if (i > 0 && day == _day(shown[i - 1].createdAt)) return entry;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(day, style: Theme.of(context).textTheme.titleSmall),
            ),
            entry,
          ],
        );
      },
    );
  }

  Widget _entry(Transaction t, String title, String unit) {
    final (icon, label) = switch (t.event) {
      'added' => (Icons.add_box_outlined, 'Eingelagert'),
      'consumed' => (Icons.restaurant, 'Verbraucht'),
      'corrected' => (Icons.edit_outlined, 'Korrigiert'),
      final other => (Icons.info_outline, other),
    };
    final reason = t.reason?.trim() ?? '';
    // „eingelagert“ und „verbraucht“ trägt das Backend selbst als Grund ein.
    final ownReason = reason.isNotEmpty && reason.toLowerCase() != label.toLowerCase();
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text([
        '$label von ${t.username}, ${_time(t.createdAt)}',
        if (t.expirationDate case final date?) 'MHD ${formatDate(date)}',
        if (ownReason) 'Grund: $reason',
      ].join('\n')),
      trailing: t.quantityDelta == 0
          ? null
          : Text('${t.quantityDelta > 0 ? '+' : '−'}${t.quantityDelta.abs()} $unit'),
    );
  }

  static String _day(DateTime d) => switch (daysUntil(d)) { 0 => 'Heute', -1 => 'Gestern', _ => formatDate(d) };

  static String _time(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}
