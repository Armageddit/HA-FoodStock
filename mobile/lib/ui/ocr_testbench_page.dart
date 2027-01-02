import 'package:flutter/material.dart';

import '../core/app_language.dart';
import '../scan/scan_engine.dart';
import 'widgets/camera_pane.dart';
import 'widgets/tab_loader.dart' show formatDate;

/// Zeigt live, was die MHD-Erkennung liest. Nutzt dieselbe Kamera und
/// Auswertung wie die Scan-Seite, bucht aber nichts.
class OcrTestbenchPage extends StatefulWidget {
  const OcrTestbenchPage({super.key});
  @override
  State<OcrTestbenchPage> createState() => _OcrTestbenchPageState();
}

class _OcrTestbenchPageState extends State<OcrTestbenchPage> with WidgetsBindingObserver {
  final _engine = ScanEngine();
  DateCapture? _last;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _engine
      ..onDate = (capture) {
        if (!mounted) return;
        setState(() => _last = capture);
        _engine.target = ScanTarget.date;
      }
      ..target = ScanTarget.date
      ..camera.start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _engine.camera.start();
    if (state == AppLifecycleState.hidden || state == AppLifecycleState.paused) _engine.camera.stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _engine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final last = _last;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.ocrLab)),
      body: Column(
        children: [
          Expanded(child: CameraPane(engine: _engine, label: l10n.holdDateInFrame, windowHeight: 96)),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(l10n.confirmedDate, style: Theme.of(context).textTheme.labelLarge),
                Text(last?.reading == null ? '–' : formatDate(last!.reading!.date),
                    style: Theme.of(context).textTheme.headlineMedium),
                if (last?.preview != null)
                  SizedBox(height: 90, child: Image.memory(last!.preview!, fit: BoxFit.contain)),
                const SizedBox(height: 12),
                Text(l10n.readText, style: Theme.of(context).textTheme.labelLarge),
                ValueListenableBuilder(
                  valueListenable: _engine.rawText,
                  builder: (_, text, _) => SelectableText(text.isEmpty ? '–' : text),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
