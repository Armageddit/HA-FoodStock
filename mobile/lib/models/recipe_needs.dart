import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_language.dart';

/// Was Rezeptvorschläge beachten sollen. Bleibt auf dem Handy und steht nur im
/// Text, den man selbst in eine KI einfügt.
class RecipeNeeds {
  // So stehen sie auf dem Handy, deshalb bleiben sie in jeder Sprache gleich. Angezeigt wird [label].
  static const diets = ['Vegetarisch', 'Vegan', 'Glutenfrei', 'Laktosefrei'];

  /// Mit Gluten, siehe „Glutenfrei“, sind es die 14 Allergene, die auf Packungen stehen müssen.
  static const allergens = [
    'Nüsse', 'Erdnüsse', 'Milch', 'Eier', 'Soja', 'Fisch', 'Krebstiere', //
    'Weichtiere', 'Sellerie', 'Senf', 'Sesam', 'Lupinen', 'Sulfite',
  ];
  static const _chosenKey = 'recipe_needs', _otherKey = 'recipe_needs_other';

  final Set<String> chosen;
  final String other;
  const RecipeNeeds({this.chosen = const {}, this.other = ''});

  static Future<RecipeNeeds> load() async {
    final prefs = await SharedPreferences.getInstance();
    return RecipeNeeds(
      chosen: {...?prefs.getStringList(_chosenKey)},
      other: prefs.getString(_otherKey) ?? '',
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_chosenKey, chosen.toList());
    await prefs.setString(_otherKey, other);
  }

  static String label(String name) => switch (name) {
        'Vegetarisch' => l10n.vegetarian,
        'Vegan' => l10n.vegan,
        'Glutenfrei' => l10n.glutenFree,
        'Laktosefrei' => l10n.lactoseFree,
        'Nüsse' => l10n.nuts,
        'Erdnüsse' => l10n.peanuts,
        'Milch' => l10n.milk,
        'Eier' => l10n.eggs,
        'Soja' => l10n.soy,
        'Fisch' => l10n.fish,
        'Krebstiere' => l10n.crustaceans,
        'Weichtiere' => l10n.molluscs,
        'Sellerie' => l10n.celery,
        'Senf' => l10n.mustard,
        'Sesam' => l10n.sesame,
        'Lupinen' => l10n.lupin,
        'Sulfite' => l10n.sulphites,
        _ => name,
      };

  /// Mitten im Satz schreibt nur das Deutsche Hauptwörter groß.
  static String _inText(String name) =>
      l10n.localeName == 'de' ? label(name) : label(name).toLowerCase();

  List<String> _pick(List<String> from) => [for (final c in from) if (chosen.contains(c)) c];

  /// Eigene Angaben in einer Zeile. Ein Zeilenumbruch würde den Text für die KI zerteilen.
  String get _other => other.trim().split(RegExp(r'\s*\n\s*')).join(', ');

  /// Kurz für die Anzeige, z. B. „Vegan, ohne Nüsse, wenig Zucker“. Leer ohne Angaben.
  String get summary => [
        for (final d in _pick(diets)) label(d),
        for (final a in _pick(allergens)) l10n.without(what: _inText(a)),
        if (_other.isNotEmpty) _other,
      ].join(', ');

  /// Hängt die Angaben an den Text vom Server an.
  String addTo(String prompt) {
    if (summary.isEmpty) return prompt;
    final diet = _pick(diets);
    // Wer „Glutenfrei“ wählt, verträgt vielleicht auch keine Spuren.
    final without = [if (chosen.contains('Glutenfrei')) l10n.gluten, for (final a in _pick(allergens)) label(a)];
    return [
      prompt,
      '',
      l10n.promptNeeds,
      if (diet.isNotEmpty) '- ${l10n.promptDiet(list: diet.map(label).join(', '))}',
      if (without.isNotEmpty) '- ${l10n.promptAllergies(list: without.join(', '))}',
      if (_other.isNotEmpty) '- ${l10n.promptOther(text: _other)}',
      '- ${l10n.promptSkip}',
      '- ${l10n.promptCheck}',
    ].join('\n');
  }
}
