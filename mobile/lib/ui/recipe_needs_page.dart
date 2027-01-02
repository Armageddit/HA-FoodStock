import 'package:flutter/material.dart';

import '../core/app_language.dart';
import '../models/recipe_needs.dart';

/// Ernährung und Allergene für die Rezeptvorschläge. Jede Änderung ist sofort gespeichert.
class RecipeNeedsPage extends StatefulWidget {
  const RecipeNeedsPage({super.key});
  @override
  State<RecipeNeedsPage> createState() => _RecipeNeedsPageState();
}

class _RecipeNeedsPageState extends State<RecipeNeedsPage> {
  final _other = TextEditingController();
  Set<String>? _chosen;

  @override
  void initState() {
    super.initState();
    RecipeNeeds.load().then((needs) {
      if (!mounted) return;
      _other.text = needs.other;
      setState(() => _chosen = {...needs.chosen});
    });
  }

  @override
  void dispose() {
    _other.dispose();
    super.dispose();
  }

  void _save() => RecipeNeeds(chosen: _chosen!, other: _other.text).save();

  Widget _choices(List<String> names, Set<String> chosen) => Wrap(
        spacing: 8,
        children: [
          for (final name in names)
            FilterChip(
              label: Text(RecipeNeeds.label(name)),
              selected: chosen.contains(name),
              onSelected: (on) {
                setState(() => on ? chosen.add(name) : chosen.remove(name));
                _save();
              },
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final titles = Theme.of(context).textTheme.titleMedium;
    final chosen = _chosen;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.recipeSuggestions)),
      body: chosen == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(l10n.recipeNeedsHint),
                const SizedBox(height: 24),
                Text(l10n.diet, style: titles),
                const SizedBox(height: 8),
                _choices(RecipeNeeds.diets, chosen),
                const SizedBox(height: 24),
                Text(l10n.allergies, style: titles),
                const SizedBox(height: 8),
                _choices(RecipeNeeds.allergens, chosen),
                const SizedBox(height: 24),
                Text(l10n.anythingElse, style: titles),
                const SizedBox(height: 12),
                TextField(
                  controller: _other,
                  decoration: InputDecoration(
                    labelText: l10n.addYourself,
                    hintText: l10n.otherNeedsExample,
                    border: const OutlineInputBorder(),
                  ),
                  textCapitalization: TextCapitalization.sentences,
                  minLines: 2,
                  maxLines: 5,
                  maxLength: 300,
                  onChanged: (_) => _save(),
                ),
                const SizedBox(height: 16),
                Text(l10n.aiWarning),
              ],
            ),
    );
  }
}
