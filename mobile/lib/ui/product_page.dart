import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/product.dart';
import '../models/storage_location.dart';
import '../services/foodstock_api_client.dart';
import '../services/product_service.dart';
import '../services/storage_location_service.dart';
import 'widgets/dialogs.dart';
import 'widgets/server_address.dart' show MessageBox, SmallSpinner;

/// Produkt bearbeiten. Schließt sich nach dem Speichern mit `true`.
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

  List<StorageLocation>? _locations;
  String? _error, _info;
  bool _saving = false, _searching = false;

  TextEditingController _field(String? text) =>
      TextEditingController(text: text ?? '')..addListener(() => setState(() {}));

  @override
  void initState() {
    super.initState();
    _loadLocations();
  }

  @override
  void dispose() {
    for (final c in [_name, _manufacturer, _category, _barcode]) {
      c.dispose();
    }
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

  bool get _changed {
    final p = widget.product;
    return _name.text.trim() != p.name ||
        _manufacturer.text.trim() != (p.manufacturer ?? '') ||
        _category.text.trim() != (p.category ?? '') ||
        _barcode.text.trim() != (p.barcode ?? '') ||
        _locationId != p.defaultStorageLocationId ||
        _minimum != p.minimumStock ||
        _ideal != p.idealStock;
  }

  bool get _busy => _saving || _searching;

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
      );
      if (mounted) Navigator.pop(context, true);
    } on FoodStockApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.statusCode == 403 ? 'Produkte ändern dürfen nur Administratoren.' : e.message;
      });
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

  Future<void> _confirmLeaving() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Änderungen verwerfen?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Weiter bearbeiten')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Verwerfen')),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    final locations = _locations ?? const <StorageLocation>[];
    final savedBarcode = widget.product.barcode ?? '', barcode = _barcode.text.trim();
    return PopScope(
      canPop: !_changed && !_saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving) _confirmLeaving();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Produkt bearbeiten')),
        body: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_error != null) ...[MessageBox(_error!), gap],
                    if (_info != null) ...[MessageBox(_info!, ok: true), gap],
                    Text('Aktuell ${widget.product.stock} ${widget.product.unit} im Bestand'),
                    gap,
                    _text(_manufacturer, 'Marke', 255),
                    gap,
                    _text(_name, 'Name', 255, hint: 'Ohne Marke. Sie wird überall davor angezeigt.'),
                    gap,
                    _text(_category, 'Kategorie', 120),
                    gap,
                    _text(_barcode, 'Barcode', 14, digits: true),
                    if (savedBarcode.isNotEmpty || barcode.isNotEmpty)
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
        decoration: InputDecoration(labelText: label, helperText: hint, border: const OutlineInputBorder()),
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
          stepper,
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
