import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/brand.dart';
import '../models/inventory_entry.dart';
import '../models/product.dart';
import '../models/storage_location.dart';
import '../services/auth_service.dart';
import '../services/foodstock_api_client.dart';
import '../services/inventory_service.dart';
import '../services/product_service.dart';
import '../services/server_version.dart';
import '../services/storage_location_service.dart';
import 'widgets/admin_only.dart';
import 'widgets/correct_stock_dialog.dart';
import 'widgets/dialogs.dart';
import 'widgets/product_barcodes.dart';
import 'widgets/product_image_section.dart';
import 'widgets/server_address.dart' show MessageBox, SmallSpinner;
import 'widgets/waiting_bookings.dart' show sendWaitingFor;

/// Produkt bearbeiten. Schließt sich nach dem Speichern und nach dem Entfernen.
class ProductPage extends StatefulWidget {
  final Product product;
  const ProductPage({super.key, required this.product});
  @override
  State<ProductPage> createState() => _ProductPageState();
}

class _ProductPageState extends State<ProductPage> {
  final _products = ProductService();
  late final _name = _field(widget.product.name);
  late final _manufacturer = _field(widget.product.manufacturer);
  late final _category = _field(widget.product.category);
  late final _barcode = _field(widget.product.barcode);
  late int? _locationId = widget.product.defaultStorageLocationId;
  late int _minimum = widget.product.minimumStock;
  late int? _ideal = widget.product.idealStock;
  late final _packageSize = _field('${widget.product.packageSize ?? 1}');

  /// Was der Server zuletzt genannt hat. Die Felder der Seite vergleichen weiter mit
  /// `widget.product`, sonst gälte eine fremde Änderung als eigene Eingabe.
  late Product _product = widget.product;
  int _merges = 0;

  late int _stock = widget.product.stock;

  /// Packungen unter „Bestand“ und wie viel davon zu viel dort steht. Das kommt
  /// vor, wenn ein Server bis 1.0.3 beim Verringern keine Packung ausgetragen
  /// hat. Er nennt es auch nicht, dann zählt die Summe der Packungen.
  List<InventoryEntry>? _packages;
  late int? _surplus = widget.product.surplus;
  int get _listed => switch (_surplus) {
        final surplus? => max(0, _stock) + surplus,
        null => _packages?.fold<int>(0, (sum, e) => sum + e.quantity) ?? 0,
      };

  List<StorageLocation>? _locations;
  String? _error, _info;
  final _scroll = ScrollController();
  bool _saving = false, _searching = false, _checking = false, _changingImage = false, _changingBarcodes = false;

  TextEditingController _field(String? text) =>
      TextEditingController(text: text ?? '')..addListener(() => setState(() {}));

  @override
  void initState() {
    super.initState();
    _loadLocations();
    _loadStock();
  }

  @override
  void dispose() {
    for (final c in [_name, _manufacturer, _category, _barcode, _packageSize]) {
      c.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadLocations() async {
    try {
      final locations = await StorageLocationService().getLocations();
      if (mounted) setState(() => _locations = locations);
    } on FoodStockApiException catch (e) {
      if (mounted) setState(() => _error = 'Lagerorte nicht geladen: ${e.message}');
    }
  }

  /// Holt den Bestand neu. Die Produktliste kann schon älter sein.
  /// Gibt die Fehlermeldung zurück, wenn das nicht klappt.
  Future<String?> _loadStock() async {
    final before = _product;
    try {
      final product = await _products.getProduct(widget.product.id);
      final packages = await InventoryService().getInventoryForProduct(widget.product.id);
      if (mounted) {
        setState(() {
          // Ein Barcode, der sich inzwischen geändert hat, ist neuer als diese Antwort.
          if (identical(before, _product)) _product = product;
          _stock = product.stock;
          _surplus = product.surplus;
          _packages = packages;
        });
      }
      return null;
    } on FoodStockApiException catch (e) {
      return e.message;
    }
  }

  /// Was noch wartet, fehlt im Bestand des Servers und käme nach einer
  /// Korrektur ein zweites Mal dazu. Gibt den Grund zurück, wenn etwas bleibt.
  Future<String?> _sendWaiting() =>
      sendWaitingFor(_product, consequence: 'Bis dahin stimmt der Bestand hier nicht.');

  /// Korrigieren und Entfernen brauchen den aktuellen Bestand. Ist er nicht zu
  /// bekommen, erscheint der Fehler und es geht nicht weiter.
  Future<bool> _readyToBook() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _checking = true;
      _error = _info = null;
    });
    final error = await _sendWaiting() ?? await _loadStock();
    if (error == null) await ServerVersion.refresh();
    if (!mounted) return false;
    setState(() {
      _checking = false;
      _error = error;
    });
    return error == null;
  }

  Future<void> _correct() async {
    if (!await _readyToBook() || !mounted) return;
    final result = await showDialog<StockCorrection>(
      context: context,
      barrierDismissible: false,
      builder: (_) => CorrectStockDialog(
        product: widget.product,
        stock: _stock,
        packages: _packages!,
        places: {for (final l in _locations ?? const <StorageLocation>[]) l.id: l.name},
      ),
    );
    if (!mounted) return;
    if (result != null) {
      final unit = widget.product.unit;
      setState(() {
        _stock = result.stock;
        if (_surplus != null) _surplus = 0;
        _info = result.stock != result.counted
            ? 'Bestand korrigiert. Inzwischen wurde noch etwas gebucht, jetzt sind es ${result.stock} $unit.'
            : result.stock == result.before
                ? 'Die fehlenden Packungen sind ausgetragen. Es bleiben ${result.stock} $unit.'
                : 'Bestand korrigiert: von ${result.before} auf ${result.stock} $unit.';
      });
    }
    // Auch nach einem Abbruch: Der letzte Versuch kann angekommen sein.
    final error = await _loadStock();
    if (mounted && error != null) setState(() => _error = 'Bestand nicht aktualisiert: $error');
  }

  /// Das andere Produkt steckt jetzt in diesem, vielleicht auch sein Bild.
  Future<void> _merged(Product product) async {
    setState(() {
      _merges++;
      _product = product;
      _stock = product.stock;
      _surplus = product.surplus;
    });
    final error = await _loadStock();
    if (mounted && error != null) setState(() => _error = 'Bestand nicht aktualisiert: $error');
  }

  Future<void> _remove() async {
    if (!await _readyToBook() || !mounted) return;
    final p = widget.product;
    final left = max(_stock, _listed);
    final sure = await confirm(
      context,
      '„${brandedName(p.name, p.manufacturer)}“ entfernen?',
      [
        if (left > 0)
          'Achtung: Davon sind noch $left ${p.unit} eingelagert. '
              'Sie bleiben unter „Bestand“ stehen, bis sie verbraucht sind.',
        'Das Produkt verschwindet aus der Produktliste. Dort findest du es im Menü oben rechts unter '
            '„Entfernte Produkte“ wieder und kannst es zurückholen.',
      ].join('\n\n'),
      'Entfernen',
    );
    if (!sure || !mounted) return;
    setState(() => _saving = true);
    try {
      await _products.remove(p.id);
      if (mounted) Navigator.pop(context);
    } on FoodStockApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.message;
      });
    }
  }

  bool get _changed {
    final p = widget.product;
    return _name.text.trim() != p.name ||
        _manufacturer.text.trim() != (p.manufacturer ?? '') ||
        _category.text.trim() != (p.category ?? '') ||
        _barcode.text.trim() != (p.barcode ?? '') ||
        _locationId != p.defaultStorageLocationId ||
        _minimum != p.minimumStock ||
        _ideal != p.idealStock ||
        p.packageSize != null && _pieces != p.packageSize;
  }

  /// Leer heißt wie überall 1.
  int get _pieces => int.tryParse(_packageSize.text) ?? 1;

  bool get _busy => _saving || _searching || _checking || _changingImage || _changingBarcodes;

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = _info = null;
    });
    try {
      await _products.updateProduct(
        widget.product.id,
        name: _name.text,
        manufacturer: _manufacturer.text,
        category: _category.text,
        barcode: _barcode.text,
        unit: widget.product.unit,
        defaultStorageLocationId: _locationId,
        minimumStock: _minimum,
        idealStock: _ideal,
        packageSize: widget.product.packageSize == null ? null : _pieces,
      );
      if (mounted) Navigator.pop(context);
    } on FoodStockApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.statusCode == 403 ? 'Produkte ändern dürfen nur Administratoren.' : e.message;
      });
      // Die Meldung steht oben, das geänderte Feld oft weit unten.
      unawaited(_scroll.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut));
    }
  }

  /// Holt öffentliche Daten. Übernommen wird nur, was angehakt ist, und
  /// gespeichert erst mit „Speichern“.
  Future<void> _refresh() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _searching = true;
      _error = _info = null;
    });
    PublicProductData? found;
    String? error;
    try {
      found = await _products.publicData(widget.product.id);
    } on FoodStockApiException catch (e) {
      error = e.message;
    }
    if (!mounted) return;
    setState(() {
      _searching = false;
      _error = error;
    });
    if (error != null) return;
    if (found == null) {
      setState(() => _info = 'Open Food Facts kennt diesen Barcode nicht.');
      return;
    }
    final differences = [
      for (final (label, controller, value) in [
        ('Name', _name, found.name),
        ('Marke', _manufacturer, found.manufacturer),
        ('Kategorie', _category, found.category),
        // Ohne Hauptbarcode sucht der Server mit einem weiteren, dessen Größe gehört nicht hierher.
        if (widget.product.packageSize != null && (widget.product.barcode ?? '').isNotEmpty)
          ('Stück pro Packung', _packageSize, found.packageSize?.toString()),
      ])
        if (value != null && value != controller.text.trim()) (label, controller, value),
    ];
    if (differences.isEmpty) {
      setState(() => _info = 'Die Daten stimmen schon mit Open Food Facts überein.');
      return;
    }
    final accepted = await showDialog<Set<int>>(
      context: context,
      builder: (_) => _CompareDialog([for (final (label, c, value) in differences) (label, c.text.trim(), value)]),
    );
    if (!mounted || accepted == null || accepted.isEmpty) return;
    for (final i in accepted) {
      differences[i].$2.text = differences[i].$3;
    }
    setState(() => _info = 'Übernommen. Zum Sichern noch „Speichern“ antippen.');
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    final locations = _locations ?? const <StorageLocation>[];
    final savedBarcode = widget.product.barcode ?? '', barcode = _barcode.text.trim();
    final several = _product.extraBarcodes != null; // ab Server 1.0.7
    final packageSize = _text(_packageSize, 'Stück pro Packung', 4,
        digits: true, hint: 'Diese Menge wird beim Einlagern vorgeschlagen, z. B. 10 bei Eiern.');
    final canFix = AuthService.isAdmin && ServerVersion.isRecent;
    return PopScope(
      canPop: !_changed && !_saving,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop && !_saving && await confirmLeaving(context) && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Produkt bearbeiten'),
          actions: [
            AdminOnly(
              child: IconButton(
                tooltip: 'Produkt entfernen',
                icon: const Icon(Icons.delete_outline),
                onPressed: _busy ? null : _remove,
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                controller: _scroll,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_error != null) ...[MessageBox(_error!), gap],
                    if (_info != null) ...[MessageBox(_info!, ok: true), gap],
                    ProductImageSection(
                      key: ValueKey(_merges),
                      product: _product,
                      enabled: !_busy,
                      onBusy: (busy) => setState(() => _changingImage = busy),
                    ),
                    gap,
                    Row(
                      children: [
                        Expanded(child: Text('Aktuell $_stock ${widget.product.unit} im Bestand')),
                        AdminOnly(
                          child: TextButton.icon(
                            onPressed: _busy ? null : _correct,
                            icon: _checking ? const SmallSpinner() : const Icon(Icons.edit_outlined),
                            label: const Text('Korrigieren'),
                          ),
                        ),
                      ],
                    ),
                    if (_listed > max(0, _stock))
                      Text(
                        'Unter „Bestand“ stehen noch $_listed ${widget.product.unit}. '
                        'FoodStock weiß nicht, welche Packungen davon fehlen.'
                        '${canFix ? ' Mit „Korrigieren“ kannst du sie austragen.' : ''}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    gap,
                    _text(_manufacturer, 'Marke', 255),
                    gap,
                    _text(_name, 'Name', 255, hint: 'Ohne Marke. Sie wird überall davor angezeigt.'),
                    gap,
                    _text(_category, 'Kategorie', 120),
                    if (!several) ...[gap, _text(_barcode, 'Barcode', 14, digits: true)],
                    if (_product.barcodes.isNotEmpty || barcode.isNotEmpty)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          // Der Server sucht mit dem gespeicherten Barcode.
                          onPressed: _busy || barcode != savedBarcode ? null : _refresh,
                          icon: _searching ? const SmallSpinner() : const Icon(Icons.sync),
                          label: const Text('Daten aktualisieren'),
                        ),
                      ),
                    if (barcode != savedBarcode)
                      const Text('Der Barcode ist geändert. Bitte erst speichern, dann aktualisieren.'),
                    gap,
                    InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Üblicher Lagerort',
                        helperText: 'Wird beim Einlagern vorgeschlagen',
                        border: OutlineInputBorder(),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<int?>(
                          value: locations.any((l) => l.id == _locationId) ? _locationId : null,
                          isDense: true,
                          isExpanded: true,
                          items: [
                            const DropdownMenuItem(child: Text('Keiner')),
                            for (final l in locations) DropdownMenuItem(value: l.id, child: Text(l.name)),
                          ],
                          onChanged: _busy || _locations == null ? null : (v) => setState(() => _locationId = v),
                        ),
                      ),
                    ),
                    if (several) ...[
                      gap,
                      ProductBarcodes(
                        product: _product,
                        main: [_text(_barcode, 'Hauptbarcode', 14, digits: true), gap, packageSize],
                        enabled: !_busy,
                        onBusy: (busy) => setState(() => _changingBarcodes = busy),
                        onChanged: (product) => setState(() => _product = product),
                        onMerged: _merged,
                      ),
                    ] else if (widget.product.packageSize != null) ...[gap, packageSize],
                    const SizedBox(height: 24),
                    Text('Einkaufsliste', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    _amount(
                      'Sollbestand',
                      _minimum == 0
                          ? 'Aus: Das Produkt kommt nie auf die Einkaufsliste.'
                          : 'Sind weniger als $_minimum da, kommt es auf die Einkaufsliste.',
                      QuantityStepper(
                        value: _minimum,
                        min: 0,
                        max: 1000,
                        onChanged: (v) => setState(() {
                          _minimum = v;
                          if (_ideal != null && _ideal! < v) _ideal = v;
                          if (v == 0) _ideal = null;
                        }),
                      ),
                    ),
                    if (_minimum > 0) ...[
                      gap,
                      _amount(
                        'Idealbestand',
                        'Nachgekauft wird, bis wieder ${_ideal ?? _minimum} da sind.',
                        QuantityStepper(
                          value: _ideal ?? _minimum,
                          min: _minimum,
                          max: 1000,
                          onChanged: (v) => setState(() => _ideal = v == _minimum ? null : v),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SafeArea(
                top: false,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: _changed && !_busy && _name.text.trim().isNotEmpty ? _save : null,
                  icon: _saving ? const SmallSpinner() : const Icon(Icons.save),
                  label: const Text('Speichern'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _text(TextEditingController controller, String label, int max, {bool digits = false, String? hint}) => TextField(
        controller: controller,
        readOnly: _busy,
        keyboardType: digits ? TextInputType.number : null,
        inputFormatters: [
          if (digits) FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(max),
        ],
        decoration: InputDecoration(labelText: label, helperText: hint, helperMaxLines: 3, border: const OutlineInputBorder()),
      );

  Widget _amount(String label, String hint, Widget stepper) => Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme.of(context).textTheme.bodyLarge),
                Text(hint, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Ein Zahlenfenster über der Seite würde sonst nach dem Speichern an ihrer Stelle geschlossen.
          IgnorePointer(ignoring: _busy, child: stepper),
        ],
      );
}

/// Stellt eigene und öffentliche Daten gegenüber. Angehakt ist zunächst nur,
/// was bisher leer war: Eigene Angaben ersetzt nur, wer das ausdrücklich will.
class _CompareDialog extends StatefulWidget {
  /// Bezeichnung, bisheriger Wert, neuer Wert.
  final List<(String, String, String)> fields;
  const _CompareDialog(this.fields);
  @override
  State<_CompareDialog> createState() => _CompareDialogState();
}

class _CompareDialogState extends State<_CompareDialog> {
  late final _accepted = {
    for (final (i, field) in widget.fields.indexed)
      if (field.$2.isEmpty) i,
  };

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Daten von Open Food Facts'),
        contentPadding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, (label, old, value)) in widget.fields.indexed)
                CheckboxListTile(
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _accepted.contains(i),
                  onChanged: (on) => setState(() => on! ? _accepted.add(i) : _accepted.remove(i)),
                  title: Text('$label: $value'),
                  subtitle: Text(old.isEmpty ? 'Bisher leer' : 'Bisher: $old'),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
          FilledButton(
            onPressed: _accepted.isEmpty ? null : () => Navigator.pop(context, _accepted),
            child: const Text('Übernehmen'),
          ),
        ],
      );
}
