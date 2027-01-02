import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_language.dart';
import '../../models/inventory_entry.dart';
import '../../models/package_size.dart';
import '../../services/api_config.dart';
import 'tab_loader.dart' show expiryText, formatDate;

/// Schließt die Seite oder den Dialog von [context] und gibt [result] zurück. Nach „Zurück“
/// ist sie noch kurz zu sehen, dann träfe `pop` schon die Seite darunter.
void closeWith<T>(BuildContext context, T result) {
  if (ModalRoute.of(context)?.isCurrent ?? false) Navigator.pop(context, result);
}

/// Rückfrage vor einer Aktion. [action] beschriftet den Knopf, der sie auslöst, [otherwise] den anderen.
Future<bool> confirm(BuildContext context, String title, String text, String action, {String? otherwise}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(otherwise ?? l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(action)),
        ],
      ),
    ) ??
    false;

/// „Zurück“ bei Eingaben, die noch nicht gespeichert sind.
Future<bool> confirmLeaving(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.discardChanges),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.keepEditing)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.discard)),
        ],
      ),
    ) ??
    false;

/// Steht vor allem, was ein Passwort an [url] schickt. Warnt, wenn es lesbar
/// durchs Internet ginge. Verboten wird es nicht, [action] beschriftet den Knopf dafür.
Future<bool> acceptsConnection(BuildContext context, String url, String action,
        {String? otherwise}) async =>
    !ApiConfig.isUnprotected(url) ||
    (await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            icon: Icon(Icons.no_encryption_outlined, color: Theme.of(context).colorScheme.error),
            title: Text(l10n.notProtected),
            content: Text(
              l10n.notProtectedText(address: ApiConfig.normalize(url)),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, true), child: Text(action)),
              FilledButton(onPressed: () => Navigator.pop(context), child: Text(otherwise ?? l10n.cancel)),
            ],
          ),
        ) ??
        false);

/// Fragt einen kurzen Text ab. Gibt null zurück, wenn abgebrochen wurde.
Future<String?> askForName(BuildContext context, {required String title, String initial = ''}) =>
    showDialog<String>(context: context, builder: (_) => _NameDialog(title: title, initial: initial));

class _NameDialog extends StatefulWidget {
  final String title, initial;
  const _NameDialog({required this.title, required this.initial});
  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _text.text.trim();
    if (value.isNotEmpty) Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: TextField(
          controller: _text,
          autofocus: true,
          maxLength: 120,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(labelText: l10n.name, border: const OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
          FilledButton(onPressed: _submit, child: Text(l10n.save)),
        ],
      );
}

/// Antwort von [askForPackage]: keine bestimmte, sondern die zuerst ablaufende.
const firstToExpire = 0;

/// Fragt, aus welcher Packung entnommen wird. Gibt ihre Nummer zurück,
/// [firstToExpire] oder null, wenn abgebrochen wurde.
Future<int?> askForPackage(BuildContext context, List<InventoryEntry> entries, Map<int, String> places,
        {int? current}) =>
    showDialog<int>(
      context: context,
      builder: (context) {
        Widget option(int id, String title, String subtitle, {bool enabled = true}) {
          final selected = id == (current ?? firstToExpire);
          return ListTile(
            enabled: enabled,
            selected: enabled && selected,
            leading: Icon(enabled && selected ? Icons.radio_button_checked : Icons.radio_button_unchecked),
            title: Text(title),
            subtitle: Text(subtitle),
            onTap: () => Navigator.pop(context, id),
          );
        }

        return SimpleDialog(
          title: Text(l10n.whichPackage),
          children: [
            option(firstToExpire, l10n.firstToExpire, l10n.standard),
            for (final e in entries)
              option(
                e.id,
                expiryText(e.expirationDate),
                [
                  ?places[e.storageLocationId],
                  amountText(e.quantity, e.unit),
                  if (!e.isStored) l10n.waitingForServer,
                ].join(', '),
                enabled: e.isStored,
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
              ),
            ),
          ],
        );
      },
    );

/// „Wie viele Stück sind in einer Packung?“ [current] ist null, solange noch nichts
/// gewählt ist, [note] sagt, wofür die Zahl gilt. Gibt null zurück, wenn abgebrochen wurde.
Future<int?> askPackageSize(BuildContext context, {required int? current, String? note}) => showDialog<int>(
    context: context,
    builder: (_) => _PackageSizeDialog(current, note ?? l10n.remembersForProduct(app: ApiConfig.productName)));

class _PackageSizeDialog extends StatefulWidget {
  final int? current;
  final String note;
  const _PackageSizeDialog(this.current, this.note);
  @override
  State<_PackageSizeDialog> createState() => _PackageSizeDialogState();
}

class _PackageSizeDialogState extends State<_PackageSizeDialog> {
  static const _common = [1, 4, 6, 8, 10, 12, 18, 24, 30];
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final number = int.tryParse(_text.text);
    final valid = number != null && number >= 1 && number <= maxQuantity;
    return AlertDialog(
      scrollable: true, // Mit Tastatur und großer Schrift bleibt wenig Platz.
      title: Text(l10n.howManyInPackage),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.note),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final size in _common)
                ChoiceChip(
                  label: Text('$size'),
                  selected: size == widget.current,
                  onSelected: (_) => Navigator.pop(context, size),
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _text,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => valid ? Navigator.pop(context, number) : null,
            decoration: InputDecoration(
              labelText: l10n.otherNumber,
              helperText: l10n.upTo(min: 1, max: maxQuantity),
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
        FilledButton(onPressed: valid ? () => Navigator.pop(context, number) : null, child: Text(l10n.ok)),
      ],
    );
  }
}

/// Vor dem Einlagern bei einem Bestand im Minus: Gehört das schon Entnommene zu
/// den [quantity] Stück? Gibt null zurück, wenn abgebrochen wurde.
Future<bool?> askAlreadyTaken(BuildContext context, {required int missing, required int quantity}) {
  final left = quantity - missing;
  return showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.alreadyTakenQuestion),
      content: Text(
        [
          quantity == 1
              ? l10n.takenFromThis(n: missing, amount: l10n.pieces(n: missing))
              : l10n.takenFromThese(n: missing, amount: l10n.pieces(n: missing), quantity: quantity),
          if (left < 0) l10n.takenMore(amount: l10n.pieces(n: -left)),
        ].join('\n\n'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
        FilledButton.tonal(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.noThereAre(n: quantity)),
        ),
        FilledButton.tonal(
          onPressed: () => Navigator.pop(context, true),
          child: Text(switch (left) {
            <= 0 => l10n.yesNothingLeft,
            _ => l10n.yesLeft(n: left),
          }),
        ),
      ],
    ),
  );
}

/// „Wie lange ist das Produkt nach dem Öffnen haltbar?“ Gibt das neue MHD
/// zurück. Es darf nicht nach dem aufgedruckten [original] liegen.
Future<DateTime?> askOpenedUntil(BuildContext context, {DateTime? original}) =>
    showDialog<DateTime>(context: context, builder: (_) => _OpenedDialog(original: original));

class _OpenedDialog extends StatefulWidget {
  final DateTime? original;
  const _OpenedDialog({this.original});
  @override
  State<_OpenedDialog> createState() => _OpenedDialogState();
}

class _OpenedDialogState extends State<_OpenedDialog> {
  int _days = 3;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final until = DateTime(now.year, now.month, now.day + _days);
    final tooLong = widget.original != null && until.isAfter(widget.original!);
    return AlertDialog(
      title: Text(l10n.productOpened),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.howLongOpened),
          const SizedBox(height: 12),
          QuantityStepper(value: _days, min: 0, max: 365, onChanged: (v) => setState(() => _days = v)),
          const SizedBox(height: 12),
          Text(
            tooLong
                ? l10n.cannotKeepLonger
                : l10n.newDate(date: formatDate(until)),
            style: tooLong ? TextStyle(color: Theme.of(context).colorScheme.error) : null,
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
        FilledButton(onPressed: tooLong ? null : () => Navigator.pop(context, until), child: Text(l10n.ok)),
      ],
    );
  }
}

/// Menge mit Minus und Plus. Die Zahl selbst lässt sich antippen und eintippen.
class QuantityStepper extends StatelessWidget {
  final int value, min, max;
  final ValueChanged<int> onChanged;
  const QuantityStepper({super.key, required this.value, this.min = 1, required this.max, required this.onChanged});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton.filledTonal(
            tooltip: l10n.less,
            onPressed: value > min ? () => onChanged(value - 1) : null,
            icon: const Icon(Icons.remove),
          ),
          Tooltip(
            message: l10n.enterNumber,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: min < max ? () => _type(context) : null,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 56, minHeight: 48),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text('$value', softWrap: false, style: Theme.of(context).textTheme.titleLarge),
                ),
              ),
            ),
          ),
          IconButton.filledTonal(
            tooltip: l10n.more,
            onPressed: value < max ? () => onChanged(value + 1) : null,
            icon: const Icon(Icons.add),
          ),
        ],
      );

  Future<void> _type(BuildContext context) async {
    final typed = await showDialog<int>(context: context, builder: (_) => _NumberDialog(value, min, max));
    if (typed != null && context.mounted) onChanged(typed);
  }
}

class _NumberDialog extends StatefulWidget {
  final int value, min, max;
  const _NumberDialog(this.value, this.min, this.max);
  @override
  State<_NumberDialog> createState() => _NumberDialogState();
}

class _NumberDialogState extends State<_NumberDialog> {
  late final _text = TextEditingController(text: '${widget.value}')
    ..selection = TextSelection(baseOffset: 0, extentOffset: '${widget.value}'.length);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final number = int.tryParse(_text.text);
    final valid = number != null && number >= widget.min && number <= widget.max;
    void accept() => Navigator.pop(context, number);
    return AlertDialog(
      title: Text(l10n.quantity),
      content: TextField(
        controller: _text,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(5)],
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => valid ? accept() : null,
        decoration: InputDecoration(
            helperText: l10n.upTo(min: widget.min, max: widget.max), border: const OutlineInputBorder()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
        FilledButton(onPressed: valid ? accept : null, child: Text(l10n.ok)),
      ],
    );
  }
}
