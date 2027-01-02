import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/core/app_language.dart';
import 'package:foodstockmobile/l10n/generated/texts.dart';
import 'package:foodstockmobile/services/api_config.dart';
import 'package:foodstockmobile/ui/widgets/tab_loader.dart' show formatDate;

/// Prüft die Textdateien selbst: Fehlt etwas, sind Platzhalter vertauscht oder steht noch ein
/// deutscher Text fest im Code? Eine neue Sprache wird hier von selbst mitgeprüft.
void main() {
  final files = {
    for (final f in Directory('lib/l10n').listSync().whereType<File>())
      if (RegExp(r'app_(\w+)\.arb$').firstMatch(f.path) case final name?)
        name[1]!: (jsonDecode(f.readAsStringSync()) as Map<String, dynamic>).cast<String, String>(),
  };
  final english = files['en']!;
  final keys = english.keys.where((k) => !k.startsWith('@')).toSet();

  void use(String code) {
    AppLanguage.chosen.value = code;
    AppLanguage.apply();
  }

  tearDown(() => use('de'));

  test('jede Sprache hat eine Textdatei und einen eigenen Namen', () {
    expect({for (final l in AppLanguage.all) l.languageCode}, files.keys.toSet());
    expect({for (final l in AppLanguage.all) AppLanguage.nameOf(l)}, hasLength(files.length));
    expect({for (final l in AppLanguage.all) AppLanguage.flagOf(l)}, hasLength(files.length));
    for (final l in AppLanguage.all) {
      expect(AppLanguage.flagOf(l), matches(RegExp('^[\u{1F1E6}-\u{1F1FF}]{2}\$', unicode: true)));
    }
    for (final MapEntry(key: code, value: texts) in files.entries) {
      expect(texts['@@locale'], code);
    }
  });

  test('in keiner Sprache fehlt ein Text oder ist einer zu viel', () {
    for (final MapEntry(key: code, value: texts) in files.entries) {
      final own = texts.keys.where((k) => !k.startsWith('@')).toSet();
      expect(keys.difference(own), isEmpty, reason: 'fehlt in app_$code.arb, dort steht dann Englisch');
      expect(own.difference(keys), isEmpty, reason: 'nur in app_$code.arb');
    }
  });

  test('jeder Text hat dieselben Platzhalter wie der englische', () {
    for (final MapEntry(key: code, value: texts) in files.entries) {
      for (final key in keys.where((k) => k != 'date')) {
        final (shown, _) = _placeholders(texts[key]!);
        final (wanted, mayChoose) = _placeholders(english[key]!);
        // Was nur zwischen Ein- und Mehrzahl wählt, braucht nicht jede Sprache.
        expect(wanted.difference({...shown, ...mayChoose}), isEmpty, reason: '$code: $key');
        expect(shown.difference({...wanted, ...mayChoose}), isEmpty, reason: '$code: $key');
      }
      final (shown, chooses) = _placeholders(texts['date']!);
      expect({...shown, ...chooses}, hasLength(3), reason: code);
    }
  });

  test('kein Text ist leer, hat Ränder oder ist noch englisch', () {
    for (final MapEntry(key: code, value: texts) in files.entries) {
      for (final key in keys) {
        expect(texts[key], isNotEmpty);
        expect(texts[key], texts[key]!.trim(), reason: '$code: $key');
        final words = RegExp('[A-Za-z]{2,}').allMatches(texts[key]!.replaceAll(RegExp(r'\{[^}]*\}'), '')).length;
        if (code != 'en' && words > 2) expect(texts[key], isNot(english[key]), reason: '$code: $key');
      }
    }
  });

  test('der Name des Produkts steht nur in ApiConfig', () {
    for (final MapEntry(key: code, value: texts) in files.entries) {
      expect(texts.values.where((t) => t.contains(ApiConfig.productName)), isEmpty, reason: code);
    }
    final found = [
      for (final (file, line) in _code())
        if (line.contains("'${ApiConfig.productName}'") || line.contains('${ApiConfig.productName} ')) file,
    ];
    // Der zweite Ort prüft, ob unter der Adresse wirklich unser Server antwortet.
    expect(found, ['lib/services/api_config.dart', 'lib/services/server_version.dart']);
  });

  /// Nennt ein Text eine Schaltfläche oder Seite, muss die in dieser Sprache genauso heißen.
  const quotes = {
    'acceptedNotSaved': ['save'],
    'changeMoreListed': ['stock'],
    'maintenanceHint': ['start'],
    'mergeStockMore': ['correct'],
    'onceHint': ['done'],
    'pictureMissing': ['options', 'products'],
    'productRemovedStore': ['options', 'products', 'removedProducts'],
    'recipeNeedsHint': ['start', 'recipeIdeas'],
    'removeProductHint': ['removedProducts'],
    'removeStillStored': ['stock'],
    'removeTaskHint': ['maintenance'],
    'repeatHint': ['done'],
    'sameButListed': ['stock'],
    'shoppingEmpty': ['options', 'products'],
    'stillListed': ['stock'],
    'stillListedFix': ['correct'],
    'tasksHint': ['done'],
    'tooMuchListed': ['stock'],
    'unclearCorrection': ['tryAgain'],
  };
  test('Hinweise nennen Knöpfe und Seiten beim richtigen Namen', () {
    for (final MapEntry(key: code, value: texts) in files.entries) {
      for (final MapEntry(key: key, value: names) in quotes.entries) {
        final quoted = RegExp('[„«“「‘]\u00a0?([^„«“”»」’‘]+?)\u00a0?[“”»」’]')
            .allMatches(texts[key]!)
            .expand((m) => m[1]!.split(' → '))
            .toList();
        for (final name in names) {
          expect(quoted, contains(texts[name]), reason: '$code: $key nennt $name');
        }
      }
    }
  });

  test('ja und nein in den Knöpfen passen zum Hinweis darüber', () {
    for (final code in files.keys) {
      use(code);
      final yes = RegExp(r'^[^\s,、]+').firstMatch(l10n.yesNothingLeft)![0]!;
      expect(l10n.takenMore(amount: '1'), contains(yes), reason: code);
      expect(l10n.yesLeft(n: 2), startsWith(yes), reason: code);
    }
  });

  group('Datum', () {
    const shown = {
      'de': ('02.01.2027', '11.12.2030'),
      'en': ('2 Jan 2027', '11 Dec 2030'),
      'fr': ('02/01/2027', '11/12/2030'),
      'it': ('02/01/2027', '11/12/2030'),
      'es': ('02/01/2027', '11/12/2030'),
      'nl': ('02-01-2027', '11-12-2030'),
      'ja': ('2027年1月2日', '2030年12月11日'),
      'ko': ('2027년 1월 2일', '2030년 12월 11일'),
    };
    for (final l in AppLanguage.all) {
      test(AppLanguage.nameOf(l), () {
        use(l.languageCode);
        expect((formatDate(DateTime(2027, 1, 2)), formatDate(DateTime(2030, 12, 11))), shown[l.languageCode]);
        final all = {for (var i = 0; i < 730; i++) formatDate(DateTime(2027, 1, 1 + i))};
        expect(all, hasLength(730));
      });
    }

    test('im Englischen steht der Monat immer als Wort da', () {
      use('en');
      expect([for (var m = 1; m <= 12; m++) formatDate(DateTime(2027, m, m))], [
        '1 Jan 2027', '2 Feb 2027', '3 Mar 2027', '4 Apr 2027', '5 May 2027', '6 Jun 2027', //
        '7 Jul 2027', '8 Aug 2027', '9 Sep 2027', '10 Oct 2027', '11 Nov 2027', '12 Dec 2027',
      ]);
    });
  });

  group('Mengen', () {
    const shown = {
      'de': ['0 Stück', '1 Stück', '2 Stück'],
      'en': ['0 pcs', '1 pc', '2 pcs'],
      'fr': ['0 pièce', '1 pièce', '2 pièces'],
      'it': ['0 pezzi', '1 pezzo', '2 pezzi'],
      'es': ['0 unidades', '1 unidad', '2 unidades'],
      'nl': ['0 stuks', '1 stuk', '2 stuks'],
      'ja': ['0個', '1個', '2個'],
      'ko': ['0개', '1개', '2개'],
    };
    for (final l in AppLanguage.all) {
      test('Stück auf ${AppLanguage.nameOf(l)}, andere Einheiten bleiben', () {
        use(l.languageCode);
        expect([for (var n = 0; n < 3; n++) amountText(n, 'Stück')], shown[l.languageCode]);
        expect(amountText(2, 'kg'), '2 kg');
        expect(unitText('Flasche'), 'Flasche');
        expect(unitText('Stück') == 'Stück', l.languageCode == 'de');
      });

      // „0 jour“ heißt es im Französischen, deshalb steht die Zahl auch in der Einzahl als Platzhalter.
      test('Mehrzahl auf ${AppLanguage.nameOf(l)}', () {
        final t = lookupTexts(Locale(l.languageCode));
        for (final text in [t.daysLeft, t.entriesWaiting, t.packages, t.showProducts, t.entriesKept]) {
          for (final n in [0, 1, 2, 5, 21, 100]) {
            expect(text(n: n), contains('$n'));
          }
          final changes = text(n: 1).replaceAll('1', '5') != text(n: 5);
          expect(changes, !const {'ja', 'ko'}.contains(l.languageCode), reason: text(n: 1));
        }
      });
    }
  });

  test('im Code steht kein deutscher Text mehr', () {
    // Fest eingebaut bleiben dürfen nur diese:
    const allowed = {
      'lib/core/app_language.dart': ['Stück'], // so heißt die Einheit auf dem Server
      'lib/models/recipe_needs.dart': ['Nüsse', 'Erdnüsse'], // so stehen sie auf dem Handy
      'lib/services/outbox.dart': ['geöffnet'], // Grund im Verlauf des Servers
      'lib/ui/widgets/correct_stock_dialog.dart': ['Nachgezählt'], // Grund im Verlauf, sichtbar ist die Übersetzung
      'lib/services/public_images.dart': ['Das Bild ist zu groß'], // sieht niemand
      'lib/services/public_products.dart': ['Die Antwort ist zu groß'],
    };
    final umlaut = RegExp('[äöüßÄÖÜ„]'), literal = RegExp(r"'((?:[^'\\]|\\.)*)'");
    final found = <String>[];
    for (final (file, line) in _code()) {
      // Der Verlauf erkennt die festen Gründe des Servers, angezeigt werden sie übersetzt.
      if (line.contains('debugPrint(') || file.endsWith('history_page.dart')) continue;
      // Muster für Texte von Open Food Facts wie „10 Stück“.
      if (file == 'lib/models/package_size.dart' && line.trimLeft().startsWith("r'")) continue;
      for (final m in literal.allMatches(line)) {
        if (umlaut.hasMatch(m[1]!) && !(allowed[file] ?? const []).contains(m[1])) found.add('$file: ${m[1]}');
      }
    }
    expect(found, isEmpty);
  });

  test('sichtbare Stellen bekommen keinen festen Text', () {
    final fixed = RegExp(r"(?:\bText\(|(?:labelText|helperText|hintText|tooltip|title|label|message): )'[^'$]*[A-Za-z]{3}");
    expect([for (final (file, line) in _code()) if (fixed.hasMatch(line)) '$file: ${line.trim()}'], isEmpty);
  });
}

/// Alle Zeilen der App ohne Kommentare, ohne die erzeugten Texte und ohne die MHD-Erkennung: Die
/// liest, was auf Packungen steht, und hängt nicht von der Sprache der App ab.
Iterable<(String, String)> _code() sync* {
  const reading = ['date_parser.dart', 'date_filter.dart', 'text_layout.dart'];
  final files = Directory('lib').listSync(recursive: true).whereType<File>().map((f) => f.path).toList()..sort();
  for (final file in files) {
    if (!file.endsWith('.dart') || file.contains('/generated/') || reading.any(file.endsWith)) continue;
    for (final line in File(file).readAsLinesSync()) {
      if (!line.trimLeft().startsWith('//')) yield (file, line.replaceFirst(RegExp(r'\s//\s.*'), ''));
    }
  }
}

/// Platzhalter, die zu sehen sind, und solche, nach denen nur die Form gewählt wird.
(Set<String>, Set<String>) _placeholders(String text) {
  final shown = <String>{}, chooses = <String>{};
  void read(String t) {
    for (var i = 0; i < t.length; i++) {
      if (t[i] != '{') continue;
      var depth = 1, end = i + 1;
      while (depth > 0) {
        if (end == t.length) fail('Klammer fehlt: $text');
        if (t[end] == '{') depth++;
        if (t[end] == '}') depth--;
        end++;
      }
      final inner = t.substring(i + 1, end - 1);
      final form = RegExp(r'^(\w+), (?:plural|select), (.*)$', dotAll: true).firstMatch(inner);
      if (form == null) {
        expect(inner, matches(r'^\w+$'), reason: text);
        shown.add(inner);
      } else {
        chooses.add(form[1]!);
        expect(inner, contains('other{'), reason: text);
        // Die Zweige selbst sind geklammert, ihr Inhalt zählt.
        for (final branch in RegExp(r'=?\w+(\{(?:[^{}]|\{[^{}]*\})*\})').allMatches(form[2]!)) {
          read(branch[1]!.substring(1, branch[1]!.length - 1));
        }
      }
      i = end - 1;
    }
  }

  read(text);
  return (shown, chooses);
}
