import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/brand.dart';
import '../models/inventory_entry.dart';
import '../models/scan_result.dart';
import '../models/storage_location.dart';
import '../scan/barcode_vote.dart';
import '../scan/date_parser.dart' show MaybeMade;
import '../scan/fefo.dart';
import '../scan/scan_engine.dart';
import '../services/foodstock_api_client.dart';
import '../services/inventory_service.dart';
import '../services/product_service.dart';
import '../services/scan_service.dart';
import '../services/storage_location_service.dart';
import 'widgets/camera_pane.dart';
import 'widgets/dialogs.dart';
import 'widgets/server_address.dart';
import 'widgets/tab_loader.dart' show daysUntil, expiryText, formatDate;

enum _Mode { stockIn, stockOut }

/// Barcode → MHD → Datum bestätigen → Formular. Auslagern überspringt das MHD.
/// Bei mehreren Barcodes im Bild kommt vorher die Auswahl.
enum _Step { barcode, choose, date, confirmDate, form }

enum _Lookup { none, loading, known, suggestion, unknown, failed }

/// Ein- und Auslagern.
class ScanPage extends StatefulWidget {
  final bool active;
  final VoidCallback onNavigateToHome;

  /// Nur für Tests.
  final ScanEngine? engine;
  const ScanPage({super.key, required this.active, required this.onNavigateToHome, this.engine});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> with WidgetsBindingObserver {
  static const _hintAfter = Duration(seconds: 6);

  late final ScanEngine _engine = widget.engine ?? ScanEngine();
  final _scan = ScanService();
  final _products = ProductService();
  final _inventory = InventoryService();
  final _locationService = StorageLocationService();

  final _ean = TextEditingController();

  /// Bei bekannten Produkten der Anzeigename mit Marke. Bei neuen der reine
  /// Name, die Marke steht dann in [_brand].
  final _name = TextEditingController();
  final _brand = TextEditingController();
  String get _title => brandedName(_name.text.trim(), _brand.text);

  _Mode _mode = _Mode.stockIn;
  _Step _step = _Step.barcode;
  _Lookup _lookup = _Lookup.none;
  int _run = 0; // Zählt je Artikel hoch, verspätete Antworten werden verworfen.

  ProductSuggestion? _product;
  int? _productId;
  int _quantity = 1;
  DateTime? _date;
  bool _noDate = false;
  DateCapture? _capture;

  /// Barcodes zur Auswahl und die Namen dazu, sobald sie geladen sind.
  List<(String, BarcodeHit)> _choices = [];
  final _choiceNames = <String, String>{};

  /// Barcodes brauchen Überblick, das kleine MHD braucht Vergrößerung. Eine
  /// Änderung am Zoomknopf bleibt je Schritt erhalten.
  final _zoom = {_Step.barcode: 1.0, _Step.date: 2.0};
  int? _locationId;
  List<StorageLocation> _locations = [];
  List<InventoryEntry> _entries = [];

  String? _error;

  /// Bestätigung der letzten Buchung. Steht auf der Seite statt in einer
  /// Snackbar, die beim nächsten Artikel den Knopf verdecken würde.
  String? _done;
  bool _busy = false;
  bool _shooting = false;
  bool _showDateHint = false;
  bool _debug = false;
  Timer? _hintTimer;

  bool _foreground = true;
  bool _phoneCamera = false;

  // Eine Buchung behält ihre ID, bis sie bestätigt ist oder sich ihr Inhalt ändert.
  final _operationIds = <String, String>{};

  /// Gesetzt, solange ein geöffnetes Stück entnommen, aber noch nicht mit dem
  /// neuen MHD zurückgebucht ist.
  DateTime? _reopenUntil;
  String _operationId(String booking) => _operationIds.putIfAbsent(booking, const Uuid().v4);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _engine
      ..onBarcode = _barcodeFound
      ..onBarcodeChoice = _severalBarcodes
      ..onDate = _dateFound;
    _engine.camera.setZoom(_zoom[_step]!);
    if (widget.active) _activated();
  }

  @override
  void didUpdateWidget(covariant ScanPage old) {
    super.didUpdateWidget(old);
    if (widget.active == old.active) return;
    widget.active ? _activated() : _syncCamera();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _foreground = true;
    } else if (state == AppLifecycleState.hidden || state == AppLifecycleState.paused) {
      _foreground = false;
    } else {
      return;
    }
    _syncCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hintTimer?.cancel();
    _engine.dispose();
    _ean.dispose();
    _name.dispose();
    _brand.dispose();
    super.dispose();
  }

  void _activated() {
    _syncCamera();
    _loadLocations();
    SharedPreferences.getInstance().then((prefs) {
      if (mounted) setState(() => _debug = prefs.getBool('show_ocr_debug') ?? false);
    });
  }

  /// Kamera und Erkennung folgen immer dem Zustand der Seite.
  void _syncCamera() {
    final needed = widget.active && _foreground && !_phoneCamera && _step != _Step.form;
    needed ? _engine.camera.start() : _engine.camera.stop();
    final target = switch (_step) {
      _Step.barcode when needed => ScanTarget.barcode,
      _Step.date when needed && !_shooting => ScanTarget.date,
      _ => ScanTarget.none,
    };
    if (_engine.target != target) _engine.target = target;
  }

  void _goTo(_Step step) {
    _hintTimer?.cancel();
    final camera = _engine.camera;
    if (_zoom.containsKey(_step)) _zoom[_step] = camera.zoom;
    final zoom = _zoom[step];
    if (zoom != null && zoom != camera.zoom) camera.setZoom(zoom);
    setState(() {
      _step = step;
      _showDateHint = false;
    });
    if (step == _Step.date) {
      _hintTimer = Timer(_hintAfter, () {
        if (mounted) setState(() => _showDateHint = true);
      });
    }
    _syncCamera();
  }

  void _reset({_Mode? mode}) {
    _run++;
    _operationIds.clear();
    _reopenUntil = null;
    setState(() {
      _mode = mode ?? _mode;
      _lookup = _Lookup.none;
      _product = null;
      _productId = null;
      _quantity = 1;
      _date = null;
      _noDate = false;
      _capture = null;
      _choices = [];
      _entries = [];
      _error = null;
      _done = null;
      _busy = false;
      _shooting = false;
      // Der Lagerort bleibt stehen: beim Auspacken landet oft vieles am selben Ort.
    });
    _ean.clear();
    _name.clear();
    _brand.clear();
    _goTo(_Step.barcode);
  }

  // ─── Barcode und Produkt ─────────────────────────────────────────────

  void _barcodeFound(String code) {
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    _reset();
    _ean.text = code;
    _goTo(_mode == _Mode.stockIn ? _Step.date : _Step.form);
    _lookUp();
  }

  /// Zwei Packungen nebeneinander: nicht raten, sondern fragen.
  void _severalBarcodes(List<BarcodeHit> hits) {
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    _reset();
    _choices = nameByPosition(hits);
    _choiceNames.clear();
    _goTo(_Step.choose);
    final run = _run;
    for (final hit in hits) {
      _scan.lookup(hit.value).then((r) {
        final product = r.product ?? r.suggestion;
        final name = product?.name ?? '';
        return name.isEmpty ? 'Unbekanntes Produkt' : brandedName(name, product?.manufacturer);
      }).catchError((Object _) => 'Name nicht abrufbar').then((name) {
        if (mounted && run == _run) setState(() => _choiceNames[hit.value] = name);
      });
    }
  }

  void _submitEan() {
    FocusScope.of(context).unfocus();
    final code = _ean.text.trim();
    if (code.length < 4) {
      setState(() => _error = 'Die EAN ist zu kurz.');
      return;
    }
    _barcodeFound(code);
  }

  Future<void> _lookUp() async {
    final run = _run;
    setState(() {
      _lookup = _Lookup.loading;
      _error = null;
    });
    try {
      final result = await _scan.lookup(_ean.text);
      final id = result.product?.id;
      final entries =
          _mode == _Mode.stockOut && id != null ? await _inventory.getInventoryForProduct(id) : <InventoryEntry>[];
      if (!mounted || run != _run) return;
      setState(() => _apply(result, entries));
    } on FoodStockApiException catch (e) {
      if (!mounted || run != _run) return;
      setState(() {
        _lookup = _Lookup.failed;
        _error = e.message;
      });
    }
  }

  void _apply(ScanResult result, List<InventoryEntry> entries) {
    _product = result.product ?? result.suggestion;
    _productId = result.product?.id;
    _entries = entries;
    _lookup = _productId != null
        ? _Lookup.known
        : (_product?.name ?? '').isNotEmpty
            ? _Lookup.suggestion
            : _Lookup.unknown;
    final name = _product?.name ?? '';
    if (_productId != null) {
      _name.text = brandedName(name, _product?.manufacturer);
      _brand.clear();
    } else {
      if (_name.text.trim().isEmpty) _name.text = name;
      if (_brand.text.trim().isEmpty) _brand.text = firstEntry(_product?.manufacturer) ?? '';
    }
    final standard = _product?.defaultStorageLocationId;
    if (standard != null && _locations.any((l) => l.id == standard)) _locationId = standard;
  }

  Future<void> _loadLocations() async {
    try {
      final locations = await _locationService.getLocations();
      if (!mounted) return;
      setState(() {
        _locations = locations;
        if (!locations.any((l) => l.id == _locationId)) _locationId = null;
        final standard = _product?.defaultStorageLocationId;
        if (_locationId == null && locations.any((l) => l.id == standard)) _locationId = standard;
      });
    } on FoodStockApiException catch (e) {
      if (mounted) setState(() => _error = 'Lagerorte nicht geladen: ${e.message}');
    }
  }

  Future<void> _addLocation() async {
    final name = await askForName(context, title: 'Neuer Lagerort');
    if (name == null) return;
    try {
      final created = await _locationService.create(name);
      await _loadLocations();
      if (mounted) setState(() => _locationId = created.id);
    } on FoodStockApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  // ─── MHD ─────────────────────────────────────────────────────────────

  void _dateFound(DateCapture capture) {
    if (!mounted || _step != _Step.date) return;
    HapticFeedback.mediumImpact();
    _capture = capture;
    _goTo(_Step.confirmDate);
  }

  Future<void> _shoot() async {
    final run = _run;
    setState(() {
      _shooting = true;
      _error = null;
    });
    DateCapture? capture;
    try {
      capture = await _engine.captureDate();
    } catch (_) {
      if (mounted) _error = 'Die Kamera hat kein Bild geliefert. Bitte noch einmal versuchen.';
    }
    if (!mounted || run != _run) return;
    setState(() => _shooting = false);
    if (_step != _Step.date) return;
    capture != null ? _dateFound(capture) : _syncCamera();
  }

  /// Ausweichweg mit voller Auflösung und dem Autofokus der Kamera-App.
  Future<void> _photoWithPhoneCamera() async {
    final run = _run;
    _phoneCamera = true;
    _syncCamera();
    DateCapture? capture;
    try {
      final photo = await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 2400, maxHeight: 2400);
      if (photo != null) {
        final read = await _engine.readDateFromPhoto(photo.path);
        final file = File(photo.path);
        capture = DateCapture(reading: read.reading, text: read.text, preview: await file.readAsBytes());
        await file.delete(); // MHD-Fotos werden nicht aufbewahrt.
      }
    } catch (e) {
      if (mounted) _error = 'Foto konnte nicht ausgewertet werden: $e';
    }
    _phoneCamera = false;
    if (!mounted) return;
    if (capture != null && run == _run) {
      _capture = capture;
      _goTo(_Step.confirmDate);
    } else {
      setState(() {});
      _syncCamera();
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final first = DateTime(now.year - 5), last = DateTime(now.year + 15, 12, 31);
    var initial = _capture?.reading?.date ?? _date ?? now;
    if (initial.isBefore(first) || initial.isAfter(last)) initial = now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      helpText: 'Mindesthaltbarkeitsdatum',
    );
    if (picked != null && mounted) _acceptDate(picked);
  }

  void _acceptDate(DateTime date) {
    _date = date;
    _noDate = false;
    _goTo(_Step.form);
  }

  void _retakeDate() {
    _capture = null;
    _goTo(_Step.date);
  }

  // ─── Buchen ──────────────────────────────────────────────────────────

  bool get _canStore =>
      !_busy &&
      _lookup != _Lookup.loading &&
      _lookup != _Lookup.none &&
      _missing.isEmpty;

  /// Was vor dem Einlagern noch fehlt, in Worten für den Hinweis am Knopf.
  List<String> get _missing => [
        if (_name.text.trim().length < 2) 'Produktname',
        if (_date == null && !_noDate) 'MHD',
        if (_locationId == null && _locations.isNotEmpty) 'Lagerort',
      ];

  int get _available => _entries.fold(0, (sum, e) => sum + e.quantity);
  bool get _canTake => !_busy && _productId != null && _quantity <= _available;

  /// Führt eine Buchung aus. Bei einem Fehler bleiben alle Eingaben stehen.
  Future<void> _book(Future<String> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final message = await action();
      if (!mounted) return;
      _reset();
      setState(() => _done = message);
    } on FoodStockApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.isOffline ? '${e.message} Deine Eingaben sind noch da, tippe einfach erneut.' : e.message;
        });
      }
    }
  }

  Future<void> _store() => _book(() async {
        final name = _name.text.trim();
        if (_productId == null && _lookup == _Lookup.failed) {
          // Der Server war beim Scannen weg: erst nachsehen, ob es das Produkt schon gibt.
          _productId = (await _scan.lookup(_ean.text)).product?.id;
        }
        _productId ??= (await _products.createProduct(
          barcode: _ean.text,
          name: name,
          manufacturer: _brand.text,
          category: _product?.category,
          defaultStorageLocationId: _locationId,
        ))
            .id;
        await _inventory.add(
          productId: _productId!,
          quantity: _quantity,
          expirationDate: _date,
          storageLocationId: _locationId,
          operationId: _operationId('add $_productId $_quantity $_date $_locationId'),
        );
        return '$_quantity × $_title eingelagert';
      });

  Future<void> _take() => _book(() async {
        await _inventory.consume(
          productId: _productId!,
          quantity: _quantity,
          operationId: _operationId('take $_productId $_quantity'),
        );
        return '$_quantity × $_title ausgelagert';
      });

  /// Geöffnet: ein Stück entnehmen und mit kürzerem MHD wieder einlagern.
  Future<void> _open() async {
    final source = fefoPlan(_entries, 1).first.$1;
    // Nach einem Abbruch mit demselben Datum weitermachen, nicht neu fragen.
    final until = _reopenUntil ?? await askOpenedUntil(context, original: source.expirationDate);
    if (until == null || !mounted) return;
    await _book(() async {
      await _inventory.consume(
        productId: _productId!,
        quantity: 1,
        reason: 'geöffnet',
        operationId: _operationId('open-take $_productId'),
      );
      if (mounted) setState(() => _reopenUntil = until);
      await _inventory.add(
        productId: _productId!,
        quantity: 1,
        expirationDate: until,
        storageLocationId: source.storageLocationId,
        operationId: _operationId('open-add $_productId'),
      );
      return '$_title geöffnet, haltbar bis ${formatDate(until)}';
    });
  }

  // ─── Oberfläche ──────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scannen'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Zur Startseite',
          onPressed: widget.onNavigateToHome,
        ),
        actions: [
          if (_step != _Step.barcode)
            TextButton.icon(
              onPressed: _busy ? null : _reset,
              icon: const Icon(Icons.restart_alt),
              label: const Text('Neu beginnen'),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: SegmentedButton<_Mode>(
                      segments: const [
                        ButtonSegment(value: _Mode.stockIn, label: Text('Einlagern'), icon: Icon(Icons.south)),
                        ButtonSegment(value: _Mode.stockOut, label: Text('Auslagern'), icon: Icon(Icons.north)),
                      ],
                      selected: {_mode},
                      onSelectionChanged: _busy ? null : (s) => _reset(mode: s.first),
                    ),
                  ),
                  if (_step == _Step.barcode)
                    SizedBox(
                      height: height * 0.46,
                      child: CameraPane(engine: _engine, label: 'Barcode ins Bild halten. Bei mehreren zählt die Mitte.'),
                    ),
                  if (_step == _Step.choose) _chooseBarcode(),
                  if (_step == _Step.date) ..._dateCamera(height),
                  if (_step == _Step.confirmDate) _confirmDate(),
                  if (_step != _Step.choose)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _form()),
                    ),
                ],
              ),
            ),
          ),
          if (_step == _Step.form) _actions(),
        ],
      ),
    );
  }

  Widget _chooseBarcode() {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${_choices.length} Barcodes im Bild', style: theme.textTheme.titleMedium),
            const Text('Welchen Artikel meinst du?'),
            const SizedBox(height: 8),
            for (final (position, hit) in _choices)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_choiceNames[hit.value] ?? 'Name wird gesucht …'),
                subtitle: Text('$position, ${hit.value}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _barcodeFound(hit.value),
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _reset,
              icon: const Icon(Icons.replay),
              label: const Text('Neu scannen'),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _dateCamera(double height) => [
        SizedBox(
          height: height * 0.36,
          child: ValueListenableBuilder(
            valueListenable: _engine.dateHint,
            builder: (_, hint, _) => CameraPane(
              engine: _engine,
              label: switch (hint) {
                DateHint.none => 'MHD mittig in den Rahmen halten',
                DateHint.nearEdge => 'Datum weiter in die Mitte halten',
                DateHint.sideways => 'Packung oder Handy drehen',
                DateHint.holdStill => 'Ruhig halten',
              },
              windowHeight: 96,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_showDateHint) ...[
                const Text(
                  'Noch kein Datum erkannt. Licht einschalten, Abstand ändern oder das Datum von Hand wählen.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
              ],
              FilledButton.icon(
                onPressed: _shooting ? null : _shoot,
                icon: _shooting ? const SmallSpinner() : const Icon(Icons.camera_alt),
                label: const Text('Foto auswerten'),
              ),
              _dateAlternatives(),
              if (_debug)
                ValueListenableBuilder(
                  valueListenable: _engine.rawText,
                  builder: (_, text, _) => SelectableText('OCR: ${text.isEmpty ? '–' : text}'),
                ),
            ],
          ),
        ),
      ];

  Widget _dateAlternatives() => Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        children: [
          TextButton.icon(
            onPressed: _shooting ? null : _pickDate,
            icon: const Icon(Icons.edit_calendar),
            label: const Text('Von Hand'),
          ),
          TextButton.icon(
            onPressed: _shooting ? null : _photoWithPhoneCamera,
            icon: const Icon(Icons.photo_camera_outlined),
            label: const Text('Handy-Kamera'),
          ),
          TextButton(
            onPressed: _shooting
                ? null
                : () {
                    _date = null;
                    _noDate = true;
                    _goTo(_Step.form);
                  },
            child: const Text('Ohne MHD'),
          ),
        ],
      );

  Widget _confirmDate() {
    final theme = Theme.of(context);
    final capture = _capture!;
    final reading = capture.reading;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (capture.preview != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  height: 110,
                  child: Image.memory(capture.preview!, fit: BoxFit.contain, cacheWidth: 900),
                ),
              ),
            const SizedBox(height: 12),
            if (reading != null) ...[
              Text('Erkanntes Datum', textAlign: TextAlign.center, style: theme.textTheme.labelLarge),
              Text(formatDate(reading.date), textAlign: TextAlign.center, style: theme.textTheme.headlineMedium),
              if (reading.monthOnly)
                const Text(
                  'Nur Monat und Jahr gelesen, deshalb gilt der letzte Tag. Steht auf der Packung auch ein Tag? '
                  'Dann bitte neu aufnehmen.',
                  textAlign: TextAlign.center,
                ),
              if (daysUntil(reading.date) <= 0)
                Text(expiryText(reading.date),
                    textAlign: TextAlign.center, style: TextStyle(color: theme.colorScheme.error)),
              if (reading.maybeMade == MaybeMade.likely)
                const Text(
                  'Ist das vielleicht das Herstelldatum? Dann bitte das MHD neu aufnehmen.',
                  textAlign: TextAlign.center,
                ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => _acceptDate(reading.date),
                icon: const Icon(Icons.check),
                label: const Text('Übernehmen'),
              ),
            ] else
              Text('Kein Datum erkannt.', textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _retakeDate,
              icon: const Icon(Icons.replay),
              label: const Text('Neu aufnehmen'),
            ),
            _dateAlternatives(),
            if (_debug) SelectableText('OCR: ${capture.text}'),
          ],
        ),
      ),
    );
  }

  List<Widget> _form() {
    const gap = SizedBox(height: 16);
    return [
      TextField(
        controller: _ean,
        // Nur lesbar statt gesperrt, damit die Schrift gut erkennbar bleibt.
        readOnly: _step != _Step.barcode,
        canRequestFocus: _step == _Step.barcode,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(14)],
        onSubmitted: (_) => _submitEan(),
        decoration: InputDecoration(
          labelText: _step == _Step.barcode ? 'EAN von Hand eingeben' : 'EAN',
          border: const OutlineInputBorder(),
          suffixIcon: _step == _Step.barcode
              ? IconButton(tooltip: 'EAN suchen', onPressed: _submitEan, icon: const Icon(Icons.search))
              : null,
        ),
      ),
      if (_done != null) ...[gap, MessageBox(_done!, ok: true)],
      if (_error != null) ...[gap, MessageBox(_error!)],
      if (_lookup == _Lookup.failed)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _busy ? null : _lookUp,
            icon: const Icon(Icons.refresh),
            label: const Text('Produkt erneut suchen'),
          ),
        ),
      if (_lookup == _Lookup.loading) ...[gap, const Center(child: CircularProgressIndicator())],
      if (_lookup != _Lookup.none && _lookup != _Lookup.loading) ...[
        gap,
        if (_mode == _Mode.stockIn) ..._stockInFields(gap) else ..._stockOutFields(gap),
      ],
    ];
  }

  List<Widget> _stockInFields(Widget gap) => [
        if (_lookup != _Lookup.known) ...[
          TextField(
            controller: _brand,
            readOnly: _productId != null || _busy,
            canRequestFocus: _productId == null,
            maxLength: 255,
            decoration: const InputDecoration(
              labelText: 'Marke',
              counterText: '',
              border: OutlineInputBorder(),
            ),
          ),
          gap,
        ],
        TextField(
          controller: _name,
          readOnly: _productId != null || _busy,
          canRequestFocus: _productId == null,
          maxLength: _productId == null ? 255 : null,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'Produkt',
            counterText: '',
            helperText: switch (_lookup) {
              _Lookup.known => 'Bekannt, aktuell ${_product?.stock ?? 0} im Bestand',
              _Lookup.suggestion => 'Neu. Vorschlag von Open Food Facts, bitte prüfen',
              _Lookup.unknown => 'Neues Produkt, bitte Namen eingeben',
              _ => null,
            },
            border: const OutlineInputBorder(),
          ),
        ),
        gap,
        if (_step == _Step.form) ...[
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _pickDate,
                  icon: const Icon(Icons.event),
                  label: Text(_date == null ? 'Ohne MHD' : 'MHD ${formatDate(_date!)}'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'MHD neu aufnehmen',
                onPressed: _busy ? null : _retakeDate,
                icon: const Icon(Icons.camera_alt),
              ),
            ],
          ),
          gap,
        ],
        _quantityRow(1000),
        gap,
        Row(
          children: [
            Expanded(
              child: InputDecorator(
                decoration: const InputDecoration(labelText: 'Lagerort', border: OutlineInputBorder()),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: _locationId,
                    isDense: true,
                    isExpanded: true,
                    hint: Text(_locations.isEmpty ? 'Keine vorhanden' : 'Bitte wählen'),
                    items: [for (final l in _locations) DropdownMenuItem(value: l.id, child: Text(l.name))],
                    onChanged: _busy ? null : (v) => setState(() => _locationId = v),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              tooltip: 'Lagerort hinzufügen',
              onPressed: _busy ? null : _addLocation,
              icon: const Icon(Icons.add_location_alt),
            ),
          ],
        ),
      ];

  List<Widget> _stockOutFields(Widget gap) {
    if (_lookup == _Lookup.failed) return const [];
    final theme = Theme.of(context);
    if (_entries.isEmpty) {
      return [
        if (_name.text.isNotEmpty) Text(_name.text, style: theme.textTheme.titleLarge),
        const Text('Dieses Produkt ist aktuell nicht eingelagert.'),
        gap,
        FilledButton.tonal(onPressed: _reset, child: const Text('Nächstes Produkt')),
      ];
    }
    final places = {for (final l in _locations) l.id: l.name};
    return [
      Text(_name.text, style: theme.textTheme.titleLarge),
      Text('$_available ${_entries.first.unit} im Bestand'),
      if (_reopenUntil != null) ...[
        gap,
        const MessageBox('Ein Stück ist entnommen, aber noch nicht mit neuem MHD zurückgebucht. Bitte „Abschließen“ antippen.'),
      ],
      gap,
      _quantityRow(_available),
      gap,
      Text('Zuerst entnehmen', style: theme.textTheme.labelLarge),
      for (final (entry, quantity) in fefoPlan(_entries, _quantity))
        ListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text('$quantity × ${expiryText(entry.expirationDate)}'),
          subtitle: places[entry.storageLocationId] == null ? null : Text(places[entry.storageLocationId]!),
        ),
    ];
  }

  Widget _quantityRow(int max) => Row(
        children: [
          const Expanded(child: Text('Menge')),
          QuantityStepper(value: _quantity, max: max, onChanged: (v) => setState(() => _quantity = v)),
        ],
      );

  Widget _actions() {
    if (_mode == _Mode.stockOut && _entries.isEmpty) return const SizedBox.shrink();
    Widget button(String label, IconData icon, Color color, VoidCallback? onPressed) => FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(52),
          ),
          onPressed: onPressed,
          icon: _busy ? const SmallSpinner() : Icon(icon),
          label: Text(label),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: _mode == _Mode.stockIn
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_lookup != _Lookup.loading && _missing.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('Es fehlt noch: ${_missing.join(', ')}'),
                  ),
                button('Einlagern', Icons.south, Colors.green.shade700, _canStore ? _store : null),
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: _canTake ? _open : null,
                    child: Text(_reopenUntil == null ? 'Geöffnet' : 'Abschließen'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: button('Auslagern', Icons.north, Colors.orange.shade900, _canTake && _reopenUntil == null ? _take : null),
                ),
              ],
            ),
    );
  }
}
