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
  final wanted = _words(first).join();
  final words = _words(name);
  for (var i = 0; i < words.length; i++) {
    for (var j = i + 1; j <= words.length; j++) {
      if (words.sublist(i, j).join() == wanted) return name;
    }
  }
  return '$first $name';
}

List<String> _words(String text) =>
    text.toLowerCase().split(RegExp(r'[^\p{L}\p{N}]+', unicode: true)).where((w) => w.isNotEmpty).toList();
