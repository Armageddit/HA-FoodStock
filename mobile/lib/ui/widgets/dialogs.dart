import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/inventory_entry.dart';
import '../../models/package_size.dart';
import '../../services/api_config.dart';
import 'tab_loader.dart' show expiryText;

/// Schließt die Seite oder den Dialog von [context] und gibt [result] zurück. Nach „Zurück“
/// ist sie noch kurz zu sehen, dann träfe `pop` schon die Seite darunter.
void closeWith<T>(BuildContext context, T result) {
  if (ModalRoute.of(context)?.isCurrent ?? false) Navigator.pop(context, result);
}

/// Rückfrage vor einer Aktion. [action] beschriftet den Knopf, der sie auslöst.
Future<bool> confirm(BuildContext context, String title, String text, String action) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Abbrechen')),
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
        title: const Text('Änderungen verwerfen?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Weiter bearbeiten')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Verwerfen')),
        ],
      ),
    ) ??
    false;

/// Steht vor allem, was ein Passwort an [url] schickt. Warnt, wenn es lesbar
/// durchs Internet ginge. Verboten wird es nicht, [action] beschriftet den Knopf dafür.
Future<bool> acceptsConnection(BuildContext context, String url, String action,
        {String otherwise = 'Abbrechen'}) async =>
    !ApiConfig.isUnprotected(url) ||
    (await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            icon: Icon(Icons.no_encryption_outlined, color: Theme.of(context).colorScheme.error),
            title: const Text('Verbindung ist nicht geschützt'),
            content: Text(
              '${ApiConfig.normalize(url)} liegt nicht im Heimnetz. Benutzername und Passwort gehen '
              'unverschlüsselt durchs Internet, andere könnten sie mitlesen.\n\n'
              'Kann der Server https, gib die Adresse mit „https://“ am Anfang ein.',
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, true), child: Text(action)),
              FilledButton(onPressed: () => Navigator.pop(context), child: Text(otherwise)),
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
          decoration: const InputDecoration(labelText: 'Name', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
          FilledButton(onPressed: _submit, child: const Text('Speichern')),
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
          title: const Text('Aus welcher Packung?'),
          children: [
            option(firstToExpire, 'Zuerst ablaufende', 'Vorgabe'),
            for (final e in entries)
              option(
                e.id,
                expiryText(e.expirationDate),
                [
                  ?places[e.storageLocationId],
                  '${e.quantity} ${e.unit}',
                  if (!e.isStored) 'wartet noch auf den Server',
                ].join(', '),
                enabled: e.isStored,
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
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
    builder: (_) => _PackageSizeDialog(current, note ?? 'FoodStock merkt sich die Zahl für dieses Produkt.'));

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
      title: const Text('Wie viele Stück sind in einer Packung?'),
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
            decoration: const InputDecoration(
              labelText: 'Andere Zahl',
              helperText: '1 bis $maxQuantity',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
        FilledButton(onPressed: valid ? () => Navigator.pop(context, number) : null, child: const Text('OK')),
      ],
    );
  }
}

/// Vor dem Einlagern bei einem Bestand im Minus: Gehört das schon Entnommene zu
/// den [quantity] Stück? Gibt null zurück, wenn abgebrochen wurde.
Future<bool?> askAlreadyTaken(BuildContext context, {required int missing, required int quantity}) {
  final left = quantity - missing, one = missing == 1;
  return showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Schon etwas entnommen?'),
      content: Text(
        '$missing Stück ${one ? 'wurde' : 'wurden'} schon vorher entnommen. ${one ? 'War es' : 'Waren sie'} aus '
        '${quantity == 1 ? 'dieser Packung' : 'diesen $quantity'}?'
        '${left < 0 ? '\n\nBei „Ja“ ist alles davon schon verbraucht, und es fehlen weiter ${-left} Stück.' : ''}',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
        FilledButton.tonal(
          onPressed: () => Navigator.pop(context, false),
          child: Text(quantity == 1 ? 'Nein, es ist 1' : 'Nein, es sind $quantity'),
        ),
        FilledButton.tonal(
          onPressed: () => Navigator.pop(context, true),
          child: Text(switch (left) {
            <= 0 => 'Ja, es ist nichts mehr da',
            1 => 'Ja, dann ist es noch 1',
            _ => 'Ja, dann sind es noch $left',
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
      title: const Text('Produkt geöffnet'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Wie viele Tage ist das Produkt nach dem Öffnen haltbar?'),
          const SizedBox(height: 12),
          QuantityStepper(value: _days, min: 0, max: 365, onChanged: (v) => setState(() => _days = v)),
          const SizedBox(height: 12),
          Text(
            tooLong
                ? 'Produkt kann nicht länger haltbar gemacht werden.'
                : 'Neues MHD: ${MaterialLocalizations.of(context).formatCompactDate(until)}',
            style: tooLong ? TextStyle(color: Theme.of(context).colorScheme.error) : null,
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
        FilledButton(onPressed: tooLong ? null : () => Navigator.pop(context, until), child: const Text('OK')),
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
            tooltip: 'Weniger',
            onPressed: value > min ? () => onChanged(value - 1) : null,
            icon: const Icon(Icons.remove),
          ),
          Tooltip(
            message: 'Zahl eingeben',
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
            tooltip: 'Mehr',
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
      title: const Text('Menge'),
      content: TextField(
        controller: _text,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(5)],
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => valid ? accept() : null,
        decoration: InputDecoration(helperText: '${widget.min} bis ${widget.max}', border: const OutlineInputBorder()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
        FilledButton(onPressed: valid ? accept : null, child: const Text('OK')),
      ],
    );
  }
}
