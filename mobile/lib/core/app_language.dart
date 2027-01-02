import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/generated/texts.dart';

/// Alle Texte in der eingestellten Sprache, auch für Dienste ohne Oberfläche.
Texts get l10n => AppLanguage._texts;

/// Sprache der App. Eine neue Sprache braucht nur ihre Textdatei `lib/l10n/app_<Kürzel>.arb`.
abstract final class AppLanguage {
  static const _key = 'language';

  /// Gewähltes Kürzel, null heißt: wie das Handy.
  static final chosen = ValueNotifier<String?>(null);

  /// Die Sprache, die gerade gilt. Bis [load] fertig ist, ist das Deutsch.
  static final current = ValueNotifier(const Locale('de'));
  static Texts _texts = lookupTexts(current.value);

  static List<Locale> get all => Texts.supportedLocales;
  static String nameOf(Locale locale) => lookupTexts(locale).languageName;
  static String flagOf(Locale locale) => lookupTexts(locale).languageFlag;

  /// Für Flutter selbst, zum Beispiel die Datumsauswahl. Nur „en“ hieße dort: Monat vor Tag
  /// und die Woche ab Sonntag.
  static Locale material(Locale locale) => locale.languageCode == 'en' ? const Locale('en', 'GB') : locale;

  static Future<void> load() async {
    String? saved;
    try {
      saved = (await SharedPreferences.getInstance()).getString(_key);
    } catch (e) {
      debugPrint('Sprache nicht lesbar: $e');
    }
    chosen.value = all.any((l) => l.languageCode == saved) ? saved : null;
    apply();
  }

  static Future<void> save(String? code) async {
    chosen.value = code;
    apply();
    final prefs = await SharedPreferences.getInstance();
    await (code == null ? prefs.remove(_key) : prefs.setString(_key, code));
  }

  /// Auch nötig, wenn das Handy seine Sprache wechselt.
  static void apply() {
    final locale = chosen.value == null
        ? ofPhone()
        : all.firstWhere((l) => l.languageCode == chosen.value);
    _texts = lookupTexts(locale);
    current.value = locale;
  }

  /// Die erste Sprache des Handys, die es hier gibt, sonst Englisch.
  static Locale ofPhone() {
    for (final wanted in WidgetsBinding.instance.platformDispatcher.locales) {
      for (final locale in all) {
        if (locale.languageCode == wanted.languageCode) return locale;
      }
    }
    return const Locale('en');
  }
}

/// So heißt die Standardeinheit beim Server und im Speicher. Übersetzt wird sie nur in der Anzeige.
const defaultUnit = 'Stück';

/// Menge mit Einheit, zum Beispiel „3 Stück“.
String amountText(int n, String unit) => unit == defaultUnit ? l10n.pieces(n: n) : '$n $unit';

String unitText(String unit) => unit == defaultUnit ? l10n.piecesUnit : unit;

String inStock(int n, String unit) => l10n.inStockAmount(amount: amountText(n, unit));
