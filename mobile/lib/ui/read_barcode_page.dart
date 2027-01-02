import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_language.dart';
import '../scan/barcode_vote.dart';
import '../scan/scan_engine.dart';
import 'widgets/camera_pane.dart';

/// Liest einen Barcode mit der Kamera oder nimmt ihn von Hand entgegen und gibt
/// ihn zurück. Nachgeschlagen wird hier nichts.
class ReadBarcodePage extends StatefulWidget {
  const ReadBarcodePage({super.key});

  /// Tests ersetzen hier das Kamerabild.
  @visibleForTesting
  static ScanEngine Function() createEngine = ScanEngine.new;

  @override
  State<ReadBarcodePage> createState() => _ReadBarcodePageState();
}

class _ReadBarcodePageState extends State<ReadBarcodePage> with WidgetsBindingObserver {
  final _engine = ReadBarcodePage.createEngine();
  final _code = TextEditingController();

  /// Mehrere Barcodes im Bild, aber weder angetippt noch einen in die Mitte gehalten.
  List<(String, BarcodeHit)> _choices = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _engine
      ..onBarcode = _found
      ..onBarcodeChoice = (hits) {
        if (!mounted) return;
        HapticFeedback.mediumImpact();
        _engine.camera.stop();
        setState(() => _choices = nameByPosition(hits));
      }
      ..camera.setZoom(1);
    _start();
  }

  void _start() {
    if (_choices.isNotEmpty) return;
    _engine.camera.start();
    _engine.target = ScanTarget.barcode;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _start();
    if (state == AppLifecycleState.hidden || state == AppLifecycleState.paused) _engine.camera.stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _engine.dispose();
    _code.dispose();
    super.dispose();
  }

  /// Geschlossen wird nur einmal, auch wenn Kamera und Eingabe fast gleichzeitig fertig
  /// sind. Nach „Zurück“ kann noch ein Bild in Arbeit sein, auch das zählt nicht mehr.
  void _found(String code) {
    if (!mounted || ModalRoute.of(context)?.isCurrent == false) return;
    HapticFeedback.mediumImpact();
    _engine.target = ScanTarget.none;
    _engine.camera.stop();
    Navigator.pop(context, code);
  }

  void _submit() {
    final code = _code.text.trim();
    code.length < 4 ? setState(() => _error = l10n.barcodeTooShort) : _found(code);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(l10n.addBarcode)),
        body: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_choices.isEmpty)
                  SizedBox(
                    height: MediaQuery.sizeOf(context).height * 0.46,
                    child: CameraPane(engine: _engine, label: l10n.holdBarcode),
                  )
                else
                  ..._choose(context),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextField(
                    controller: _code,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(14)],
                    onChanged: (_) => _error == null ? null : setState(() => _error = null),
                    onSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: l10n.barcode,
                      helperText: l10n.orByHand,
                      helperMaxLines: 2,
                      errorText: _error,
                      border: const OutlineInputBorder(),
                      suffixIcon:
                          IconButton(tooltip: l10n.accept, onPressed: _submit, icon: const Icon(Icons.check)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  List<Widget> _choose(BuildContext context) => [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Text(l10n.severalWhich(n: _choices.length),
              style: Theme.of(context).textTheme.titleMedium),
        ),
        for (final (position, hit) in _choices)
          ListTile(
            title: Text(hit.value),
            subtitle: Text(position),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _found(hit.value),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: OutlinedButton.icon(
            onPressed: () {
              setState(() => _choices = []);
              _start();
            },
            icon: const Icon(Icons.replay),
            label: Text(l10n.scanAgain),
          ),
        ),
      ];
}
