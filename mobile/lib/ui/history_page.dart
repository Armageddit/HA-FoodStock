import 'package:flutter/material.dart';

import '../core/app_language.dart';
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
        appBar: AppBar(title: Text(l10n.history)),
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
      l10n.undoTakeOut,
      stock == null
          ? l10n.undoTakeOutBy(title: title, amount: amountText(quantity, unit))
          : l10n.undoTakeOutTo(title: title, before: stock, amount: amountText(stock + quantity, unit)),
      l10n.putBack,
      otherwise: l10n.leaveIt,
    );
    if (!sure || !mounted) return;
    setState(() => _undoing = lines.last);
    String message;
    try {
      message = l10n.putBackDone(title: title, amount: amountText(await TransactionService().undo(lines.last), unit));
    } on FoodStockApiException catch (e) {
      message = e.isOffline || e.statusCode >= 500 && e.statusCode != 503
          ? l10n.unclearBooking(message: e.message)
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
    if (shown.isEmpty && !cut) return EmptyHint(all.isEmpty ? l10n.noEntries : l10n.noMatch);
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: shown.length + (cut ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == shown.length) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              l10n.lastEntries(n: TransactionService.limit),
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
                  label: Text(l10n.undo),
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
      'added' => (Icons.add_box_outlined, l10n.stored),
      'consumed' => (Icons.restaurant, l10n.used),
      'corrected' => (Icons.edit_outlined, l10n.corrected),
      // Der Grund nennt das andere Produkt: „Zusammengeführt mit …“.
      'merged' => (Icons.merge, reason.isEmpty ? l10n.merged : _reasonText(reason)),
      final other => (Icons.info_outline, other),
    };
    // „eingelagert“ und „verbraucht“ trägt das Backend selbst als Grund ein.
    final why = _reasonText(reason);
    final ownReason = why.isNotEmpty && why.toLowerCase() != label.toLowerCase();
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text([
        l10n.bookedBy(what: label, who: t.username, time: _time(t.createdAt)),
        if (t.expirationDate case final date?) l10n.bestBeforeOn(date: formatDate(date)),
        if (ownReason) l10n.reasonIs(reason: why),
        if (t.undone == true) l10n.undone,
      ].join('\n')),
      trailing: t.quantityDelta == 0
          ? null
          : Text('${t.quantityDelta > 0 ? '+' : '−'}${amountText(t.quantityDelta.abs(), unit)}'),
    );
  }

  /// Feste Gründe schreiben Server und App immer deutsch in den Verlauf. Alles andere hat jemand
  /// eingetippt und bleibt, wie es ist.
  static String _reasonText(String reason) {
    final other = RegExp(r'^Zusammengeführt mit „(.*)“$').firstMatch(reason)?[1];
    if (other != null) return l10n.mergedWith(product: other);
    const settled = ', Fehlmenge ausgeglichen'; // hängt der Server an einen eingetippten Grund an
    if (reason.endsWith(settled)) {
      return l10n.settledToo(reason: _reasonText(reason.substring(0, reason.length - settled.length)));
    }
    return switch (reason) {
      'eingelagert' => l10n.stored,
      'verbraucht' => l10n.used,
      'geöffnet' => l10n.openedReason,
      'Auslagerung rückgängig gemacht' => l10n.takeOutUndone,
      'Fehlmenge beim Einlagern ausgebucht' => l10n.missingWrittenOff,
      'schon vor dem Einlagern entnommen' => l10n.takenBeforeStoring,
      'Fehlmenge mit der neuen Packung verrechnet' => l10n.settledWithNew,
      'schon vor dem Zusammenführen entnommen' => l10n.takenBeforeMerging,
      'Fehlmenge beim Zusammenführen verrechnet' => l10n.settledByMerging,
      'danach schon entnommen' => l10n.takenAfterwards,
      // Die Knöpfe beim Korrigieren
      'Nachgezählt' => l10n.reasonCounted,
      'Weggeworfen' => l10n.reasonThrownAway,
      'Verschenkt' => l10n.reasonGivenAway,
      'Fehlmenge mit der zurückgelegten Packung verrechnet' => l10n.settledWithPutBack,
      _ => reason,
    };
  }

  static String _day(DateTime d) => switch (daysUntil(d)) { 0 => l10n.today, -1 => l10n.yesterday, _ => formatDate(d) };

  static String _time(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}
