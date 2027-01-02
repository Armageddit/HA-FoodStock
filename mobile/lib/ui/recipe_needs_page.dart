import 'package:flutter/material.dart';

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
              label: Text(name),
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
      appBar: AppBar(title: const Text('Rezeptvorschläge')),
      body: chosen == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('Was du hier auswählst, steht im Text, den du auf „Start“ unter „Rezeptideen“ kopierst.'),
                const SizedBox(height: 24),
                Text('Ernährung', style: titles),
                const SizedBox(height: 8),
                _choices(RecipeNeeds.diets, chosen),
                const SizedBox(height: 24),
                Text('Allergien, nicht verwenden', style: titles),
                const SizedBox(height: 8),
                _choices(RecipeNeeds.allergens, chosen),
                const SizedBox(height: 24),
                Text('Fehlt etwas?', style: titles),
                const SizedBox(height: 12),
                TextField(
                  controller: _other,
                  decoration: const InputDecoration(
                    labelText: 'Selbst eintragen',
                    hintText: 'z. B. kein Koriander, wenig Zucker',
                    border: OutlineInputBorder(),
                  ),
                  textCapitalization: TextCapitalization.sentences,
                  minLines: 2,
                  maxLines: 5,
                  maxLength: 300,
                  onChanged: (_) => _save(),
                ),
                const SizedBox(height: 16),
                const Text('Eine KI kann sich irren. Prüfe bei einer Allergie immer die Zutatenliste auf der Packung.'),
              ],
            ),
    );
  }
}
