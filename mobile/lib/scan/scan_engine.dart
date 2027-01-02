import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import 'barcode_vote.dart';
import 'camera_frame.dart';
import 'date_parser.dart';
import 'dot_print.dart';
import 'frame_recognizer.dart';
import 'plugin_camera_driver.dart';
import 'scan_camera.dart';
import 'still_watch.dart';
import 'text_layout.dart' show cutMark, sidewaysMark, unclearMark;

enum ScanTarget { none, barcode, date }

/// Warum es noch kein Ergebnis gibt: Am Bildrand könnte etwas fehlen, die Schrift
/// läuft hochkant und passt nicht in den Rahmen, oder ein altes oder
/// vielleicht unvollständiges Datum ist gelesen und zählt erst, wenn das Bild ruhig steht.
enum DateHint { none, nearEdge, sideways, holdStill }

/// Ergebnis einer MHD-Erfassung. [reading] ist null, wenn kein Datum lesbar war.
class DateCapture {
  final DateReading? reading;
  final String text;
  final Uint8List? preview;
  const DateCapture({this.reading, required this.text, this.preview});
}

/// Wertet den Bildstrom aus: erst Barcode, dann MHD, mit derselben laufenden
/// Kamera. Es ist immer nur ein Bild in Arbeit, alle anderen werden verworfen.
class ScanEngine {
  ScanEngine({ScanCamera? camera, FrameRecognizer? recognizer})
      : camera = camera ?? ScanCamera(PluginCameraDriver.new),
        _recognizer = recognizer ?? MlKitRecognizer() {
    this.camera.onFrame = _onFrame;
  }

  static const _recognitionTimeout = Duration(seconds: 4);

  final ScanCamera camera;
  final FrameRecognizer _recognizer;

  void Function(String barcode)? onBarcode;

  /// Mehrere Barcodes im Bild, und auf Dauer keiner davon in der Mitte.
  void Function(List<BarcodeHit> hits)? onBarcodeChoice;

  /// Die Barcodes, die im Kamerabild gerade zur Wahl stehen. Leer, solange es nur einer ist.
  final ValueNotifier<BarcodeChoice> choice = ValueNotifier(BarcodeChoice.none);
  void Function(DateCapture capture)? onDate;

  /// Zuletzt erkannter Rohtext, für den Debug-Modus.
  final ValueNotifier<String> rawText = ValueNotifier('');

  final ValueNotifier<DateHint> dateHint = ValueNotifier(DateHint.none);

  /// Ausschnitt des aufrechten Kamerabildes, der ausgewertet wird (0 bis 1).
  Rect area = const Rect.fromLTRB(0.08, 0.35, 0.92, 0.65);

  ScanTarget _target = ScanTarget.none;
  ScanTarget get target => _target;
  set target(ScanTarget value) {
    _target = value;
    _round++;
    _barcodeVote.reset();
    choice.value = BarcodeChoice.none;
    _vote.reset();
    _still.reset();
    _turn = 0;
    _latest = null;
    rawText.value = '';
    dateHint.value = DateHint.none;
  }

  final _vote = DateVote(cycle: _filters.length);
  final _still = StillWatch();
  static const _hintFor = Duration(seconds: 1); // So lange bleibt der Hinweis ohne Text im Bild.
  DateTime _lastText = DateTime(0);
  final _barcodeVote = BarcodeVote();
  double? _barcodeZoom;
  bool _busy = false;

  /// Nacheinander das Bild, wie es ist, und mit jedem Filter für Punktschrift.
  static const _filters = <DotFilter?>[null, ...dotFilters];
  int _turn = 0;
  CameraFrame? _latest; // das neueste Bild, solange noch ein anderes in Arbeit ist
  int _round = 0; // Ergebnisse aus einer früheren Runde werden ignoriert.
  Completer<CameraFrame>? _nextFrame;

  void _onFrame(CameraFrame frame) {
    final waiting = _nextFrame;
    if (waiting != null) {
      _nextFrame = null;
      waiting.complete(frame);
      return;
    }
    if (_target == ScanTarget.none) return;
    if (_busy) {
      if (_target == ScanTarget.date) _latest = frame;
      return;
    }
    _busy = true;
    _analyze(frame).catchError((Object e) => debugPrint('Erkennung: $e')).whenComplete(() {
      _busy = false;
      // Gleich weiter mit dem neuesten Bild, statt auf das nächste zu warten.
      final latest = _latest;
      _latest = null;
      if (latest != null) _onFrame(latest);
    });
  }

  Future<void> _analyze(CameraFrame frame) async {
    final round = _round;
    final cut = frame.crop(area);
    if (_target == ScanTarget.barcode) {
      final hits = await _recognizer.barcodes(cut).timeout(_recognitionTimeout);
      if (round != _round) return;
      if (camera.zoom != _barcodeZoom) {
        _barcodeZoom = camera.zoom;
        _barcodeVote.reset(); // Nach dem Zoomen liegt alles woanders.
      }
      final decided = _barcodeVote.add(hits);
      choice.value = _barcodeVote.choice;
      if (decided == null) return;
      target = ScanTarget.none;
      decided.length == 1 ? onBarcode?.call(decided.single.value) : onBarcodeChoice?.call(decided);
    } else {
      final filter = _filters[_turn++ % _filters.length];
      final (read, :text, :spots) = await _readDate(cut, filter);
      if (round != _round) return;
      rawText.value = text;
      final reading = _vote.add(read, still: _still.add(spots), unclear: text.startsWith(unclearMark));
      if (filter != null && read == null) {
        // Gefiltert liest ML Kit anderes. Der Hinweis bleibt stehen, sonst flackert er.
      } else if (text.isNotEmpty) {
        dateHint.value = switch (read?.maybeMade) {
          _ when read != null && read.incomplete => DateHint.holdStill,
          MaybeMade.no => DateHint.none,
          MaybeMade.unlikely || MaybeMade.likely => DateHint.holdStill,
          // Ein einzelnes unlesbares Bild lässt den Hinweis nicht flackern.
          null when _vote.waiting => dateHint.value,
          null when text.contains(sidewaysMark) => DateHint.sideways,
          null => text.contains(cutMark) ? DateHint.nearEdge : DateHint.none,
        };
        _lastText = clock.now();
      } else if (clock.now().difference(_lastText) > _hintFor) {
        dateHint.value = DateHint.none;
      }
      if (reading == null) return;
      target = ScanTarget.none;
      onDate?.call(DateCapture(reading: reading, text: text, preview: cut.toPng()));
    }
  }

  /// Der Nutzer hat einen Barcode im Kamerabild angetippt.
  void pick(String barcode) {
    if (_target != ScanTarget.barcode) return; // Zweimal getippt, oder er galt gerade schon von selbst.
    target = ScanTarget.none;
    onBarcode?.call(barcode);
  }

  Future<(DateReading?, {String text, List<Spot> spots})> _readDate(CameraFrame cut, DotFilter? filter) async {
    final (:text, :spots) = await _recognizer
        .text(filter == null ? cut : applyDotFilter(cut, filter))
        .timeout(_recognitionTimeout);
    return (parseBestBefore(text)?.limited(filter == null ? 3 : 2), text: text, spots: spots);
  }

  /// Wie vollständig ein Datum ist. Ein vollständiges beendet das Suchen.
  static const _complete = 3;
  static int _completeness(DateReading? r) => switch (r) {
        null => 0,
        _ when r.incomplete => 1,
        _ when r.monthOnly => 2,
        _ => _complete,
      };

  /// Auslöser: wertet die nächsten Bilder sofort aus, ohne auf mehrere
  /// übereinstimmende Lesungen oder ein ruhiges Bild zu warten.
  Future<DateCapture> captureDate() async {
    final unclear = _vote.unclear; // [target] vergisst es gleich
    target = ScanTarget.none;
    final round = _round;
    DateCapture? best;
    for (var i = 0; i < 2 * _filters.length; i++) {
      final waiting = _nextFrame = Completer<CameraFrame>();
      final CameraFrame frame;
      try {
        frame = await waiting.future.timeout(const Duration(seconds: 3));
      } finally {
        if (_nextFrame == waiting) _nextFrame = null;
      }
      final cut = frame.crop(area);
      final (reading, :text, spots: _) = await _readDate(cut, _filters[i % _filters.length]);
      // Dieses oder das nächste Bild könnte sonst das falsche der beiden Daten ergeben.
      if (unclear || text.startsWith(unclearMark)) return DateCapture(reading: null, text: text, preview: cut.toPng());
      if (best == null || _completeness(reading) > _completeness(best.reading)) {
        best = DateCapture(reading: reading, text: text, preview: cut.toPng());
      }
      if (_completeness(reading) == _complete || round != _round) break;
    }
    return best!;
  }

  /// Wertet ein Foto aus der Kamera-App des Handys aus.
  Future<DateCapture> readDateFromPhoto(String path) async {
    final text = await _recognizer.textFromFile(path).timeout(const Duration(seconds: 15));
    var best = DateCapture(reading: parseBestBefore(text), text: text);
    if (best.reading != null) return best;
    try {
      final photo = await CameraFrame.fromPhoto(await File(path).readAsBytes());
      for (final filter in dotFilters) {
        final (reading, :text, spots: _) = await _readDate(photo, filter);
        if (text.startsWith(unclearMark)) return DateCapture(reading: null, text: text);
        if (_completeness(reading) > _completeness(best.reading)) best = DateCapture(reading: reading, text: text);
      }
    } catch (e) {
      debugPrint('Foto nicht gefiltert: $e'); // Dann zählt, was ohne Filter zu lesen war.
    }
    return best;
  }

  void dispose() {
    _round++;
    _target = ScanTarget.none;
    _latest = null;
    camera.dispose();
    rawText.dispose();
    choice.dispose();
    _recognizer.close();
  }
}
