import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../core/app_language.dart';
import '../models/brand.dart';
import '../models/inventory_entry.dart';
import '../models/package_size.dart';
import '../models/pending_booking.dart';
import '../models/scan_result.dart';
import '../models/storage_location.dart';
import '../scan/barcode_vote.dart';
import '../scan/date_parser.dart' show MaybeMade;
import '../scan/fefo.dart';
import '../scan/scan_engine.dart';
import '../services/api_config.dart';
import '../services/auth_service.dart';
import '../services/foodstock_api_client.dart';
import '../services/inventory_service.dart';
import '../services/offline_cache.dart';
import '../services/outbox.dart';
import '../services/product_service.dart';
import '../services/public_images.dart';
import '../services/public_products.dart';
import '../services/scan_service.dart';
import '../services/server_version.dart';
import '../services/storage_location_service.dart';
import 'crop_photo_page.dart';
import 'link_barcode_page.dart';
import 'widgets/admin_only.dart';
import 'widgets/camera_pane.dart';
import 'widgets/dialogs.dart';
import 'widgets/package_question.dart';
import 'widgets/product_barcodes.dart' show sizeText;
import 'widgets/product_image.dart';
import 'widgets/product_image_section.dart' show photoProblem, takeProductPhoto;
import 'widgets/public_picture.dart';
import 'widgets/server_address.dart';
import 'widgets/tab_loader.dart' show dateEntryMode, daysUntil, expiryText, formatDate, packageText;
import 'widgets/waiting_bookings.dart';
import 'widgets/waiting_images.dart';

enum _Mode { stockIn, stockOut }

/// Barcode → MHD → Datum bestätigen → Formular. Auslagern überspringt das MHD.
/// Bei mehreren Barcodes im Bild kommt vorher die Auswahl.
enum _Step { barcode, choose, date, confirmDate, form }

/// Woher das Bild zu einem neuen Produkt kommt.
enum _Picture { public, photo, none }

enum _Lookup { none, loading, known, suggestion, unknown, failed }

/// Was Open Food Facts zum Barcode sagt, wenn die App dort ohne den Server selbst nachfragt.
enum _Public { none, searching, found, unknown, unreachable }

/// Ein- und Auslagern.
class ScanPage extends StatefulWidget {
  final bool active;
  final VoidCallback onNavigateToHome;

  /// Nur für Tests.
  final ScanEngine? engine;
  const ScanPage({super.key, required this.active, required this.onNavigateToHome, this.engine});

  /// Der Gerätetest startet die ganze App und ersetzt hier das Kamerabild.
  @visibleForTesting
  static ScanEngine Function() createEngine = ScanEngine.new;

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> with WidgetsBindingObserver {
  static const _hintAfter = Duration(seconds: 6);

  /// War der Server zuletzt nicht da, bekommt er so lange Zeit, bevor die App selbst bei Open Food
  /// Facts fragt. Antwortet er doch, fragt nur er.
  static const _serverFirst = Duration(seconds: 2);

  late final ScanEngine _engine = widget.engine ?? ScanPage.createEngine();
  final _scan = ScanService();
  final _inventory = InventoryService();
  final _outbox = Outbox();
  final _api = FoodStockApiClient();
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
  _Public _public = _Public.none;
  int _run = 0; // Zählt je Artikel hoch, verspätete Antworten werden verworfen.

  ProductSuggestion? _product;

  /// Aus der Produktliste entfernt. Der Server kennt es trotzdem noch.
  bool get _removed => _lookup == _Lookup.known && !(_product?.active ?? true);

  int _stock = 0; // im Bestand, samt wartender Buchungen
  int _quantity = 1;
  bool _quantityChosen = false; // dann ändert sie kein Vorschlag mehr
  bool _byHand = false; // in Stück gewählt, nicht in ganzen Packungen

  /// Stück pro Packung: was beim Produkt eingetragen ist, samt wartender
  /// Buchungen, was der Nutzer hier gewählt hat und was ihm vorgeschlagen wird.
  int _savedSize = 1;
  int? _chosenSize, _sizeHint;
  int get _size => (_canSetSize ? _chosenSize : null) ?? _savedSize;
  bool get _canSetSize =>
      _lookup == _Lookup.known ? ServerVersion.canChangePackageSize : ServerVersion.hasPackageSize;

  /// Bei einem neuen Produkt steht die Packungsgröße nirgends, also wird gefragt. Auch
  /// wenn der Server nicht antwortet: Was das Handy nicht kennt, ist fast immer neu, und
  /// die Menge hängt davon ab. Kennt der Server es doch, behält es seine Packungsgröße.
  bool get _asksForSize =>
      _mode == _Mode.stockIn &&
      (_lookup == _Lookup.suggestion || _lookup == _Lookup.unknown || _lookup == _Lookup.failed) &&
      _canSetSize &&
      _chosenSize == null &&
      _savedSize == 1;

  /// Bild zu einem neuen Produkt: eigenes Foto und was gewählt ist.
  Uint8List? _photo;
  Uint8List? _wholePhoto; // vor dem Zuschneiden
  _Picture? _chosenPicture;
  bool get _hasPublicPicture => _lookup != _Lookup.known && (_product?.remoteImageUrl ?? '').isNotEmpty;
  _Picture get _picture => !_asksForPicture
      ? _Picture.none
      : _chosenPicture ?? (_hasPublicPicture ? _Picture.public : _Picture.none);

  /// Bilder nimmt der Server erst ab 1.0.4 und nur von Administratoren. Ist das
  /// Produkt inzwischen doch bekannt, soll ein schon gemachtes Foto nicht verfallen.
  bool get _asksForPicture =>
      AuthService.isProbablyAdmin &&
      ServerVersion.isRecent &&
      (_lookup != _Lookup.known || _photo != null && _product?.imageVersion == null);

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
  bool _placeChosen = false; // Für diesen Artikel von Hand gewählt, dann gilt das vor seinem üblichen.

  /// null, solange sie nicht geladen sind. Dann wird nicht gebucht, sonst
  /// ginge der Lagerort stillschweigend verloren.
  List<StorageLocation>? _locations;
  bool _hasLocation(int? id) => _locations?.any((l) => l.id == id) ?? false;

  /// Chargen beim Auslagern, wartende Buchungen sind schon eingerechnet.
  List<InventoryEntry> _entries = [];

  /// Nummer der von Hand gewählten Packung, sonst gilt die zuerst ablaufende.
  int? _packageId;
  InventoryEntry? get _package => _entries.where((e) => e.id == _packageId).firstOrNull;

  /// Wann der Server den angezeigten Bestand zuletzt genannt hat. [_asOf] ist
  /// nur gesetzt, wenn er gerade nicht antwortet.
  DateTime? _seen, _asOf;

  String? _error;

  /// Bestätigung der letzten Buchung. Steht auf der Seite statt in einer
  /// Snackbar, die beim nächsten Artikel den Knopf verdecken würde. [_queued]
  /// gilt statt [_done], wenn sie nur auf dem Handy gespeichert ist, und steht
  /// oben bei der Anzahl wartender Buchungen.
  String? _done, _queued;
  (PendingBooking, String)? _late; // die Buchung zu [_queued] und ihre Bestätigung

  /// „Geöffnet“ ist erst zur Hälfte gebucht: die Buchung, ihre Bestätigung und
  /// die Meldung dazu in [_error].
  (PendingBooking, String, String)? _half;
  bool _busy = false;
  bool _shooting = false;
  bool _showDateHint = false;
  bool _debug = false;
  Timer? _hintTimer, _publicTimer;

  bool _foreground = true;
  bool _phoneCamera = false; // oder etwas anderes verdeckt die Seite
  late final AppLifecycleListener _lifecycle;

  // Eine Buchung behält ihre ID, bis sie bestätigt ist oder sich ihr Inhalt ändert.
  final _operationIds = <String, String>{};
  String _operationId(String booking) => _operationIds.putIfAbsent(booking, const Uuid().v4);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lifecycle = AppLifecycleListener(onResume: _refresh);
    _outbox.changed.addListener(_lateSent);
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

  /// Mit großer Schrift lässt die Bildschirmtastatur für den Hinweis am Knopf keinen Platz.
  bool _typing = false;

  @override
  void didChangeMetrics() {
    final typing = View.of(context).viewInsets.bottom > 0;
    if (typing != _typing) setState(() => _typing = typing);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _lifecycle.dispose();
    _outbox.changed.removeListener(_lateSent);
    _hintTimer?.cancel();
    _publicTimer?.cancel();
    _engine.dispose();
    _ean.dispose();
    _name.dispose();
    _brand.dispose();
    super.dispose();
  }

  void _activated() {
    _syncCamera();
    _loadLocations();
    ServerVersion.load();
    SharedPreferences.getInstance().then((prefs) {
      if (mounted) setState(() => _debug = prefs.getBool('show_ocr_debug') ?? false);
    });
  }

  void _lateSent() {
    if (_half case (final booking, final done, final message)? when !_outbox.waiting.contains(booking)) {
      setState(() {
        _half = null;
        if (_error == message) _error = null;
        if (booking.sent) _done = l10n.sentMeanwhile(what: _confirmed(booking, done));
      });
    }
    final (booking, done) = _late ?? (null, '');
    if (booking == null || (_outbox.waiting.contains(booking) && !booking.rejected)) return;
    setState(() {
      _queued = _late = null;
      if (!booking.sent) return; // Abgelehnt steht es oben, verworfen hat sie der Nutzer selbst.
      _done = _outbox.waiting.isEmpty
          ? l10n.allWaitingSent
          : l10n.sentMeanwhile(what: _confirmed(booking, done));
    });
  }

  /// Nach der Frage zum Minus zählt, was der Server verrechnet hat, nicht die Vorschau.
  static String _confirmed(PendingBooking b, String done) =>
      b.alreadyTaken == null || b.stock == null ? done : l10n.confirmedStock(what: done, n: b.stock!);

  /// Nach der Rückkehr in die App kann der Bestand ein anderer sein. Eingaben
  /// bleiben stehen.
  void _refresh() {
    if (!widget.active) return;
    _loadLocations();
    if (!_busy && (_lookup == _Lookup.known || _lookup == _Lookup.failed)) _lookUp(quiet: true);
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
    _publicTimer?.cancel();
    _operationIds.clear();
    setState(() {
      _mode = mode ?? _mode;
      _lookup = _Lookup.none;
      _public = _Public.none;
      _product = null;
      _quantity = 1;
      _quantityChosen = false;
      _byHand = false;
      _savedSize = 1;
      _chosenSize = _sizeHint = null;
      _photo = _wholePhoto = _chosenPicture = null;
      _stock = 0;
      _date = null;
      _noDate = false;
      _capture = null;
      _choices = [];
      _entries = [];
      _packageId = null;
      _asOf = null;
      _error = null;
      _done = _queued = _late = _half = null;
      _busy = false;
      _shooting = false;
      _placeChosen = false;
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

  /// Mehrere Barcodes, aber weder angetippt noch einen in die Mitte gehalten: nicht raten, sondern fragen.
  void _severalBarcodes(List<BarcodeHit> hits) {
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    _reset();
    _choices = nameByPosition(hits);
    _choiceNames.clear();
    _goTo(_Step.choose);
    final run = _run;
    for (final hit in hits) {
      _nameOf(hit.value).then((name) {
        if (mounted && run == _run) setState(() => _choiceNames[hit.value] = name);
      });
    }
  }

  Future<String> _nameOf(String code) async {
    final known = _api.reachable ? null : await _findOffline(code);
    try {
      final result = known == null ? await _scan.lookup(code) : null;
      final product = known?.$1 ?? result?.product ?? result?.suggestion;
      final name = product?.name ?? '';
      return name.isEmpty ? l10n.unknownProduct : brandedName(name, product?.manufacturer);
    } on FoodStockApiException {
      final product = (await _findOffline(code))?.$1;
      return product == null ? l10n.nameNotAvailable : brandedName(product.name ?? '', product.manufacturer);
    }
  }

  void _submitEan() {
    FocusScope.of(context).unfocus();
    final code = _ean.text.trim();
    if (code.length < 4) {
      setState(() => _error = l10n.eanTooShort);
      return;
    }
    _barcodeFound(code);
  }

  /// Mit [quiet] bleibt das Formular beim Suchen stehen.
  Future<void> _lookUp({bool quiet = false}) async {
    final run = _run, code = _ean.text;
    if (!quiet) {
      setState(() {
        _lookup = _Lookup.loading;
        if (_public == _Public.unreachable) _public = _Public.none;
        _asOf = null;
        _error = null;
      });
    }
    // Ohne Verbindung dauert die Anfrage bis zum Zeitlimit. Gleich zeigen, was
    // auf dem Handy bekannt ist, und nebenher trotzdem nachfragen.
    if (!_api.reachable) await _showOffline(run);
    try {
      // Erst senden, was zu diesem Artikel wartet, sonst fehlt es im Bestand.
      final before = _outbox.waiting.isEmpty ? null : (await OfflineCache.find(code))?.$1;
      if (_waitingFor(code, before).isNotEmpty) {
        await _outbox.flush();
        if (!_api.reachable) await _showOffline(run);
      }
      // Nebenher, damit es beim Einlagern nicht bremst. Vielleicht ist der Server inzwischen neuer.
      final version =
          _mode == _Mode.stockOut || !ServerVersion.hasSeveralBarcodes ? ServerVersion.refresh() : null;
      final result = await _scan.lookup(code);
      final id = result.product?.id;
      // Vor der Rückfrage zum Minus und der nach der Packungsgröße muss klar sein,
      // ob der Server die Antwort beachtet.
      if (version == null && (result.product?.stock ?? -1) < 0) await ServerVersion.refresh();
      final entries =
          _mode == _Mode.stockOut && id != null ? await _inventory.getInventoryForProduct(id) : <InventoryEntry>[];
      await version;
      if (!mounted || run != _run || _busy) return;
      _seen = DateTime.now();
      // Weiß der Server nichts, gilt weiter, was die App selbst gefunden hat.
      final suggestion = result.suggestion ?? (_public == _Public.found ? _product : null);
      setState(() => _apply(result.product ?? suggestion, entries,
          known: id != null,
          size: result.packageSize ?? result.product?.packageSize,
          sizeHint: result.packageSizeHint ?? suggestion?.packageSize));
      // Schon während der Suche nach dem MHD, dann ist es im Formular gleich zu sehen.
      if (_mode == _Mode.stockIn && _asksForPicture && _hasPublicPicture) {
        PublicImages.load(_product!.remoteImageUrl!).ignore();
      }
      if (result.product case final product?) await OfflineCache.remember(product);
      if (_locations == null) await _loadLocations();
    } on FoodStockApiException catch (e) {
      if (!mounted || run != _run || _busy) return;
      if (e.isOffline) return _showOffline(run, e.message);
      setState(() {
        if (_lookup != _Lookup.known) _lookup = _Lookup.failed;
        _error = e.message;
      });
    }
  }

  /// Zeigt, was auf dem Handy bekannt ist. Steht es schon da, ändert sich nichts.
  Future<void> _showOffline(int run, [String? message]) async {
    final found = await _findOffline(_ean.text);
    if (!mounted || run != _run || _busy || _asOf != null) return;
    setState(() {
      if (found == null) {
        if (_lookup == _Lookup.known) {
          _asOf = _seen;
          return;
        }
        _lookup = _Lookup.failed;
        if (_public == _Public.none) _error = message ?? l10n.serverOffline;
      } else {
        _apply(found.$1, found.$2, known: true, size: found.$1.sizeOf(_ean.text), asOf: found.$3);
      }
    });
    if (found != null || _lookup != _Lookup.failed) return;
    // Ohne [message] ist der Server in diesem Anlauf noch nicht gefragt.
    _publicTimer?.cancel();
    if (message != null) return _askPublic(run);
    _publicTimer = Timer(_serverFirst, () {
      if (!_api.reachable) _askPublic(run);
    });
  }

  /// Sucht ein neues Produkt selbst bei Open Food Facts. Nur beim Einlagern, und nur, solange
  /// der Server nicht antwortet und das Handy den Barcode nicht kennt.
  Future<void> _askPublic(int run) async {
    bool outdated() => !mounted || run != _run || _lookup != _Lookup.failed || _busy;
    final code = _ean.text, asked = _public != _Public.none && _public != _Public.unreachable;
    if (outdated() || asked || _mode != _Mode.stockIn || !PublicProducts.isBarcode(code)) return;
    setState(() {
      _public = _Public.searching;
      _error = null;
    });
    ProductSuggestion? found;
    var answer = _Public.unreachable;
    try {
      found = await PublicProducts.find(code);
      answer = found == null ? _Public.unknown : _Public.found;
    } catch (e) {
      debugPrint('Open Food Facts nicht erreichbar: $e');
    }
    if (!mounted || run != _run) return;
    setState(() {
      // Inzwischen hat der Server geantwortet, oder es wird schon gebucht.
      _public = outdated() ? _Public.none : answer;
      if (_public != _Public.found) return;
      _product = found;
      _sizeHint = found!.packageSize;
      if (_name.text.trim().isEmpty) _name.text = found.name ?? '';
      if (_brand.text.trim().isEmpty) _brand.text = firstEntry(found.manufacturer) ?? '';
    });
    if (_public == _Public.found && _asksForPicture && _hasPublicPicture) {
      PublicImages.load(found!.remoteImageUrl!).ignore();
    }
  }

  String? get _publicNote => switch (_public) {
        _Public.none => null,
        _Public.searching => l10n.publicSearching,
        _Public.found => l10n.publicFound,
        _Public.unknown => l10n.publicUnknown,
        _Public.unreachable => l10n.publicUnreachable,
      };

  /// Der gemerkte Stand des Servers oder ein Produkt, das selbst noch wartet.
  Future<(ProductSuggestion, List<InventoryEntry>, DateTime)?> _findOffline(String code) async {
    final known = await OfflineCache.find(code);
    if (known != null) return known;
    final own = _waitingFor(code).firstOrNull;
    if (own == null) return null;
    final product = ProductSuggestion(
        id: own.productId,
        name: own.name,
        manufacturer: own.brand,
        defaultStorageLocationId: own.locationId,
        packageSize: own.packageSize);
    return (product, const <InventoryEntry>[], own.createdAt);
  }

  /// Was für den Artikel mit diesem Barcode wartet, auch über andere Barcodes von [product].
  List<PendingBooking> _waitingFor(String code, [ProductSuggestion? product]) =>
      [for (final b in _outbox.waiting) if (!b.rejected && b.isFor(product?.id, [code, ...?product?.barcodes])) b];

  /// [size] ist die Packungsgröße zum gescannten Barcode, nicht die vom Hauptbarcode.
  void _apply(ProductSuggestion? product, List<InventoryEntry> entries,
      {required bool known, int? size, DateTime? asOf, int? sizeHint}) {
    final again = _lookup == _Lookup.known;
    final waiting = _waitingFor(_ean.text, product);
    _product = product;
    _public = _Public.none;
    _entries = stockAfter(entries, waiting);
    final lost = _packageId != null && (_package == null || !ServerVersion.isRecent);
    if (lost) _packageId = null;
    if (_mode == _Mode.stockOut && _quantity > _available && _entries.isNotEmpty) _quantity = _available;
    _asOf = asOf;
    _error = lost ? '${l10n.packageNotAvailable} $_firstAgain' : null;
    final stock = product?.stock ?? 0;
    // Auf dem Handy sind die Packungen neuer als die Produkte. Ein Minus steht aber nur dort.
    final server = asOf == null
        ? stock
        : entries.isEmpty
            ? min(0, stock)
            : entries.fold(0, (sum, e) => sum + e.quantity);
    _stock = waiting.fold(server, (sum, b) => b.applyTo(sum));
    final name = product?.name ?? '';
    _lookup = known
        ? _Lookup.known
        : name.isNotEmpty
            ? _Lookup.suggestion
            : _Lookup.unknown;
    if (known) {
      _name.text = brandedName(name, product?.manufacturer);
      _brand.clear();
    } else {
      if (_name.text.trim().isEmpty) _name.text = name;
      if (_brand.text.trim().isEmpty) _brand.text = firstEntry(product?.manufacturer) ?? '';
    }
    final chosen = waiting.where((b) => b.barcode == _ean.text).map((b) => b.packageSize).nonNulls.lastOrNull;
    _savedSize = chosen ?? (known ? size : null) ?? 1;
    _sizeHint = sizeHint;
    if (known && !again && _chosenSize == 1 && _savedSize > 1) {
      // Die 1 galt einem Produkt, das neu schien. Am bekannten soll sie nichts ändern.
      _chosenSize = null;
      _quantity = quantityForSize(_quantity, from: 1, to: _savedSize, byHand: _byHand);
    }
    if (_mode == _Mode.stockIn && !_quantityChosen) _quantity = _size;
    if (again || _placeChosen && _hasLocation(_locationId)) return;
    final standard = product?.defaultStorageLocationId;
    if (_hasLocation(standard)) _locationId = standard;
  }

  /// Ein unbekannter Barcode kann auf einer anderen Packung eines vorhandenen Produkts
  /// stehen. Nur wenn der Server geantwortet hat, ist er wirklich unbekannt.
  bool get _canLink =>
      ServerVersion.hasSeveralBarcodes && (_lookup == _Lookup.suggestion || _lookup == _Lookup.unknown);

  Widget _linkButton() => Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: _busy || _phoneCamera ? null : _link,
          icon: const Icon(Icons.link),
          label: Text(l10n.linkToProduct),
        ),
      );

  /// Danach geht es mit dem bekannten Produkt weiter, das MHD bleibt stehen.
  Future<void> _link() async {
    if (_phoneCamera) return; // Zweimal getippt, bevor der Knopf gesperrt war.
    final run = _run;
    setState(() => _phoneCamera = true); // Hinter der Auswahl bleibt die Kamera aus.
    _syncCamera();
    final size = await Navigator.push(
        context,
        MaterialPageRoute<int>(
            builder: (_) => LinkBarcodePage(barcode: _ean.text, size: _chosenSize, suggestion: _sizeHint)));
    _phoneCamera = false;
    if (!mounted) return;
    final linked = size != null && run == _run;
    setState(() {
      if (!linked) return;
      _operationIds.clear();
      if (_quantityChosen) _quantity = quantityForSize(_quantity, from: _size, to: size, byHand: _byHand);
      _chosenSize = null;
    });
    _syncCamera();
    if (linked) await _lookUp();
  }

  /// Nur für Administratoren.
  Future<void> _restore() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      await ProductService().restore(_product!.id!, _product!.name ?? '');
      _product = ProductSuggestion.fromJson({..._product!.toJson(), 'active': true});
      _done = l10n.isBackShort(name: _title);
      await OfflineCache.remember(_product!);
    } on FoodStockApiException catch (e) {
      error = e.message;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  Future<void> _loadLocations() async {
    if (_locations == null && !_api.reachable) _setLocations((await OfflineCache.readLocations())?.$1);
    try {
      _setLocations(await _locationService.getLocations());
    } on FoodStockApiException catch (e) {
      if (_locations == null) _setLocations((await OfflineCache.readLocations())?.$1);
      if (mounted && _locations == null) setState(() => _error = l10n.locationsNotLoaded(message: e.message));
    }
  }

  void _setLocations(List<StorageLocation>? locations) {
    if (!mounted || locations == null) return;
    setState(() {
      _locations = locations;
      if (!_hasLocation(_locationId)) _locationId = null;
      final standard = _product?.defaultStorageLocationId;
      if (_locationId == null && _hasLocation(standard)) _locationId = standard;
    });
  }

  void _choosePlace(int? id) {
    _locationId = id;
    _placeChosen = true;
  }

  Future<void> _addLocation() async {
    final name = await askForName(context, title: l10n.newLocation);
    if (name == null) return;
    try {
      final created = await _locationService.create(name);
      await _loadLocations();
      if (mounted) setState(() => _choosePlace(created.id));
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
      if (mounted) _error = l10n.cameraNoImage;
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
        final file = File(photo.path);
        try {
          final read = await _engine.readDateFromPhoto(photo.path);
          capture = DateCapture(reading: read.reading, text: read.text, preview: await file.readAsBytes());
        } finally {
          await file.delete(); // MHD-Fotos werden nicht aufbewahrt.
        }
      }
    } catch (e) {
      if (mounted) _error = l10n.photoNotRead(error: e);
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

  /// Foto vom neuen Produkt, mit der Kamera-App wie auf der Produktseite.
  Future<void> _takePicture() async {
    if (_phoneCamera) return; // Zweimal getippt, bevor der Knopf gesperrt war.
    final run = _run;
    // Im Formular ist die Kamera der App schon aus, und so bleibt sie es auch.
    setState(() {
      _phoneCamera = true;
      _error = null;
    });
    Uint8List? photo;
    String? error;
    try {
      photo = await takeProductPhoto();
    } catch (e) {
      error = photoProblem(e) ?? l10n.photoFailed(error: e);
    }
    _phoneCamera = false;
    if (!mounted) return;
    setState(() {
      if (run != _run) return;
      _error = error ?? _error;
      if (photo == null) return;
      _photo = _wholePhoto = photo;
      _chosenPicture = _Picture.photo;
    });
    _syncCamera();
  }

  Future<void> _cropPicture() async {
    final run = _run, cut = await cropPhoto(context, _wholePhoto!);
    if (cut != null && mounted && run == _run) setState(() => _photo = cut);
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
      initialEntryMode: dateEntryMode,
      helpText: l10n.bestBeforeDate,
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
      !_phoneCamera &&
      _lookup != _Lookup.loading &&
      _lookup != _Lookup.none &&
      _missing.isEmpty;

  /// Was vor dem Einlagern noch fehlt, in Worten für den Hinweis am Knopf.
  List<String> get _missing => [
        if (_removed) l10n.missingRestore,
        if (_name.text.trim().isEmpty) l10n.missingName,
        if (_date == null && !_noDate) l10n.missingDate,
        if (_asksForSize) l10n.missingSize,
        if (_locations == null)
          l10n.missingLocations
        else if (_locationId == null && _locations!.isNotEmpty)
          l10n.missingLocation,
      ];

  int get _inStock => _entries.fold(0, (sum, e) => sum + e.quantity);

  /// So viel lässt sich mit einer Buchung entnehmen.
  int get _available => _package?.quantity ?? _inStock;

  /// Was „Auslagern“ entnimmt.
  List<(InventoryEntry, int)> get _plan => _package == null ? fefoPlan(_entries, _quantity) : [(_package!, _quantity)];

  /// Nur wenn die Packungen sich unterscheiden und der Server die Wahl beachtet.
  bool get _canChoosePackage =>
      _package != null ||
      ServerVersion.isRecent &&
          _entries.any((e) => e.isStored) &&
          {for (final e in _entries) (e.expirationDate, e.storageLocationId)}.length > 1;

  static String get _firstAgain => l10n.firstAgain;

  Map<int, String> get _places => {for (final l in _locations ?? const <StorageLocation>[]) l.id: l.name};

  Future<void> _choosePackage() async {
    final run = _run;
    final chosen = await askForPackage(context, _entries, _places, current: _packageId);
    if (chosen == null || !mounted || run != _run) return;
    setState(() {
      _packageId = chosen == firstToExpire ? null : chosen;
      _error = null;
      if (_quantity > _available) _quantity = _available;
    });
  }

  bool get _canTake => !_busy && _lookup == _Lookup.known && _quantity <= _available;

  /// Der Server bestätigt die Buchung, oder sie wartet auf dem Handy. Lehnt er
  /// sie ab, bleiben alle Eingaben stehen.
  Future<void> _book(PendingBooking booking, String done) async {
    if (_busy) return; // Zweimal getippt, bevor der Knopf gesperrt war.
    final run = _run;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await _outbox.book(booking);
      if (!mounted) return;
      _reset();
      setState(() {
        if (result == BookingResult.sent || !_outbox.waiting.contains(booking)) {
          _done = _confirmed(booking, done);
        } else if (booking.taken && booking.error != null) {
          // Nur bei „Geöffnet“: Die Entnahme ist gebucht und lässt sich nicht zurücknehmen.
          final message = l10n.openedHalf(title: booking.title, error: booking.error!);
          _error = message;
          _half = (booking, done, message);
        } else {
          _late = (booking, done);
          final already = booking.alreadyTaken ?? 0;
          _queued = [
            '${[done, if (already > 0) l10n.alreadyTaken(n: already)].join(', ')}.',
            _outbox.isBlocked(booking) ? l10n.queuedBehindRefused : l10n.queuedLater,
            if (booking.error case final error?) l10n.reasonIs(reason: error),
          ].join(' ');
        }
      });
    } on FoodStockApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.isOffline ? l10n.inputKept(message: e.message) : e.message;
      });
      if (booking.inventoryId == null || (e.statusCode != 404 && e.statusCode != 409)) return;
      // Der gezeigte Bestand stimmt nicht mehr. Der Grund bleibt beim Neuladen stehen.
      await _lookUp(quiet: true);
      if (!mounted || run != _run) return;
      setState(() => _error = [e.message, if (_packageId == null) _firstAgain].join('\n'));
    }
  }

  PendingBooking _booking(
      {String? takeId, String? addId, int? quantity, DateTime? until, int? alreadyTaken, int? locationId}) {
    final known = _lookup == _Lookup.known, package = takeId == null ? null : _package;
    return PendingBooking(
      server: ApiConfig.baseUrl,
      createdAt: DateTime.now(),
      takeId: takeId,
      addId: addId,
      productId: known ? _product?.id : null,
      barcode: _ean.text,
      name: known ? _product?.name ?? '' : _name.text.trim(),
      brand: known ? _product?.manufacturer : _brand.text.trim(),
      category: known ? null : _product?.category,
      quantity: quantity ?? _quantity,
      packageSize: takeId != null || !_canSetSize || _chosenSize == _savedSize ? null : _chosenSize,
      inventoryId: package?.id,
      packageText: package == null ? null : packageText(package, _places[package.storageLocationId]),
      expirationDate: until,
      alreadyTaken: alreadyTaken,
      publicImage: takeId == null && _picture == _Picture.public,
      photoBytes: takeId == null && _picture == _Picture.photo ? _photo : null,
      locationId: locationId,
      locationName: _locations?.where((l) => l.id == locationId).firstOrNull?.name,
    );
  }

  /// So viel wurde mehr entnommen als eingelagert war. Nur dann ist zu klären,
  /// woraus. Stehen noch Packungen da, rechnet der Server nichts um.
  int get _missingStock =>
      ServerVersion.isRecent && _entries.isEmpty && (_product?.surplus ?? 0) == 0 ? max(0, -_stock) : 0;

  Future<void> _store() async {
    _quantityChosen = true; // Was jetzt dasteht, gilt, auch wenn hinter der Frage nachgeladen wird.
    final run = _run, missing = _missingStock, place = _locationId;
    int? already;
    if (missing > 0) {
      final fromHere = await askAlreadyTaken(context, missing: missing, quantity: _quantity);
      if (fromHere == null || !mounted || run != _run) return;
      // Hinter der Frage kann neu geladen worden sein. Zuerst der Lagerort, sonst gälte beim
      // zweiten Anlauf schon der übliche als gewählt.
      if (place != _locationId) {
        setState(() => _error = l10n.locationGone);
        return;
      }
      if (missing != _missingStock) return _store(); // Die Frage war eine andere.
      already = fromHere ? min(missing, _quantity) : 0;
    }
    await _book(
      _booking(
        addId: _operationId('add $_quantity $_date $_locationId $already'),
        until: _date,
        alreadyTaken: already,
        locationId: _locationId,
      ),
      l10n.storedDone(n: _quantity, title: _title),
    );
  }

  Future<void> _take() =>
      _book(_booking(takeId: _operationId('take $_quantity $_packageId')),
          l10n.takenOutDone(n: _quantity, title: _title));

  /// Geöffnet: ein Stück entnehmen und mit kürzerem MHD wieder einlagern.
  Future<void> _open() async {
    final source = _plan.first.$1, chosen = _packageId;
    final until = await askOpenedUntil(context, original: source.expirationDate);
    // Fällt die gewählte Packung beim Neuladen im Hintergrund weg, nicht aus einer anderen nehmen.
    if (until == null || !mounted || chosen != _packageId) return;
    await _book(
      _booking(
        takeId: _operationId('open-take $_packageId'),
        addId: _operationId('open-add $_packageId'),
        quantity: 1,
        until: until,
        locationId: source.storageLocationId,
      ),
      l10n.openedDone(title: _title, date: formatDate(until)),
    );
  }

  // ─── Oberfläche ──────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    return Scaffold(
      appBar: AppBar(
        // Neben „Neu beginnen“ ist je nach Sprache wenig Platz. Lieber kleiner als abgeschnitten.
        title: FittedBox(fit: BoxFit.scaleDown, child: Text(l10n.scan)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: l10n.toStart,
          onPressed: widget.onNavigateToHome,
        ),
        actions: [
          if (_step != _Step.barcode)
            // So groß wie der Titel daneben, den Flutter ebenso begrenzt. Sonst reicht der Platz nicht.
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.34,
              child: TextButton.icon(
                onPressed: _busy ? null : _reset,
                icon: const Icon(Icons.restart_alt),
                label: Text(l10n.startOver),
              ),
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
                      segments: [
                        ButtonSegment(value: _Mode.stockIn, label: Text(l10n.store), icon: const Icon(Icons.south)),
                        ButtonSegment(value: _Mode.stockOut, label: Text(l10n.takeOut), icon: const Icon(Icons.north)),
                      ],
                      selected: {_mode},
                      onSelectionChanged: _busy ? null : (s) => _reset(mode: s.first),
                    ),
                  ),
                  WaitingBookings(note: _queued),
                  const WaitingImages(),
                  if (_removed) _removedNote(),
                  if (_step == _Step.barcode)
                    SizedBox(
                      height: height * 0.46,
                      child: CameraPane(engine: _engine, label: l10n.holdBarcode),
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

  /// Steht oben, damit es schon auffällt, bevor das MHD aufgenommen ist.
  Widget _removedNote() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NoteBox(
              [
                l10n.removedFromList(name: _title),
                _mode == _Mode.stockIn
                    ? l10n.removedCannotStore
                    : l10n.removedCanTakeOut,
              ].join(' '),
              icon: Icons.visibility_off_outlined,
            ),
            AdminOnly(
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _busy ? null : _restore,
                  icon: const Icon(Icons.undo),
                  label: Text(l10n.restore),
                ),
              ),
            ),
          ],
        ),
      );

  Widget _chooseBarcode() {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.severalBarcodes(n: _choices.length), style: theme.textTheme.titleMedium),
            Text(l10n.whichItem),
            const SizedBox(height: 8),
            for (final (position, hit) in _choices)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_choiceNames[hit.value] ?? l10n.searchingName),
                subtitle: Text('$position, ${hit.value}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _barcodeFound(hit.value),
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _reset,
              icon: const Icon(Icons.replay),
              label: Text(l10n.scanAgain),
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
                DateHint.none => l10n.holdDate,
                DateHint.nearEdge => l10n.dateNearEdge,
                DateHint.sideways => l10n.dateSideways,
                DateHint.holdStill => l10n.dateHoldStill,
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
                Text(
                  l10n.noDateYet,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
              ],
              FilledButton.icon(
                onPressed: _shooting ? null : _shoot,
                icon: _shooting ? const SmallSpinner() : const Icon(Icons.camera_alt),
                label: Text(l10n.takeDatePhoto),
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
            label: Text(l10n.byHand),
          ),
          TextButton.icon(
            onPressed: _shooting ? null : _photoWithPhoneCamera,
            icon: const Icon(Icons.photo_camera_outlined),
            label: Text(l10n.phoneCamera),
          ),
          TextButton(
            onPressed: _shooting
                ? null
                : () {
                    _date = null;
                    _noDate = true;
                    _goTo(_Step.form);
                  },
            child: Text(l10n.withoutDate),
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
              Text(l10n.foundDate, textAlign: TextAlign.center, style: theme.textTheme.labelLarge),
              Text(formatDate(reading.date), textAlign: TextAlign.center, style: theme.textTheme.headlineMedium),
              if (reading.monthOnly)
                Text(
                  l10n.monthOnly,
                  textAlign: TextAlign.center,
                ),
              if (reading.yearAdded)
                Text(
                  l10n.yearAdded(year: reading.date.year),
                  textAlign: TextAlign.center,
                ),
              if (daysUntil(reading.date) <= 0)
                Text(expiryText(reading.date),
                    textAlign: TextAlign.center, style: TextStyle(color: theme.colorScheme.error)),
              if (reading.maybeMade == MaybeMade.likely)
                Text(
                  l10n.maybeMade,
                  textAlign: TextAlign.center,
                ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => _acceptDate(reading.date),
                icon: const Icon(Icons.check),
                label: Text(l10n.accept),
              ),
            ] else
              Text(l10n.noDateFound, textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _retakeDate,
              icon: const Icon(Icons.replay),
              label: Text(l10n.retake),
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
          labelText: _step == _Step.barcode ? l10n.eanByHand : 'EAN',
          border: const OutlineInputBorder(),
          suffixIcon: _step == _Step.barcode
              ? IconButton(tooltip: l10n.searchEan, onPressed: _submitEan, icon: const Icon(Icons.search))
              : null,
        ),
      ),
      if (_done != null) ...[gap, MessageBox(_done!, ok: true)],
      if (_asOf != null) ...[gap, NoteBox.asOf(_asOf!)],
      if (_publicNote case final note?) ...[gap, NoteBox(note)],
      if (_error != null) ...[gap, MessageBox(_error!)],
      if (_lookup == _Lookup.failed)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _busy ? null : _lookUp,
            icon: const Icon(Icons.refresh),
            label: Text(l10n.searchAgain),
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
            readOnly: _busy,
            maxLength: 255,
            decoration: InputDecoration(
              labelText: l10n.brand,
              counterText: '',
              border: const OutlineInputBorder(),
            ),
          ),
          gap,
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            if (_lookup == _Lookup.known) ProductImage(_product?.id, _product?.imageVersion, size: 56),
            Expanded(
              child: TextField(
                controller: _name,
                readOnly: _lookup == _Lookup.known || _busy,
                canRequestFocus: _lookup != _Lookup.known,
                maxLength: _lookup == _Lookup.known ? null : 255,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: l10n.product,
                  counterText: '',
                  helperText: switch (_lookup) {
                    _Lookup.known => _removed ? l10n.productRemoved(n: _stock) : l10n.productKnown(n: _stock),
                    _Lookup.suggestion => l10n.productSuggested,
                    _Lookup.unknown => l10n.productNew,
                    _ => _public == _Public.found ? l10n.productOfflineCheck : l10n.productOffline,
                  },
                  helperMaxLines: 3,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
          ],
        ),
        if (_canLink) _linkButton(),
        gap,
        if (_step == _Step.form) ...[
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _pickDate,
                  icon: const Icon(Icons.event),
                  label: Text(_date == null ? l10n.withoutDate : l10n.bestBeforeOn(date: formatDate(_date!))),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: l10n.retakeDate,
                onPressed: _busy ? null : _retakeDate,
                icon: const Icon(Icons.camera_alt),
              ),
            ],
          ),
          gap,
        ],
        // Die Menge kommt erst nach der Antwort: Mit ihr wird aus 1 eine ganze Packung, und
        // wer vorher für zwei Kartons 2 einstellt, hätte sonst 2 einzelne Stück.
        if (_asksForSize)
          PackageQuestion(
            suggestion: _sizeHint,
            enabled: !_busy,
            onAnswer: _setSize,
            onOther: _askSize,
          )
        else ...[
          _quantityRow(maxQuantity),
          ..._packageFields(),
        ],
        gap,
        Row(
          children: [
            Expanded(
              child: InputDecorator(
                decoration: InputDecoration(labelText: l10n.storageLocation, border: const OutlineInputBorder()),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: _locationId,
                    isDense: true,
                    isExpanded: true,
                    hint: Text(switch (_locations) {
                      null => l10n.notLoaded,
                      [] => l10n.noneAvailable,
                      _ => l10n.pleaseChoose,
                    }),
                    items: [
                      for (final l in _locations ?? const <StorageLocation>[])
                        DropdownMenuItem(value: l.id, child: Text(l.name)),
                    ],
                    onChanged: _busy ? null : (v) => setState(() => _choosePlace(v)),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (_locations == null)
              IconButton.filledTonal(
                tooltip: l10n.reloadLocations,
                onPressed: _busy ? null : _loadLocations,
                icon: const Icon(Icons.refresh),
              )
            else
              IconButton.filledTonal(
                tooltip: l10n.addLocation,
                onPressed: _busy ? null : _addLocation,
                icon: const Icon(Icons.add_location_alt),
              ),
          ],
        ),
        if (_step == _Step.form)
          ValueListenableBuilder(
            valueListenable: AuthService.user,
            builder: (_, _, _) => _asksForPicture ? _pictureField() : const SizedBox.shrink(),
          ),
      ];

  Widget _pictureField() {
    final enabled = !_busy && !_phoneCamera;
    // Zeilen statt Chips: Die brechen bei großer Schrift um, ein Chip schneidet ab.
    Widget option(_Picture picture, String label, IconData icon) => RadioListTile(
          value: picture,
          enabled: enabled,
          title: Text(label),
          secondary: Icon(icon),
          contentPadding: EdgeInsets.zero,
          visualDensity: VisualDensity.compact,
        );
    final own = _picture == _Picture.photo;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: InputDecorator(
        decoration: InputDecoration(labelText: l10n.productPicture, border: const OutlineInputBorder()),
        child: Column(
          children: [
            if (own) ...[
              PreviewFrame(child: PreviewFrame.picture(context, _photo!, label: l10n.ownPhoto)),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: [
                  TextButton.icon(
                    onPressed: enabled ? _takePicture : null,
                    icon: const Icon(Icons.replay),
                    label: Text(l10n.retake),
                  ),
                  TextButton.icon(
                    onPressed: enabled ? _cropPicture : null,
                    icon: const Icon(Icons.crop),
                    label: Text(l10n.crop),
                  ),
                ],
              ),
            ] else if (_hasPublicPicture)
              // Abgewählt bleibt es blass stehen, damit man es sich anders überlegen kann.
              Opacity(
                opacity: _picture == _Picture.public ? 1 : 0.4,
                child: PublicPicture(_product!.remoteImageUrl!),
              ),
            RadioGroup(
              groupValue: _picture,
              onChanged: (picture) => picture == _Picture.photo && _photo == null
                  ? _takePicture()
                  : setState(() => _chosenPicture = picture),
              child: Column(
                children: [
                  if (_hasPublicPicture) option(_Picture.public, l10n.publicPicture, Icons.image_search),
                  _photo == null
                      ? option(_Picture.photo, l10n.takePhoto, Icons.photo_camera_outlined)
                      : option(_Picture.photo, l10n.ownPhoto, Icons.photo_outlined),
                  option(_Picture.none, l10n.noPictureChoice, Icons.hide_image_outlined),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _stockOutFields(Widget gap) {
    if (_lookup == _Lookup.failed) {
      return [
        if (!_api.reachable)
          Text(l10n.offlineTakeOutOnly),
      ];
    }
    final theme = Theme.of(context);
    if (_entries.isEmpty) {
      return [
        if (_name.text.isNotEmpty) Text(_name.text, style: theme.textTheme.titleLarge),
        Text(l10n.notInStock),
        if (_canLink) _linkButton(),
        gap,
        FilledButton.tonal(onPressed: _reset, child: Text(l10n.nextProduct)),
      ];
    }
    final places = _places;
    return [
      Row(
        children: [
          ProductImage(_product?.id, _product?.imageVersion, size: 64),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_name.text, style: theme.textTheme.titleLarge),
                Text(inStock(_inStock, _entries.first.unit)),
              ],
            ),
          ),
        ],
      ),
      gap,
      _quantityRow(_available),
      gap,
      Text(_package == null ? l10n.takeFirst : l10n.takeFromThis, style: theme.textTheme.labelLarge),
      for (final (entry, quantity) in _plan)
        ListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text('$quantity × ${expiryText(entry.expirationDate)}'),
          subtitle: places[entry.storageLocationId] == null ? null : Text(places[entry.storageLocationId]!),
        ),
      if (_canChoosePackage)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _busy ? null : _choosePackage,
            icon: const Icon(Icons.swap_horiz),
            label: Text(l10n.chooseOtherPackage),
          ),
        ),
    ];
  }

  void _chooseQuantity(int quantity) => setState(() {
        // Während man tippt, kann der Bestand gesunken sein.
        _quantity = _mode == _Mode.stockOut ? max(1, min(quantity, _available)) : quantity;
        _quantityChosen = _byHand = true;
      });

  /// Zwei schnelle Tipps können kommen, bevor der Knopf gesperrt ist.
  void _addPackages(int packages) {
    final quantity = _quantity + packages * _size;
    if (quantity < 1 || quantity > maxQuantity) return;
    setState(() {
      _quantity = quantity;
      _quantityChosen = true;
    });
  }

  void _setSize(int size) => setState(() {
        _quantity = quantityForSize(_quantity, from: _size, to: size, byHand: _byHand);
        _chosenSize = size;
        _quantityChosen = true;
      });

  Future<void> _askSize() async {
    final run = _run;
    final size = await askPackageSize(context,
        current: _asksForSize ? null : _size,
        note: ServerVersion.hasSeveralBarcodes ? l10n.remembersForBarcode(app: ApiConfig.productName) : null);
    if (size != null && mounted && run == _run && !_busy) _setSize(size);
  }

  /// Wie viele Packungen das sind und wie viel in einer ist. Steht im Namen eines
  /// bekannten Produkts eine Zahl, gilt sie erst nach dem Antippen.
  List<Widget> _packageFields() {
    final size = _size, hint = _chosenSize == null && size == 1 && _canSetSize ? _sizeHint : null;
    Widget step(String label, int packages) {
      final quantity = _quantity + packages * size;
      return TextButton(
        onPressed: _busy || quantity < 1 || quantity > maxQuantity ? null : () => _addPackages(packages),
        child: Text(label),
      );
    }

    return [
      if (size > 1)
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(packageCount(_quantity, size)),
            Wrap(children: [step(l10n.packageLess, -1), step(l10n.packageMore, 1)]),
          ],
        ),
      if (size > 1 || _canSetSize)
        Row(
          children: [
            Expanded(child: Text(l10n.piecesPerPackageIs(n: size))),
            if (_canSetSize)
              TextButton.icon(
                onPressed: _busy ? null : _askSize,
                icon: const Icon(Icons.edit_outlined),
                label: Text(l10n.change),
              ),
          ],
        ),
      if (_lookup == _Lookup.known && size != _savedSize && _savedSize > 1)
        NoteBox(l10n.rememberedSize(size: sizeText(_savedSize)), icon: Icons.inventory_2_outlined),
      if (hint != null) ...[
        NoteBox(l10n.sizeInName(amount: l10n.pieces(n: hint)), icon: Icons.inventory_2_outlined),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _busy ? null : () => _setSize(hint),
            icon: const Icon(Icons.check),
            label: Text(l10n.acceptNumber(n: hint)),
          ),
        ),
      ],
    ];
  }

  /// Der Schlüssel hält die Zeile fest, wenn beim Nachladen etwas davor oder
  /// danach dazukommt. Sonst ginge eine gerade eingetippte Zahl verloren.
  Widget _quantityRow(int max) => Row(
        key: const ValueKey('Menge'),
        children: [
          Expanded(child: Text(l10n.quantity)),
          IgnorePointer(
            ignoring: _busy,
            child: QuantityStepper(value: _quantity, max: max, onChanged: _chooseQuantity),
          ),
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
                if (_lookup != _Lookup.loading && _missing.isNotEmpty && !_typing)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(l10n.stillMissing(what: _missing.join(', '))),
                  ),
                button(l10n.storePieces(amount: l10n.pieces(n: _quantity)), Icons.south, Colors.green.shade700,
                    _canStore ? _store : null),
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    // Schmal, damit „Geöffnet“ auch bei größerer Schrift nicht umbricht.
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52), padding: const EdgeInsets.symmetric(horizontal: 8)),
                    onPressed: _canTake ? _open : null,
                    child: Text(l10n.opened),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: button(l10n.takeOut, Icons.north, Colors.orange.shade900, _canTake ? _take : null),
                ),
              ],
            ),
    );
  }
}
