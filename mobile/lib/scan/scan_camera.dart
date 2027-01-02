import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Widget;

import '../core/app_language.dart';
import 'camera_frame.dart';

/// Zugang zur Kamera-Hardware. In Tests durch eine Attrappe ersetzt.
abstract class CameraDriver {
  /// Fragt bei Bedarf nach der Berechtigung. Darf beliebig lange dauern.
  Future<bool> requestPermission();

  /// Sieht nur nach, ohne zu fragen.
  Future<bool> hasPermission();
  Future<void> open({required void Function(CameraFrame) onFrame, required void Function(String) onError});
  Future<void> close();

  /// Viele Tablets haben keins. Es trotzdem einzuschalten meldet CameraX als Fehler der Kamera.
  /// Steht nach [open] fest.
  bool get hasLight;
  Future<void> setTorch(bool on);
  Future<void> setZoom(double factor);

  /// Größe des aufrechten Vorschaubildes.
  Size get imageSize;
  Widget buildPreview();
}

enum CameraStatus { off, starting, running, denied, error }

/// Die einzige Stelle der App, die die Kamera öffnet und schließt.
///
/// [start] und [stop] beschreiben nur den Wunschzustand. Eine Schleife stellt
/// ihn her, sodass sich Öffnen und Schließen nie überschneiden, egal wie
/// schnell umgeschaltet wird. Bleiben Bilder aus, startet die Kamera von selbst
/// neu, nach mehreren Fehlversuchen meldet sie [CameraStatus.error].
///
/// Nach der Berechtigung wird nur einmal gefragt. Android schickt die App dafür
/// in den Hintergrund und wieder nach vorn, auch wenn es gar nichts anzeigt.
/// Jeder neue [start] würde sonst gleich die nächste Frage auslösen. Nach einer
/// Ablehnung sieht [start] deshalb nur nach, ob sie inzwischen erlaubt ist.
class ScanCamera extends ChangeNotifier {
  ScanCamera(
    this._createDriver, {
    this.openTimeout = const Duration(seconds: 8),
    this.closeTimeout = const Duration(seconds: 3),
    this.retryDelay = const Duration(milliseconds: 500),
  });

  static const _watchInterval = Duration(seconds: 1);
  static const _stalledAfter = 4; // Sekunden ohne Bild
  static const _stableAfter = 10; // Sekunden mit Bildern, danach zählt neu
  static const _maxRestarts = 3;

  final CameraDriver Function() _createDriver;
  final Duration openTimeout, closeTimeout, retryDelay;

  void Function(CameraFrame)? onFrame;

  CameraStatus _status = CameraStatus.off;
  CameraStatus get status => _status;
  String? _error;
  String? get error => _error;
  bool _torch = false;
  bool get torch => _torch;
  double _zoom = 2;
  double get zoom => _zoom;
  CameraDriver? get driver => _status == CameraStatus.running ? _driver : null;

  CameraDriver? _driver;
  Timer? _watchdog;
  bool _wanted = false, _restart = false, _denied = false, _working = false, _disposed = false;
  int _restarts = 0, _silentTicks = 0, _goodTicks = 0;

  void start() {
    if (_wanted) return;
    _wanted = true;
    _error = null;
    _restarts = 0;
    _reconcile();
  }

  void stop() {
    _wanted = false;
    _reconcile();
  }

  Future<void> _reconcile() async {
    if (_working) return;
    _working = true;
    while (true) {
      if (_driver != null && (!_wanted || _restart)) {
        await _close();
      } else if (_driver == null && _wanted) {
        await _open();
      } else {
        break;
      }
    }
    _working = false;
  }

  Future<void> _open() async {
    // Der Hinweis auf die fehlende Berechtigung bleibt beim Nachsehen stehen.
    if (!_denied) _set(CameraStatus.starting);
    final driver = _createDriver();
    _driver = driver;
    try {
      // Zählt nicht zur Startzeit: hier wartet Android auf eine Antwort.
      if (!await (_denied ? driver.hasPermission() : driver.requestPermission())) {
        _denied = true;
        _wanted = false;
        await _close();
        return;
      }
      _denied = false;
      if (!_wanted) return;
      _set(CameraStatus.starting);
      await driver
          .open(onFrame: (f) => _frame(driver, f), onError: (m) => _failed(driver, m))
          .timeout(openTimeout);
    } catch (e) {
      if (++_restarts > _maxRestarts) {
        _error = e is TimeoutException ? l10n.cameraNotStarting : l10n.cameraErrorDetails(error: e);
        _wanted = false;
      }
      await _close();
      if (_wanted) await Future<void>.delayed(retryDelay);
      return;
    }
    if (!_wanted) return;
    _silentTicks = 0;
    _goodTicks = 0;
    _watchdog = Timer.periodic(_watchInterval, (_) => _watch(driver));
    _set(CameraStatus.running);
    await _quietly(() => driver.setZoom(_zoom));
  }

  Future<void> _close() async {
    final driver = _driver!;
    _watchdog?.cancel();
    _torch = false;
    _restart = false;
    // Vorschau zuerst aus der Oberfläche nehmen, dann die Kamera freigeben.
    _set(_error != null
        ? CameraStatus.error
        : _denied
            ? CameraStatus.denied
            : _wanted
                ? CameraStatus.starting
                : CameraStatus.off);
    await _quietly(driver.close);
    _driver = null;
  }

  void _frame(CameraDriver source, CameraFrame frame) {
    if (source != _driver || _status != CameraStatus.running) return;
    _silentTicks = 0;
    onFrame?.call(frame);
  }

  void _watch(CameraDriver source) {
    if (source != _driver) return;
    if (_silentTicks > 0) {
      _goodTicks = 0;
    } else if (++_goodTicks >= _stableAfter) {
      _restarts = 0;
    }
    if (++_silentTicks > _stalledAfter) _failed(source, l10n.cameraStalled);
  }

  void _failed(CameraDriver source, String message) {
    if (source != _driver || _restart || _status != CameraStatus.running) return;
    debugPrint('Kamera wird neu gestartet: $message');
    _restart = true;
    if (++_restarts > _maxRestarts) {
      _error = message;
      _wanted = false;
    }
    _reconcile();
  }

  Future<void> toggleTorch() async {
    final driver = this.driver;
    if (driver == null) return;
    final next = !_torch;
    if (await _quietly(() => driver.setTorch(next))) {
      _torch = next;
      _notify();
    }
  }

  Future<void> setZoom(double factor) async {
    _zoom = factor;
    _notify();
    final driver = this.driver;
    if (driver != null) await _quietly(() => driver.setZoom(factor));
  }

  Future<bool> _quietly(Future<void> Function() action) async {
    try {
      await action().timeout(closeTimeout);
      return true;
    } catch (e) {
      debugPrint('Kamera: $e');
      return false;
    }
  }

  void _set(CameraStatus value) {
    if (_status == value) return;
    _status = value;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    onFrame = null;
    stop();
    super.dispose();
  }
}
