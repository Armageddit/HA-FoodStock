/// Erster Eintrag einer Liste mit Kommas, so liefert Open Food Facts Marken
/// und Kategorien. null, wenn nichts übrig bleibt.
String? firstEntry(String? list) {
  final first = list?.split(',').first.trim() ?? '';
  return first.isEmpty ? null : first;
}

/// Anzeigename: die Marke steht vor dem Produktnamen, außer der Name enthält
/// sie schon. „dmBio“ gilt dabei auch in „DM Bio Doppelkeks“ als enthalten.
String brandedName(String name, String? brand) {
  final first = firstEntry(brand);
  if (first == null) return name;
  final wanted = _words(first).join(), words = _words(name), all = words.join();
  // Die Stellen zwischen den Wörtern. Jede Wortfolge einzeln zusammenzusetzen dauert bei einem
  // sehr langen Namen viele Sekunden, und so lange steht die App.
  var at = 0;
  final edges = {at, for (final word in words) at += word.length};
  final named = wanted.isNotEmpty && edges.any((i) => edges.contains(i + wanted.length) && all.startsWith(wanted, i));
  return named ? name : '$first $name';
}

List<String> _words(String text) =>
    text.toLowerCase().split(RegExp(r'[^\p{L}\p{N}]+', unicode: true)).where((w) => w.isNotEmpty).toList();
