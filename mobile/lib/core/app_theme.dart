import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Farben der App und die gewählte Darstellung (System, Hell, Dunkel).
///
/// Der Dunkelmodus benutzt reines Schwarz: Auf OLED-Bildschirmen sind schwarze
/// Pixel aus und verbrauchen keinen Strom.
abstract final class AppTheme {
  static const _key = 'theme_mode';
  static const _seed = Color(0xFFFF8C00);

  static final mode = ValueNotifier(ThemeMode.system);

  static Future<void> load() async {
    final saved = (await SharedPreferences.getInstance()).getString(_key);
    mode.value = ThemeMode.values.asNameMap()[saved] ?? ThemeMode.system;
  }

  static Future<void> save(ThemeMode value) async {
    mode.value = value;
    await (await SharedPreferences.getInstance()).setString(_key, value.name);
  }

  static final light = ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: _seed));

  static final dark = ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: _seed, brightness: Brightness.dark).copyWith(
      surface: Colors.black,
      surfaceContainerLowest: Colors.black,
      surfaceContainer: Colors.black, // Navigationsleiste
      surfaceContainerLow: const Color(0xFF141210), // Karten
      surfaceContainerHigh: const Color(0xFF1E1B18), // Dialoge
      surfaceContainerHighest: const Color(0xFF292521),
      surfaceTint: Colors.transparent,
    ),
  );
}

/// Ampelfarben, je nach Hintergrund dunkel oder hell genug zum Lesen.
class StatusColors {
  final Color expired, urgent, soon, upcoming, good, none;
  const StatusColors._(this.expired, this.urgent, this.soon, this.upcoming, this.good, this.none);

  static const _onLight = StatusColors._(Color(0xFFB71C1C), Color(0xFFE53935), Color(0xFFEF6C00), Color(0xFFB26A00),
      Color(0xFF388E3C), Color(0xFF757575));
  static const _onDark = StatusColors._(Color(0xFFFF5252), Color(0xFFFF8A80), Color(0xFFFFB74D), Color(0xFFFFD54F),
      Color(0xFF81C784), Color(0xFFBDBDBD));

  static StatusColors of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? _onDark : _onLight;

  /// Farbe für ein MHD, das in [days] Tagen abläuft. Null heißt: ohne MHD.
  Color forDays(int? days) => switch (days) {
        null => none,
        < 0 => expired,
        <= 3 => urgent,
        <= 7 => soon,
        <= 14 => upcoming,
        _ => good,
      };
}
