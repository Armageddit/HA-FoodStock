import 'package:flutter_test/flutter_test.dart';
import 'package:foodstockmobile/scan/date_parser.dart';

/// Breiter Test: viele Tage in den üblichen Schreibweisen, mit Losnummern,
/// Uhrzeiten und typischen Lesefehlern. Nichts zu erkennen ist erlaubt, ein
/// falsches Datum nie.
void main() {
  final now = DateTime(2026, 12, 31);
  const german = ['JAN', 'FEB', 'MÄRZ', 'APR', 'MAI', 'JUNI', 'JULI', 'AUG', 'SEPT', 'OKT', 'NOV', 'DEZ'];
  const english = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];
  String two(int n) => (n % 100).toString().padLeft(2, '0');

  final withDay = <String, String Function(DateTime)>{
    'TT.MM.JJJJ': (d) => '${two(d.day)}.${two(d.month)}.${d.year}',
    'TT.MM.JJ': (d) => '${two(d.day)}.${two(d.month)}.${two(d.year)}',
    'TT. MM. JJJJ': (d) => '${two(d.day)}. ${two(d.month)}. ${d.year}',
    'TT/MM/JJJJ': (d) => '${two(d.day)}/${two(d.month)}/${d.year}',
    'TT/MM/JJ': (d) => '${two(d.day)}/${two(d.month)}/${two(d.year)}',
    'TT-MM-JJ': (d) => '${two(d.day)}-${two(d.month)}-${two(d.year)}',
    'TT MM JJJJ': (d) => '${two(d.day)} ${two(d.month)} ${d.year}',
    'TT MM JJ': (d) => '${two(d.day)} ${two(d.month)} ${two(d.year)}',
    'T.M.JJJJ': (d) => '${d.day}.${d.month}.${d.year}',
    'JJJJ-MM-TT': (d) => '${d.year}-${two(d.month)}-${two(d.day)}',
    'TT MON JJJJ': (d) => '${two(d.day)} ${german[d.month - 1]} ${d.year}',
    'TTMONJJ': (d) => '${two(d.day)}${english[d.month - 1]}${two(d.year)}',
    'TTMMJJ': (d) => '${two(d.day)}${two(d.month)}${two(d.year)}',
    'MON TT JJJJ': (d) => '${english[d.month - 1]} ${two(d.day)} ${d.year}',
    'MON TT, JJJJ': (d) => '${english[d.month - 1]} ${two(d.day)}, ${d.year}',
  };
  final withoutDay = <String, String Function(DateTime)>{
    'MM/JJJJ': (d) => '${two(d.month)}/${d.year}',
    'MM.JJJJ': (d) => '${two(d.month)}.${d.year}',
    'MM/JJ': (d) => '${two(d.month)}/${two(d.year)}',
    'MM.JJ': (d) => '${two(d.month)}.${two(d.year)}',
    'MON JJJJ': (d) => '${english[d.month - 1]} ${d.year}',
    'JJJJ/MM': (d) => '${d.year}/${two(d.month)}',
    'MM JJJJ': (d) => '${two(d.month)} ${d.year}',
  };
  const surroundings = [
    ('', ''),
    ('MHD ', ''), ('MHD: ', ''), ('MHD:', ''), ('mindestens haltbar bis ', ''), ('mindestens haltbar bis:\n', ''), //
    ('EXP ', ''), ('BB ', ''), ('MHD\n', ' L260828'),
    ('MHD ', ' L260828'), ('MHD ', ' L 260831'), ('EXP ', ' LOT 280131'), ('MHD ', '\nCh.-B. 290130'), //
    ('', ' L260828'), ('', ' LOT 280131'), ('', '\n280131'), ('', '\nL1234'), //
    ('L14 ', ''), ('L260828 ', ''), ('L 14 ', ''), ('LOT 280131 ', ''), ('L260828 MHD ', ''), ('L6 14\n', ''), ('6 x 12 ', ''), //
    ('14:35 ', ''), ('', ' 14:35'), ('MHD ', ' 08:12 B'), ('L270115 14:35 ', ''), ('MHD ', ' 14:35 L28 12'), ('', '/14:32'),
    ('Zutaten: Mais 28%\n', ''), ('MHD ', '\nMilch 1,5 % 1.29 EUR'), ('', '\nMo-Fr 08.30 - 17.00 Uhr'), //
    ('Hergestellt am 20.12.2026\nMHD ', ''), ('PROD 01.12.2026 EXP ', ''), ('', '\nTel. 0800 12 11 27'),
  ];

  String iso(DateTime d) => d.toIso8601String().substring(0, 10);

  /// Jeder 29. Tag von 2022 bis 2036, also auch längst abgelaufene.
  final days = [
    for (var d = DateTime(2022, 1, 4); d.year < 2037; d = DateTime(d.year, d.month, d.day + 29)) d,
  ];

  /// Zählt je Schreibweise, was gelesen wurde. Gezählt werden nur Daten, die
  /// auf Ware im Regal stehen können: höchstens ein Jahr alt.
  Map<String, (int read, int total)> check(Iterable<String> Function(String print) variants, List<String> wrong) {
    final result = <String, (int, int)>{};
    for (final (formats, monthOnly) in [(withDay, false), (withoutDay, true)]) {
      formats.forEach((name, format) {
        var read = 0, total = 0;
        for (final day in days) {
          final right = monthOnly ? DateTime(day.year, day.month + 1, 0) : day;
          final usual = right.isAfter(DateTime(2026)) && right.isBefore(DateTime(2036));
          for (final text in variants(format(day))) {
            final found = parseBestBefore(text, now: now)?.date;
            if (found != null && found != right) wrong.add('"${text.replaceAll('\n', ' / ')}" ergibt ${iso(found)}');
            if (!usual) continue;
            total++;
            if (found == right) read++;
          }
        }
        result[name] = (read, total);
      });
    }
    return result;
  }

  void expectNoneWrong(List<String> wrong) =>
      expect(wrong, isEmpty, reason: '${wrong.length} falsch, zum Beispiel:\n${wrong.take(30).join('\n')}');

  test('übliche Schreibweisen mit Losnummern und Uhrzeiten', () {
    final wrong = <String>[];
    final result = check((print) => [for (final (before, after) in surroundings) '$before$print$after'], wrong);
    expectNoneWrong(wrong);
    // Streng, aber nicht unbrauchbar: Fast alles muss lesbar bleiben.
    result.forEach((name, count) {
      // Sechs Ziffern ohne Trennzeichen könnten auch JJMMTT oder eine Losnummer sein.
      // „05 2027“ zählt nur direkt hinter einem Schlüsselwort.
      final least = switch (name) { 'TTMMJJ' => 0.35, 'MM JJJJ' => 0.4, 'JJJJ/MM' => 0.7, _ => 0.92 };
      expect(count.$1 / count.$2, greaterThan(least), reason: '$name: ${count.$1} von ${count.$2} gelesen');
    });
  });

  test('Herstelldatum und MHD nebeneinander', () {
    const signs = [' / ', '/', ' - ', ' & '];
    const keywords = ['PROD/EXP: ', 'MHD: ', 'Verpackt am / Haltbar bis\n', 'MHD / Packdatum:\n'];
    final wrong = <String>[];
    for (final made in [now, DateTime(2026, 12, 30), DateTime(2026, 8, 19), DateTime(2025, 10, 3)]) {
      for (final name in ['TT.MM.JJJJ', 'TT.MM.JJ', 'TT/MM/JJJJ', 'TT/MM/JJ', 'T.M.JJJJ', 'MM/JJJJ', 'MM.JJJJ']) {
        final format = (withDay[name] ?? withoutDay[name])!;
        for (final day in days.where((d) => d.isAfter(DateTime(2027)) && d.isBefore(DateTime(2036)))) {
          final right = withDay.containsKey(name) ? day : DateTime(day.year, day.month + 1, 0);
          final prod = format(made), best = format(day);
          for (final keyword in keywords) {
            for (final sign in signs) {
              for (final text in ['$keyword$prod$sign$best', '$keyword$best$sign$prod']) {
                final found = parseBestBefore(text, now: now)?.date;
                if (found != right) wrong.add('"${text.replaceAll('\n', ' | ')}" ergibt ${found == null ? 'nichts' : iso(found)}');
              }
            }
            // Fehlt ein Teil des MHD, zählt das Herstelldatum trotzdem nicht.
            for (var i = 0; i < best.length; i++) {
              final found = parseBestBefore('$keyword$prod / ${best.substring(0, i)}?${best.substring(i + 1)}', now: now);
              if (found != null && !found.date.isAfter(now)) wrong.add('"$keyword$prod / $best" mit Lesefehler: ${iso(found.date)}');
            }
          }
        }
      }
    }
    expectNoneWrong(wrong);
  });

  test('Lesefehler: abgetrennte und verwechselte Zeichen, Zeilenumbruch im Datum', () {
    // Nicht dabei ist, was sich nicht erkennen lässt: eine ganz übersehene
    // Ziffer oder ein fehlender Punkt in „1.1.2027“.
    List<String> misread(String c) => switch (c) {
          '0' => ['O', 'A', 'T', '!', '?', '('],
          '1' => ['I', 'A', 'T', '!', '?', '('],
          _ when RegExp(r'\d').hasMatch(c) => ['A', 'T', '!', '?', '('],
          _ => [':', ';', "'", '*', '_', '..', ',', ' ', ' .', '. '],
        };
    final wrong = <String>[];
    check((print) => [
      for (final before in ['', 'MHD '])
        for (var i = 0; i < print.length; i++) ...[
          if (i > 0) ...[
            '$before${print.substring(0, i)} ${print.substring(i)}',
            '$before${print.substring(0, i)}\n${print.substring(i)}',
          ],
          for (final c in misread(print[i])) '$before${print.substring(0, i)}$c${print.substring(i + 1)}',
        ],
    ], wrong);
    expectNoneWrong(wrong);
  });
}
