import 'package:flutter/material.dart';

import '../models/brand.dart';
import '../models/product.dart';
import '../models/transaction.dart';
import '../services/foodstock_api_client.dart';
import '../services/product_service.dart';
import '../services/transaction_service.dart';
import 'inventory_list.dart' show SearchField;
import 'widgets/dialogs.dart';
import 'widgets/server_address.dart' show SmallSpinner;
import 'widgets/tab_loader.dart';

/// Wer wann was gebucht hat, neueste Buchung zuerst.
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});
  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  String _search = '';
  Transaction? _undoing;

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
              child: TabLoader(active: true, load: _load, builder: (context, data, reload) => _list(data.$1, data.$2, reload)),
            ),
          ],
        ),
      );

  /// [lines] sind alle Zeilen einer Auslagerung. Hat inzwischen jemand den Bestand
  /// korrigiert, zeigt die Rückfrage, dass es danach zu viel wäre.
  Future<void> _undo(List<Transaction> lines, String title, Product? product, Future<void> Function() reload) async {
    final quantity = lines.fold(0, (sum, t) => sum - t.quantityDelta);
    final unit = product?.unit ?? '', stock = product?.stock;
    final sure = await confirm(
      context,
      'Auslagerung rückgängig machen?',
      '$title: Der Bestand steigt ${stock == null ? 'um $quantity' : 'von $stock auf ${stock + quantity}'} $unit. '
          'MHD und Lagerort bleiben, wie sie waren.',
      'Zurücklegen',
    );
    if (!sure || !mounted) return;
    setState(() => _undoing = lines.last);
    String message;
    try {
      message = '$title zurückgelegt. Bestand: ${await TransactionService().undo(lines.last)} $unit';
    } on FoodStockApiException catch (e) {
      message = e.isOffline || e.statusCode >= 500 && e.statusCode != 503
          ? '${e.message} Ob es angekommen ist, ist offen. Ein zweiter Versuch bucht nicht doppelt.'
          : e.message;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
    await reload();
    if (mounted) setState(() => _undoing = null);
  }

  Widget _list(List<Transaction> all, Map<int, Product> products, Future<void> Function() reload) {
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
        var entry = _entry(t, title(t), products[t.productId]?.unit ?? '');
        // Nur unter der letzten Zeile eines Vorgangs, denn er geht nur als Ganzes
        // zurück. Am Ende des Verlaufs können Zeilen davon fehlen.
        final last = i + 1 == shown.length || !shown[i + 1].sameBooking(t);
        if (t.undone == false && t.event != 'merged' && last && !(cut && all.last.sameBooking(t))) {
          entry = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              entry,
              Padding(
                padding: const EdgeInsets.only(left: 44),
                child: TextButton.icon(
                  onPressed: _undoing != null
                      ? null
                      : () => _undo(all.where(t.sameBooking).toList(), title(t), products[t.productId], reload),
                  icon: _undoing?.id == t.id ? const SmallSpinner() : const Icon(Icons.undo),
                  label: const Text('Rückgängig'),
                ),
              ),
            ],
          );
        }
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
    final reason = t.reason?.trim() ?? '';
    final (icon, label) = switch (t.event) {
      'added' => (Icons.add_box_outlined, 'Eingelagert'),
      'consumed' => (Icons.restaurant, 'Verbraucht'),
      'corrected' => (Icons.edit_outlined, 'Korrigiert'),
      // Der Grund nennt das andere Produkt: „Zusammengeführt mit …“.
      'merged' => (Icons.merge, reason.isEmpty ? 'Zusammengeführt' : reason),
      final other => (Icons.info_outline, other),
    };
    // „eingelagert“ und „verbraucht“ trägt das Backend selbst als Grund ein.
    final ownReason = reason.isNotEmpty && reason.toLowerCase() != label.toLowerCase();
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text([
        '$label von ${t.username}, ${_time(t.createdAt)}',
        if (t.expirationDate case final date?) 'MHD ${formatDate(date)}',
        if (ownReason) 'Grund: $reason',
        if (t.undone == true) 'Rückgängig gemacht',
      ].join('\n')),
      trailing: t.quantityDelta == 0
          ? null
          : Text('${t.quantityDelta > 0 ? '+' : '−'}${t.quantityDelta.abs()} $unit'),
    );
  }

  static String _day(DateTime d) => switch (daysUntil(d)) { 0 => 'Heute', -1 => 'Gestern', _ => formatDate(d) };

  static String _time(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}
