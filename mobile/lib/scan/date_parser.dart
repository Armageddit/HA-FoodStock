import 'dart:math' as math;

import 'package:clock/clock.dart';

import 'text_layout.dart' show cutMark;

/// Ein aus OCR-Text gelesenes Mindesthaltbarkeitsdatum.
class DateReading {
  final DateTime date;

  /// Nur Monat und Jahr waren aufgedruckt, [date] ist dann der Monatsletzte.
  final bool monthOnly;

  /// Verlässlichkeit von 1 (mehrdeutig) bis 3 (Schlüsselwort oder volles Jahr).
  final int confidence;

  const DateReading(this.date, {this.monthOnly = false, required this.confidence});

  @override
  bool operator ==(Object other) => other is DateReading && other.date == date && other.monthOnly == monthOnly;
  @override
  int get hashCode => Object.hash(date, monthOnly);
  @override
  String toString() => 'DateReading($date, monthOnly: $monthOnly, confidence: $confidence)';
}

const _months = {
  'JANUAR': 1, 'JANUARY': 1, 'JÄNNER': 1, 'FEBRUAR': 2, 'FEBRUARY': 2, 'MÄRZ': 3, 'MAERZ': 3, 'MARZ': 3, 'MRZ': 3, //
  'MARCH': 3, 'APRIL': 4, 'MAI': 5, 'MAY': 5, 'JUNI': 6, 'JUNE': 6, 'JULI': 7, 'JULY': 7, 'AUGUST': 8, //
  'SEPTEMBER': 9, 'OKTOBER': 10, 'OCTOBER': 10, 'NOVEMBER': 11, 'DEZEMBER': 12, 'DECEMBER': 12,
};
final _monthStart = RegExp(_months.keys.map((name) => name.substring(0, 3)).toSet().join('|'));

/// Voller Name oder Abkürzung ab drei Buchstaben. „Mais“ ist kein Mai.
int? _month(String word) => _months.entries.where((e) => e.key.startsWith(word)).firstOrNull?.value;

// Schlüsselwörter und wofür sie stehen. Ein bloßes „bis“ kann auch zu einer
// Aktion gehören und zählt deshalb weniger als „MHD“.
const _bestBefore = 2, _until = 1, _produced = -1, _otherDate = -2;

const _bestBeforeWords =
    r'MHD|HALTBAR|VERBRAUCH(?!ER)|VERFALL|ABLAUFDAT|BEST(?!E|\.|AND|IMM)|BBE?\b|BBD|EXP(?![EOR])|USE BY|\bE:';
final _labelWords = {
  // „Siehe Deckel“ heißt: Das Datum steht woanders. „3 Tage haltbar“ ist keins.
  RegExp('(?<!\\d\\s*TAGE?\\s+)(?:$_bestBeforeWords)(?![^\\d#]*\\b(?:SIEHE|SEE)\\b)'): _bestBefore,
  // „Bis zu 3 Tage“ und „bis +7 °C“ nennen kein Datum.
  RegExp(r'\bBIS\b(?!\s*(?:ZU\b|MAX\b|#)|[^\d#]*\bSIEHE\b)'): _until,
  // „Tiefgefroren“, „in Deutschland hergestellt“ und „unter Schutzatmosphäre
  // verpackt“ stehen oft über dem MHD. Es zählt nur, worauf ein Datum folgen soll.
  RegExp(r'(?:HERGESTELLT|PRODUZIERT|PRODUCED|(?:VER|GE)PACKT|PACKED|ABGEF.LLT|(?<!TIEF)GEFROREN|GEERNTET|'
      r'GESCHLACHTET|GELEGT)(?=\s*(?:ON\b|:|\d|#))|(?<!\bBIS )\bAM\b(?=\s*(?:[:\d#]|$))|'
      r'(?:\bHERST(?:ELL(?:UNGS?)?)?|\bPROD(?:U[KC]TIONS?)?|VERPACKUNGS|\bVERP|ABPACK|ABF.LL)'
      r'[\s.\-]*(?:DAT(?:UM|E)\b|[:\d#]|$)|'
      // Röstdatum, Legedatum, Pack.Dat. und alle anderen außer dem Haltbarkeitsdatum
      '(?<![A-ZÄÖÜ.\\-])(?!\\S*(?:$_bestBeforeWords|KEITS))[A-ZÄÖÜ]{3,}[.\\-]*DAT(?:UM)?\\b|'
      r'\bPACK(?:ING)? DATE|\bMF[GD]\b(?!\.? BY)|\bPKD\b'): _produced,
  RegExp(r'AKTION|ANGEBOT|COUPON|EINL.S|G.LTIG|GEWINN|GUTSCHEIN|RABATT|TEILNAHME|\bERNTE|\bREZEPT|\bSTAND\b'): _otherDate,
};

// Zeichen, die die OCR in Zahlen häufig verwechselt.
const _lookalikes = {'O': '0', 'Q': '0', 'D': '0', 'I': '1', 'L': '1', '|': '1', 'Z': '2', 'S': '5', 'B': '8'};

// Losnummern und Uhrzeiten werden vor dem Lesen durch „####“ ersetzt. „L4“
// bleibt stehen, das könnte auch eine falsch gelesene 14 sein, und „1 L“ ist
// eine Menge. Ein einzelner Buchstabe dahinter gehört zur Losnummer.
const _lotWord = r'(?:LOT|LOS|CHARGEN?|CH|BATCH|PARTIE|L)(?:[\s.\-]*(?:NUMMER|NR|NO|CODE|B))?[\s.:\-]*';
final _lot = RegExp('(?<![A-ZÄÖÜ])(?<!(?:^|[A-ZÄÖÜ]\\s)\\d(?:[.,]\\d{1,2})?\\s)(?!L\\s?\\d(?!\\S))'
    '$_lotWord[A-Z]{0,2}[\\-/]?\\d\\S*(?:\\s[A-Z](?!\\S))?');
// „MHD/Los-Nr.: 12.05.2027“: Hier ist das MHD zugleich die Losnummer.
final _dateAsLot = RegExp('(?<=(?:$_bestBeforeWords|\\bBIS\\b)[A-ZÄÖÜ]*\\s*[/=+(&]\\s*)$_lotWord'
    r'(?=(?:\d{1,2}\s?[.,/\-]\s?){1,2}(?:20)?\d{2}(?!\d))');
final _time = RegExp(r'(?:(?<=\d)[/\-]|(?<![\d.,:/\-]))\d{1,2}:\d{2}(?::\d{2})?(?!\d|[.,:/\-]\d)');
final _temperature = RegExp(r'(?<![\d.,])(?:[+\-]\s?\d{1,2}\s?[°º]?|\d{1,2}\s?[°º])\s?C\b');
// Aktionszeitraum „12.05.27 bis 30.06.27“
final _period = RegExp(r'(?<!\d)\d{1,2}[./]\d{1,2}[./]?(?:\d{2,4})?\s*BIS\s*\d{1,2}[./]\d{1,2}[./]\d{2,4}');

const _sep = r'((?:\s*[.,/\-·•]){1,2}\s*|\s+)';
const _start = r'(?<!\d)(?<!\d[.,:/\-])';
const _end = r'(?!\d|[.,:/\-]\d)';
// „20“ am Ende ist immer der Anfang von „2027“, nie das Jahr 2020.
const _year2 = r'(?!20)\d{2}';
const _notCutAfter = '(?!\\s*$cutMark)';
// In „MAY 28 2027“ und „MAY 28 T027“ ist die 28 kein Jahr.
const _noNumberAfter = r'(?![^A-ZÄÖÜ\d#]*(?:\d|[A-ZÄÖÜ]\d{2}))';
const _noPrice = r'(?!\s*(?:€|EUR|%))';
const _noUnit = r'(?!\s*(?:%|°|€|EUR|UHR|K?G\b|[MC]L\b|KCAL|KJ))';

final _loneDigitAtEdge = RegExp('$cutMark\\s*\\d(?!\\d)|(?<!\\d)\\d\\s*$cutMark');
// Ein Buchstabe direkt hinter dem Datum: „12.05.27B“ oder „12.05.2027/L1234“.
final _gluedLetter = RegExp('(?<!\\d)((?:\\d{1,2}[.,/\\-])?\\d{1,2}[.,/\\-]20\\d{2}|'
    '\\d{1,2}[.,/\\-]\\d{1,2}[.,/\\-]$_year2)[/\\-]?(?=[A-ZÄÖÜ])');

final _ymd = RegExp('$_start(20\\d{2})$_sep(\\d{2})$_sep(\\d{2})$_end$_noPrice');
final _dmy = RegExp('$_start(?<!\\b20\\s+)(\\d{1,2})$_sep(\\d{1,2})$_sep(20\\d{2}|$_year2)$_end$_noPrice');
// „2027 MAY 28“, „MAY 28, 2027“ und „28 MAY 2027“
final _yMonD = RegExp('$_start(20\\d{2})[\\s.\\-/]*([A-ZÄÖÜ]{3,})[\\s.\\-/]*(\\d{2})$_end$_notCutAfter');
final _monDY = RegExp('(?<![A-ZÄÖÜ\\d])([A-ZÄÖÜ]{3,})[\\s.\\-/]*(\\d{1,2})[\\s.,\\-/]+'
    '(20\\d{2}|$_year2)$_end$_noPrice');
final _dMonY = RegExp('$_start(\\d{1,2})([\\s.\\-/]*)([A-ZÄÖÜ]{3,})[\\s.\\-/]*'
    '(20\\d{2}|$_year2(?!\\s*2\\d{3}(?!\\d)))$_end');
final _monY = RegExp('(?<![A-ZÄÖÜ\\d])([A-ZÄÖÜ]{3,})[\\s.\\-/]+(20\\d{2}|$_year2$_noNumberAfter)'
    '$_end$_notCutAfter$_noUnit');
final _my4 = RegExp('$_start(\\d{1,2})\\s*[./\\-]\\s*(20\\d{2})$_end$_notCutAfter');
final _my2 = RegExp('$_start(\\d{1,2})\\s*([./\\-])\\s*($_year2)$_end$_notCutAfter$_noUnit');
// „MHD 05 2027“ und „2027/05“. Dahinter darf kein Tag mehr kommen.
final _mSpaceY = RegExp('$_start(\\d{2})\\s+(20\\d{2})$_end$_notCutAfter');
final _yM = RegExp('$_start(20\\d{2})\\s?[./\\-]\\s?(\\d{2})(?=\\s*\$|\\s+(?:#|[A-ZÄÖÜ]{3,}(?![\\d.])))');
// Bei „12 05 2027“ verschluckt die OCR oft eine Lücke oder macht zwei Zeilen daraus.
final _gaps = RegExp('(?<!\\d)(\\d{2})(?:\\s+(\\d{2})\\s*|(\\d{2})\\s+)(20\\d{2})$_end');
final _compact = RegExp('(?<!\\d)(\\d{2})(\\d{2})(20\\d{2}|$_year2)(?!\\d)');

// Was vor einem Datum stehen darf, ohne dass davor eine Ziffer fehlen könnte:
// nichts, etwas schon Erkanntes, ein Schlüsselwort oder ein ganzes Wort.
final _cleanBefore = RegExp(r'(?:^|#|\b(?:BBE?:?|BY:?|E:|DE:)|(?:MHD|EXP|BBD|BIS)[.\-]|[A-ZÄÖÜ]{3,}(?:[.\-](?=\s)|\s*:)?)'
    r'\s*(?:-\s+)?$');
final _onlyLabelBefore = RegExp('^\\s*\$|(?:$_bestBeforeWords|\\bBIS\\b)[^\\d#$cutMark]*\$');

/// Direkt hinter dem Schlüsselwort, höchstens „Ende“ oder „Date“ dazwischen.
final _labelJustBefore = RegExp('(?:$_bestBeforeWords)(?:KEITS?|EN|BIS|ENDE?|OF|BY|BEFORE|IRY|S?DATUM|DATE|DAT|UM|'
    '[^A-ZÄÖÜ\\d$cutMark])*\$');

// Ein Tag oder der Anfang eines Datums, abgetrennt in einer eigenen Textzeile
// oder am Ende der Zeile davor: „14.“ neben „02.2027“ oder „12.0“ vor „5.2027“.
final _loneDayWithSign = RegExp('^\\s*(?=\\S*\\d)[^\\s#$cutMark]{1,2}\\s*[.,:/\\-]\\s*\$');
final _dayAtEnd = RegExp(r'(?<!\d)(?<!\d[.,/\-])(?:[0-2]?\d|3[01])\s*(?:[.,:/\-]\s?\S?)?\s*$|'
    r'(?:^|\s)\S{1,2}[.,:;/\-]\s*$');
// Der Rest von „2027-05-12“ und „MAY 28 2027“ in der Zeile darunter
final _dayAtStart = RegExp(r'^\s*(?:[.,:/\-]|\S?\d{1,2}(?!\d))');
// „2027-05-12“ mit einem Umbruch im Jahr oder Monat: „20“ über „27-05-12“
final _yearAtEnd = RegExp(r'(?<!\d)20(?:\d?|\d{2}\s*[.,/\-]\s*\d?)\s*$');
final _restOfYear = RegExp(r'^\s*\d{1,2}[./\-]\d{2}(?:[./\-]\d{2})?(?!\d|[./\-]\d)');
final _yearAtStart = RegExp(r'^\s*[.,/\-]?\s*20\d{2}(?!\d)');
// „29 01 28“ und „4.3.27“ zählen nicht überall, könnten aber ein Datum sein.
final _maybeDate = RegExp(r'\d{1,2}[.,/\-\s]+\d{1,2}[.,/\-\s]+(?:20)?\d{2}(?!\d)');

/// Sucht im OCR-Text das wahrscheinlichste Mindesthaltbarkeitsdatum.
///
/// Ein falsches Datum ist schlimmer als keines. Unmögliche Tage (31.02.), Daten
/// weit außerhalb von [now], Herstelldaten und alles, wovor eine Ziffer fehlen
/// könnte, werden deshalb verworfen. Stehen mehrere Daten im Bild, zählt zuerst
/// ein Schlüsselwort wie „MHD“, dann die Eindeutigkeit des Formats, dann das spätere
/// Datum. Bleibt offen, welches das Herstelldatum ist, gibt es kein Ergebnis.
/// Abgelaufene Daten werden als solche zurückgegeben, nie umgedeutet.
DateReading? parseBestBefore(String text, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final lines = [
    for (final line in text.toUpperCase().split('\n'))
      if (line.trim().isNotEmpty) _prepare(line),
  ];
  final dayNearby = lines.any(_loneDayWithSign.hasMatch);
  final candidates = <_Candidate>[];
  DateReading? digitsOnly;
  // Schlüsselwörter, deren Datum noch fehlt. Oft steht „MHD:“ in der Zeile darüber,
  // bei zwei Spalten auch „Hergestellt am“ und „Haltbar bis“ hintereinander.
  final open = <int>[];
  final columns = <_Candidate>[]; // Daten, deren Spalte noch nicht feststeht
  var unsure = false; // Am MHD steht etwas, das nicht sicher zu lesen ist.
  _Candidate? below; // zuletzt gelesenes Datum unter einem Schlüsselwort
  var dateAtEnd = false; // Die Zeile davor endet mit einem ganzen Datum.

  for (final (i, line) in lines.indexed) {
    final labels = _labels(line);
    // „mindestens haltbar“ und „bis:“ stehen manchmal in zwei Zeilen.
    if (labels.firstOrNull?.kind == _until && open.lastOrNull == _bestBefore) {
      labels[0] = (at: labels[0].at, kind: open.removeLast());
    }
    final found = i > 0 && _yearAtEnd.hasMatch(lines[i - 1]) && _restOfYear.hasMatch(line)
        ? const <_Found>[]
        : _readLine(line, labels, open, today,
            labelAbove: open.contains(_bestBefore) && _labelJustBefore.hasMatch(lines[i - 1]));
    final dayBefore = i > 0 && !dateAtEnd && _dayAtEnd.hasMatch(lines[i - 1]);
    var used = 0;
    _Candidate? first;
    for (final f in found) {
      final own = labels.where((l) => l.at < f.at).lastOrNull;
      final fromAbove = own == null && open.isNotEmpty;
      final int label;
      if (own != null) {
        label = own.kind;
      } else if (fromAbove) {
        label = open[math.min(used++, open.length - 1)];
      } else {
        // „12.05.27 verpackt am 20.12.26“: Das Schlüsselwort gehört zum zweiten Datum.
        label = found.last.at > (labels.firstOrNull?.at ?? 0) ? 0 : labels.firstOrNull?.kind ?? 0;
      }
      if (label < 0) continue;
      // Vor „02.2027“ und „4.02.2027“ könnte noch eine Ziffer stehen. In der Zeile
      // darüber nicht, wenn das Schlüsselwort vor dem Datum steht oder sie selbst
      // mit einem ganzen Datum endet.
      final split = f.short && (dayNearby || own == null && dayBefore) ||
          i + 1 < lines.length && (f.next?.hasMatch(lines[i + 1]) ?? false);
      if (split) {
        unsure |= label == _bestBefore;
        continue;
      }
      // Bei „4.02.“ kann die OCR eine Ziffer übersehen haben. Das zeigt erst der
      // Vergleich mehrerer Bilder, auch mit Schlüsselwort.
      final reading = f.reading, sure = label == _bestBefore && (reading.monthOnly || !f.short);
      final past = reading.date.isBefore(today);
      // Ein altes Datum neben etwas, das ein neueres sein könnte
      if (label == 0 && past && _maybeDate.hasMatch(f.rest)) continue;
      final candidate = (
        reading: DateReading(reading.date, monthOnly: reading.monthOnly, confidence: sure ? 3 : reading.confidence),
        label: label,
        rank: _recent(reading.date, today) ? f.rank : 0,
        beside: own != null,
      );
      if (fromAbove && open.contains(_produced)) {
        columns.add(candidate);
      } else {
        candidates.add(candidate);
      }
      if (fromAbove) first ??= candidate;
      // „MHD“, darunter „20.12.26“ und „25.10.27“: Das erste ist wohl das
      // Herstelldatum. Oder darunter „10.31“ und „12.05.27“: Das erste ist eine Uhrzeit.
      if (below != null && labels.isEmpty &&
          (reading.date.isAfter(below.reading.date)
              ? f.rank >= below.rank || below.reading.date.isBefore(today)
              : !past && (f.rank > below.rank || f.rank == 1))) {
        unsure = true;
        candidates.remove(below);
      }
    }
    below = first;

    final last = labels.where((l) => l.kind == _bestBefore).lastOrNull;
    // Hinter „MHD“ steht etwas, das ein Datum sein könnte.
    final unread = last != null &&
        !found.any((f) => f.at > last.at) &&
        RegExp(r'\d').allMatches(line, last.at).length > 2;
    if (unread) {
      digitsOnly ??= _readCompact(line, today);
      unsure = true;
    } else if (found.isEmpty && open.any((kind) => kind > 0)) {
      digitsOnly ??= _readCompact(line, today);
    }

    if (used > 0) open.removeRange(0, math.min(used, open.length));
    if (open.isEmpty) {
      candidates.addAll(columns);
      columns.clear();
    }
    if (found.isEmpty) {
      if (labels.isEmpty) {
        open.clear();
        columns.clear();
      }
      for (final label in labels) {
        if (!unread && label.kind != _otherDate && label.kind.sign != open.lastOrNull?.sign) open.add(label.kind);
      }
    }
    dateAtEnd = found.isNotEmpty && !found.last.short && RegExp(r'#\s*$').hasMatch(found.last.rest);
  }
  if (unsure) candidates.removeWhere((c) => c.label < _bestBefore);
  if (candidates.isEmpty) return digitsOnly ?? (unsure ? null : _readGaps(lines, today));
  return _choose(candidates, today);
}

typedef _Candidate = ({DateReading reading, int label, int rank, bool beside});

DateReading? _choose(List<_Candidate> candidates, DateTime today) {
  final label = candidates.map((c) => c.label).reduce(math.max);
  final top = candidates.where((c) => c.label == label).toList()
    ..sort((a, b) => b.reading.date.compareTo(a.reading.date));
  final latest = top.first;
  final best = top.reduce((a, b) => b.rank > a.rank ? b : a);
  // Mehrere Zahlen wie „05.27“ und „12.30“: Eine davon ist eine Uhrzeit oder ein Preis.
  if (best.rank == 1 && top.any((c) => c.reading.date != latest.reading.date)) return null;
  if (best.reading.date == latest.reading.date) return best.reading;
  if (!best.reading.date.isBefore(today)) return best.reading;
  // „05.07.26“ und „10/2027“: Das ältere ist das Herstelldatum, auch wenn sein
  // Format eindeutiger ist. „10.27“ könnte dagegen auch ein Preis sein.
  return latest.beside || latest.rank > 1 ? latest.reading : null;
}

/// Berichtigt verwechselte Zeichen und verdeckt, was sicher kein Datum ist.
String _prepare(String line) => _fixDigits(line.replaceAllMapped(_gluedLetter, (m) => '${m[1]} '))
    // Einer einzelnen Ziffer am Bildrand fehlt vielleicht die zweite.
    .replaceAll(_loneDigitAtEdge, cutMark)
    .replaceAllMapped(_time, _hide)
    .replaceAllMapped(_temperature, _hide)
    .replaceAllMapped(_period, _hide)
    .replaceAllMapped(_dateAsLot, (m) => '#' * (m[0]!.length - 1) + (m[0]!.endsWith(' ') ? ' ' : '#'))
    .replaceAllMapped(_lot, _hide);

/// Am Ende einer Losnummer wie „L1234/19.“ hängt vielleicht der Tag.
String _hide(Match m) => (RegExp(r'[./\-]$').hasMatch(m[0]!) ? cutMark : '#') * m[0]!.length;

/// Ersetzt verwechselte Buchstaben, aber nur in Wörtern, die Ziffern enthalten
/// und keinen Monatsnamen.
String _fixDigits(String line) => line.replaceAllMapped(RegExp(r'[^\s]+'), (m) {
      final word = m[0]!;
      if (!word.contains(RegExp(r'\d')) || word.contains(_monthStart)) return word;
      // „L1234“ ist eine Losnummer und „MHD:12.05.27“ enthält ein Schlüsselwort.
      return word.replaceAllMapped(
        RegExp(r'(?<=[\d.,/\-])[OQDIL|ZSB]+(?=[\d.,/\-]|$)|(?<=^|[:.,/\-])[OQDIL|ZSB](?=\d[.,/\-])'),
        (c) => c[0]!.split('').map((ch) => _lookalikes[ch] ?? ch).join(),
      );
    });

/// Schlüsselwörter der Zeile von links nach rechts. „Mindestens haltbar bis“
/// zählt nur einmal, und das „bis“ in „Gewinnspiel bis“ gehört zum Gewinnspiel.
List<({int at, int kind})> _labels(String line) {
  final all = [
    for (final MapEntry(key: words, value: kind) in _labelWords.entries)
      for (final m in words.allMatches(line)) (at: m.start, kind: kind),
  ]..sort((a, b) => a.at.compareTo(b.at));
  final result = <({int at, int kind})>[];
  for (final label in all) {
    final last = result.lastOrNull;
    if (last == null || line.substring(last.at, label.at).contains(RegExp(r'[\d#]'))) {
      result.add(label);
    } else if (label.kind == _until) {
      if (last.kind == _otherDate) result.last = (at: label.at, kind: _produced);
    } else if (last.kind == _until && label.kind == _bestBefore) {
      result.last = (at: last.at, kind: _bestBefore);
    } else if (last.kind != label.kind) {
      result.add(label);
    }
  }
  return result;
}

/// [short] heißt: Der Tag fehlt oder ist einstellig, davor könnte also noch
/// etwas stehen. Passt [next] zur nächsten Zeile, geht das Datum dort weiter.
/// [rank] sagt, wie eindeutig das Format ist, [rest] ist die Zeile ohne alles Gelesene.
typedef _Found = ({int at, DateReading reading, int rank, bool short, RegExp? next, String rest});

/// Alle Daten der Zeile von links nach rechts. Bei [labelAbove] endet die Zeile
/// darüber mit dem Schlüsselwort.
List<_Found> _readLine(String line, List<({int at, int kind})> labels, List<int> open, DateTime today,
    {required bool labelAbove}) {
  final keyword = [...open, ...labels.map((l) => l.kind)].any((kind) => kind > 0);
  final result = <_Found>[];
  var rest = line;

  void collect(RegExp pattern, DateReading? Function(RegExpMatch m, String before, bool alone) read, {int rank = 3}) {
    rest = rest.replaceAllMapped(pattern, (m) {
      final before = m.input.substring(0, m.start);
      final alone = !RegExp(r'[^\s#]').hasMatch(before + m.input.substring(m.end));
      final reading = read(m as RegExpMatch, before, alone);
      if (reading == null || !_plausible(reading.date, today)) return m[0]!;
      result.add((
        at: m.start,
        reading: reading,
        rank: rank,
        short: pattern != _yM &&
            (reading.monthOnly || reading.confidence == 1 && m[pattern == _monDY ? 2 : 1]!.length == 1),
        next: pattern == _yM ? _dayAtStart : (pattern == _monY && m[2]!.length == 2 ? _yearAtStart : null),
        rest: '',
      ));
      return _hide(m); // Verdecken, damit „05/27“ nicht erneut aus „12/05/27“ gelesen wird.
    });
  }

  DateReading? full(int y, int m, int d, int confidence) {
    final date = _date(y, m, d);
    return date == null ? null : DateReading(date, confidence: confidence);
  }

  DateReading? month(int y, int m, int confidence) {
    if (m < 1 || m > 12) return null;
    final date = DateTime(y, m + 1, 0);
    // „10/2023“ ohne Schlüsselwort ist eher der Stand der Verpackung.
    return keyword || _recent(date, today) ? DateReading(date, monthOnly: true, confidence: confidence) : null;
  }

  /// Ob das Datum direkt zum Schlüsselwort gehört.
  bool direct(String before) =>
      labels.any((l) => l.kind == _bestBefore && l.at < before.length) && _labelJustBefore.hasMatch(before) ||
      labelAbove && before.trim().isEmpty;

  collect(_ymd, (m, before, alone) {
    final first = _plain(m[2]!);
    // „26 10 2028 12,22 €“ enthält keins.
    if (first != _plain(m[4]!)) return null;
    if (first == ' ' && (RegExp(r'\d\s*$').hasMatch(before) || !keyword && !alone)) return null;
    return full(_int(m, 1), _int(m, 3), _int(m, 5), 3);
  });
  collect(_dmy, (m, before, alone) {
    final day = m[1]!, mon = m[3]!, year = m[5]!, first = _plain(m[2]!), second = _plain(m[4]!);
    if (!_startsClean(before, day, afterSpace: first != ' ')) return null;
    final spaced = first == ' ' || second == ' ', short = year.length == 2;
    // „1 1.2027“, „2. 01 2027“, „12..2.2027“ oder „08.1.2027“: Hier fehlt eine Ziffer.
    if ((day.length == 1 || mon.length == 1) &&
        (first != second || first == ' ' || first.length > 1 || day.startsWith('0'))) {
      return null;
    }
    // „6 x 12 05/2027“ und „Linie 17 01.2029“ sind eine Zahl neben Monat und Jahr.
    if (first == ' ' && second != ' ' && (second != '.' || !alone && !direct(before))) return null;
    if (short && (spaced ? !keyword && !alone : first != second)) return null;
    return full(_year(year), _int(m, 3), _int(m, 1), short && spaced || day.length == 1 ? 1 : (short ? 2 : 3));
  });
  collect(_yMonD, (m, before, _) {
    final mon = _month(m[2]!);
    return mon == null || !_startsClean(before, m[1]!) ? null : full(_int(m, 1), mon, _int(m, 3), 3);
  });
  collect(_monDY, (m, before, alone) {
    final mon = _month(m[1]!), day = m[2]!, short = m[3]!.length == 2;
    if (mon == null || !_startsClean(before, m[1]!)) return null;
    // „MAY 20 27“ ist der Mai 2027 mit einer Lücke im Jahr.
    if (short && (day.length == 1 || day == '20' || !keyword && !alone)) return null;
    return full(_year(m[3]!), mon, _int(m, 2), day.length == 1 ? 1 : 3);
  });
  collect(_dMonY, (m, before, _) {
    final mon = _month(m[3]!), loose = m[2]!.isNotEmpty && m[2]!.trim().isEmpty;
    if (mon == null || !_startsClean(before, m[1]!, afterSpace: !loose)) return null;
    return full(_year(m[4]!), mon, _int(m, 1), m[1]!.length == 1 ? 1 : 3);
  });
  collect(_monY, rank: 2, (m, before, alone) {
    final mon = _month(m[1]!);
    if (mon == null || !_startsClean(before, m[1]!) || m[2]!.length == 2 && !keyword && !alone) return null;
    return month(_year(m[2]!), mon, 2);
  });
  collect(_yM, rank: 2, (m, before, alone) =>
      _startsClean(before, m[1]!) && (keyword || alone) ? month(_int(m, 1), _int(m, 2), 2) : null);
  collect(_my4, rank: 2, (m, before, _) => _startsClean(before, m[1]!) ? month(_int(m, 2), _int(m, 1), 2) : null);
  collect(_mSpaceY, rank: 2, (m, before, _) => direct(before) ? month(_int(m, 2), _int(m, 1), 2) : null);
  // Zwei kurze Zahlen sind auch oft ein Preis oder eine Uhrzeit.
  for (final sign in ['/', '-', '.']) {
    collect(_my2, rank: sign == '.' ? 1 : 2, (m, before, alone) {
      if (m[2] != sign || !_startsClean(before, m[1]!)) return null;
      final beside = direct(before) && before.trim().isNotEmpty;
      if (!beside && (sign == '.' && m[1]!.length == 1 || !alone && !direct(before))) return null;
      return month(_year(m[3]!), _int(m, 1), 1);
    });
  }
  return [
    for (final f in result..sort((a, b) => a.at.compareTo(b.at)))
      (at: f.at, reading: f.reading, rank: f.rank, short: f.short, next: f.next, rest: rest),
  ];
}

/// Ob ein Datum mit [digits] beginnt oder [before] noch ein Teil davon sein
/// könnte: „1 4.02.“, „T4.02.“ oder „12:05.2027“. Vor einem zweistelligen Tag
/// darf mit einem Leerzeichen Abstand auch anderes stehen ([afterSpace]), direkt
/// davor ein einzelner Buchstabe wie in „E12.05.27“.
bool _startsClean(String before, String digits, {bool afterSpace = false}) {
  if (digits.length == 1) {
    return _cleanBefore.hasMatch(before) && !RegExp(r'#\s*(?:-\s+)?$|[A-ZÄÖÜ]$').hasMatch(before);
  }
  return _cleanBefore.hasMatch(before) ||
      afterSpace && RegExp(r'(?:^|(?<!\d\s*[.,/\-]\s*)\s)(?:\(|[A-ZÄÖÜ])?$').hasMatch(before);
}

/// Ziffern ohne Trennzeichen könnten auch eine Losnummer sein. Sie zählen nur
/// direkt hinter dem Schlüsselwort und nur, wenn sie nicht auch JJMMTT heißen könnten.
DateReading? _readCompact(String line, DateTime today) {
  for (final m in _compact.allMatches(line)) {
    if (!_onlyLabelBefore.hasMatch(line.substring(0, m.start))) continue;
    final date = _date(_year(m[3]!), _int(m, 2), _int(m, 1));
    final reversed = m[3]!.length == 2 ? _date(_year(m[1]!), _int(m, 2), _int(m, 3)) : null;
    if (date == null || !_plausible(date, today)) continue;
    if (reversed != null && reversed != date && _plausible(reversed, today)) continue;
    return DateReading(date, confidence: 2);
  }
  return null;
}

DateReading? _readGaps(List<String> lines, DateTime today) {
  if (lines.any((line) => _labels(line).any((l) => l.kind < 0))) return null;
  final text = lines.join('\n');
  for (final m in _gaps.allMatches(text)) {
    final before = text.substring(0, m.start).split('\n').last;
    final date = _date(_int(m, 4), int.parse(m[2] ?? m[3]!), _int(m, 1));
    if (_onlyLabelBefore.hasMatch(before) && date != null && _plausible(date, today)) {
      return DateReading(date, confidence: 1);
    }
  }
  return null;
}

/// Trennzeichen ohne Leerzeichen, verwechselte Zeichen vereinheitlicht.
String _plain(String separator) {
  final signs = separator.replaceAll(RegExp(r'\s'), '').replaceAll(RegExp(r'[,·•]'), '.');
  return signs.isEmpty ? ' ' : signs;
}

int _int(RegExpMatch m, int group) => int.parse(m[group]!);
int _year(String digits) => digits.length == 2 ? 2000 + int.parse(digits) : int.parse(digits);

DateTime? _date(int y, int m, int d) {
  if (m < 1 || m > 12 || d < 1) return null;
  final date = DateTime(y, m, d);
  return date.day == d && date.month == m ? date : null;
}

/// Was auf Lebensmitteln stehen kann, auch wenn sie seit Jahren im Schrank sind.
bool _plausible(DateTime date, DateTime today) =>
    date.isAfter(DateTime(today.year - 5, today.month, today.day)) &&
    date.isBefore(DateTime(today.year + 10, today.month, today.day));

/// Höchstens ein Jahr abgelaufen. Ältere Daten sind selten das gesuchte.
bool _recent(DateTime date, DateTime today) => date.isAfter(DateTime(today.year - 1, today.month, today.day));

/// Sammelt Lesungen aus mehreren Kamerabildern und gibt ein Datum erst frei,
/// wenn genug davon übereinstimmen. Ein einzelner OCR-Fehler reicht so nicht.
///
/// Nur Monat und Jahr zählen erst, wenn sie [_monthOnlyFor] lang ohne Tag zu
/// lesen waren, falls die OCR den Tag in einzelnen Bildern übersieht. Ein Tag
/// außerhalb des Bildes ist schon durch den Schutzrahmen ausgeschlossen.
class DateVote {
  static const _monthOnlyFor = Duration(milliseconds: 400);
  static const _maxGap = Duration(milliseconds: 500);
  static const _needed = 5;
  static const _window = 12;
  final List<DateReading?> _recent = [];
  DateReading? _pending;
  DateTime _since = DateTime(0), _lastSeen = DateTime(0);

  DateReading? add(DateReading? reading) {
    _recent.add(reading);
    if (_recent.length > _window) _recent.removeAt(0);
    if (reading == null) return null;
    final now = clock.now();
    if (reading != _pending || now.difference(_lastSeen) > _maxGap) {
      _pending = reading;
      _since = now;
    }
    _lastSeen = now;
    if (reading.monthOnly && now.difference(_since) < _monthOnlyFor) return null;
    final same = _recent.where((r) => r == reading).cast<DateReading>();
    final weight = same.fold(0, (sum, r) => sum + r.confidence);
    return same.length >= 2 && weight >= _needed ? reading : null;
  }

  void reset() {
    _recent.clear();
    _pending = null;
  }
}
