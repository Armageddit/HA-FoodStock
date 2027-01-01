import 'package:shared_preferences/shared_preferences.dart';

/// Was Rezeptvorschläge beachten sollen. Bleibt auf dem Handy und steht nur im
/// Text, den man selbst in eine KI einfügt.
class RecipeNeeds {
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

  List<String> _pick(List<String> from) => [for (final c in from) if (chosen.contains(c)) c];

  /// Eigene Angaben in einer Zeile. Ein Zeilenumbruch würde den Text für die KI zerteilen.
  String get _other => other.trim().split(RegExp(r'\s*\n\s*')).join(', ');

  /// Kurz für die Anzeige, z. B. „Vegan, ohne Nüsse, wenig Zucker“. Leer ohne Angaben.
  String get summary => [
        ..._pick(diets),
        for (final a in _pick(allergens)) 'ohne $a',
        if (_other.isNotEmpty) _other,
      ].join(', ');

  /// Hängt die Angaben an den Text vom Server an.
  String addTo(String prompt) {
    if (summary.isEmpty) return prompt;
    final diet = _pick(diets);
    // Wer „Glutenfrei“ wählt, verträgt vielleicht auch keine Spuren.
    final without = [if (chosen.contains('Glutenfrei')) 'Gluten', ..._pick(allergens)];
    return [
      prompt,
      '',
      'Das gilt für jedes Rezept und geht allem anderen vor:',
      if (diet.isNotEmpty) '- Ernährung: ${diet.join(', ')}',
      if (without.isNotEmpty) '- Allergien, darf auch nicht in Spuren enthalten sein: ${without.join(', ')}',
      if (_other.isNotEmpty) '- Außerdem: $_other',
      '- Lass Lebensmittel aus meinem Vorrat weg, die nicht dazu passen, auch wenn sie bald ablaufen.',
      '- Nenne die Produkte, bei denen ich die Zutatenliste auf der Packung prüfen muss.',
    ].join('\n');
  }
}
