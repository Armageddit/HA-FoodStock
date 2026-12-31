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

final _bestBefore = RegExp(r'MHD|HALTBAR|VERBRAUCH(?!ER)|BEST(?!E)|BBE?\b|BBD|EXP(?![EOR])|USE BY|\bBIS\b|\bE:');
// „Tiefgefroren“, „in Deutschland hergestellt“ und „unter Schutzatmosphäre
// verpackt“ stehen oft über dem MHD. Es zählt nur, worauf ein Datum folgen soll.
final _produced = RegExp(
    r'(?:HERGESTELLT|PRODUZIERT|PRODUCED|(?:VER|GE)PACKT|PACKED|ABGEF.LLT|(?<!TIEF)GEFROREN|GEERNTET|GESCHLACHTET|GELEGT)'
    r'(?=\s*(?:AM\b|ON\b|:|\d|#))|'
    r'(?:\bHERST(?:ELL(?:UNGS?)?)?|\bPROD(?:U[KC]TIONS?)?|VERPACKUNGS|ABPACK|ABF.LL)[\s.\-]*(?:DAT(?:UM|E)\b|[:\d#]|$)|'
    r'\bPACK(?:ING)? DATE|\bMF[GD]\b(?!\.? BY)|\bPKD\b');

// Zeichen, die die OCR in Zahlen häufig verwechselt.
const _lookalikes = {'O': '0', 'Q': '0', 'D': '0', 'I': '1', 'L': '1', '|': '1', 'Z': '2', 'S': '5', 'B': '8'};

// Losnummern und Uhrzeiten werden vor dem Lesen durch „####“ ersetzt. „L4“
// bleibt stehen, das könnte auch eine falsch gelesene 14 sein.
final _lot = RegExp(r'(?<![A-ZÄÖÜ])(?!L\s?\d(?!\S))(?:LOT|LOS|CHARGEN?|CH|BATCH|PARTIE|L)'
    r'(?:[\s.\-]*(?:NUMMER|NR|NO|CODE|B))?[\s.:\-]*[A-Z]{0,2}[\-/]?\d\S*');
final _time = RegExp(r'(?:(?<=\d)[/\-]|(?<![\d.,:/\-]))\d{1,2}:\d{2}(?::\d{2})?(?!\d|[.,:/\-]\d)');

const _sep = r'((?:\s*[.,/\-·•]){1,2}\s*|\s+)';
const _start = r'(?<!\d)(?<!\d[.,:/\-])';
const _end = r'(?!\d|[.,:/\-]\d)';
// „20“ am Ende ist immer der Anfang von „2027“, nie das Jahr 2020.
const _year2 = r'(?!20)\d{2}';
const _notCutAfter = '(?!\\s*$cutMark)';
const _noUnit = r'(?!\s*(?:%|°|€|EUR|UHR|K?G\b|[MC]L\b|KCAL|KJ))';

final _loneDigitAtEdge = RegExp('$cutMark\\s*\\d(?!\\d)|(?<!\\d)\\d\\s*$cutMark');

final _ymd = RegExp('$_start(20\\d{2})$_sep(\\d{2})$_sep(\\d{2})$_end');
final _dmy = RegExp('$_start(?<!\\b20\\s+)(\\d{1,2})$_sep(\\d{1,2})$_sep(20\\d{2}|$_year2)$_end');
final _dMonY = RegExp('$_start(\\d{1,2})([\\s.\\-/]*)([A-ZÄÖÜ]{3,})[\\s.\\-/]*(20\\d{2}|$_year2)$_end');
final _monY = RegExp('(?<![A-ZÄÖÜ\\d])([A-ZÄÖÜ]{3,})[\\s.\\-/]+(20\\d{2}|$_year2)$_end$_notCutAfter$_noUnit');
final _my4 = RegExp('$_start(\\d{1,2})\\s*[./\\-]\\s*(20\\d{2})$_end$_notCutAfter');
final _my2 = RegExp('$_start(\\d{1,2})\\s*[./\\-]\\s*($_year2)$_end$_notCutAfter$_noUnit');
// Bei „12 05 2027“ verschluckt die OCR oft eine Lücke oder macht zwei Zeilen daraus.
final _gaps = RegExp('(?<!\\d)(\\d{2})(?:\\s+(\\d{2})\\s*|(\\d{2})\\s+)(20\\d{2})$_end');
final _compact = RegExp('(?<!\\d)(\\d{2})(\\d{2})(20\\d{2}|$_year2)(?!\\d)');

// Was vor einem Datum stehen darf, ohne dass davor eine Ziffer fehlen könnte:
// nichts, etwas schon Erkanntes, ein Schlüsselwort oder ein ganzes Wort.
final _cleanBefore = RegExp(r'(?:^|#|\b(?:BBE?:?|BY:?|E:)|(?:MHD|EXP|BBD|BIS)[.\-]|[A-ZÄÖÜ]{3,}(?:[.\-](?=\s)|\s*:)?)'
    r'\s*(?:-\s+)?$');
final _onlyLabelBefore = RegExp('^\\s*\$|(?:${_bestBefore.pattern})[^\\d#$cutMark]*\$');

// Ein Tag oder der Anfang eines Datums, abgetrennt in einer eigenen Textzeile
// oder am Ende der Zeile davor: „14.“ neben „02.2027“ oder „12.0“ vor „5.2027“.
final _loneDay = RegExp('^\\s*(?=\\S*\\d)[^\\s#$cutMark]{1,2}\\s*[.,:/\\-]?\\s*\$');
final _dayAtEnd = RegExp(r'(?:(?<!\d)\d{1,3}\s*[.,:/\-]?|\d[.,/\-]\s?\S?)\s*$');

/// Sucht im OCR-Text das wahrscheinlichste Mindesthaltbarkeitsdatum.
///
/// Ein falsches Datum ist schlimmer als keines. Unmögliche Tage (31.02.), Daten
/// weit außerhalb von [now], Herstelldaten und alles, wovor eine Ziffer fehlen
/// könnte, werden deshalb verworfen. Stehen mehrere Daten im Bild, zählt zuerst
/// ein Schlüsselwort wie „MHD“, dann die Eindeutigkeit des Formats, dann das spätere
/// Datum. Abgelaufene Daten werden als solche zurückgegeben, nie umgedeutet.
DateReading? parseBestBefore(String text, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final lines = [
    for (final line in text.toUpperCase().split('\n'))
      if (line.trim().isNotEmpty) _prepare(line),
  ];
  final dayAlone = lines.any(_loneDay.hasMatch);
  final candidates = <(DateReading, int)>[];
  DateReading? digitsOnly;
  // Schlüsselwörter, deren Datum noch fehlt. Oft steht „MHD:“ in der Zeile darüber,
  // bei zwei Spalten auch „Hergestellt am“ und „Haltbar bis“ hintereinander.
  final open = <int>[];

  for (final (i, line) in lines.indexed) {
    final labels = _labels(line);
    final keyword = open.contains(1) || labels.any((l) => l.kind > 0);
    final dayBefore = dayAlone || i > 0 && _dayAtEnd.hasMatch(lines[i - 1]);
    final found = _readLine(line, keyword, today)..removeWhere((f) => f.short && dayBefore);
    for (final (n, (:at, :reading, :short)) in found.indexed) {
      final label = labels.where((l) => l.at < at).lastOrNull?.kind ??
          (open.isNotEmpty ? open[math.min(n, open.length - 1)] : labels.firstOrNull?.kind ?? 0);
      if (label < 0) continue;
      // Bei „4.02.“ kann die OCR eine Ziffer übersehen haben. Das zeigt erst der
      // Vergleich mehrerer Bilder, auch mit Schlüsselwort.
      final sure = label > 0 && (reading.monthOnly || !short);
      candidates.add((
        DateReading(reading.date, monthOnly: reading.monthOnly, confidence: sure ? 3 : reading.confidence),
        label * 10 + (_recent(reading.date, today) ? reading.confidence : 0),
      ));
    }
    if (found.isEmpty && keyword) digitsOnly ??= _readCompact(line, today);
    if (found.isNotEmpty) {
      open.removeRange(0, math.min(found.length, open.length));
    } else if (labels.isEmpty) {
      open.clear();
    } else {
      open.addAll(labels.map((l) => l.kind));
    }
  }
  if (candidates.isEmpty) return digitsOnly ?? _readGaps(lines, today);
  candidates.sort((a, b) {
    final byScore = b.$2.compareTo(a.$2);
    return byScore != 0 ? byScore : b.$1.date.compareTo(a.$1.date);
  });
  return candidates.first.$1;
}

/// Berichtigt verwechselte Zeichen und verdeckt, was sicher kein Datum ist.
/// Die Länge der Zeile bleibt danach gleich.
String _prepare(String line) => _fixDigits(line)
    // Einer einzelnen Ziffer am Bildrand fehlt vielleicht die zweite.
    .replaceAll(_loneDigitAtEdge, cutMark)
    .replaceAllMapped(_time, _hide)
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

/// Schlüsselwörter der Zeile von links nach rechts: 1 für haltbar bis, -1 für
/// hergestellt am. „Mindestens haltbar bis“ zählt nur einmal.
List<({int at, int kind})> _labels(String line) {
  final all = [
    for (final m in _bestBefore.allMatches(line)) (at: m.start, kind: 1),
    for (final m in _produced.allMatches(line)) (at: m.start, kind: -1),
  ]..sort((a, b) => a.at.compareTo(b.at));
  return [
    for (final (i, label) in all.indexed)
      if (i == 0 || all[i - 1].kind != label.kind) label,
  ];
}

typedef _Found = ({int at, DateReading reading, bool short});

/// Alle Daten der Zeile von links nach rechts. [_Found.short] heißt: Der Tag
/// fehlt oder ist einstellig, davor könnte also noch etwas stehen.
List<_Found> _readLine(String line, bool keyword, DateTime today) {
  final result = <_Found>[];
  var rest = line;

  void collect(RegExp pattern, DateReading? Function(RegExpMatch m, String before, bool alone) read) {
    rest = rest.replaceAllMapped(pattern, (m) {
      final before = m.input.substring(0, m.start);
      final alone = !RegExp(r'[^\s#]').hasMatch(before + m.input.substring(m.end));
      final reading = read(m as RegExpMatch, before, alone);
      if (reading == null || !_plausible(reading.date, today)) return m[0]!;
      result.add((at: m.start, reading: reading, short: reading.monthOnly || m[1]!.length == 1));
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

  collect(_ymd, (m, _, alone) {
    if (_plain(m[2]!) == ' ' && !keyword && !alone) return null;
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
    // „6 x 12 05/2027“ ist eine Zahl neben Monat und Jahr.
    if (first == ' ' && second != ' ' && second != '.') return null;
    if (short && (spaced ? !keyword && !alone : first != second)) return null;
    return full(_year(year), _int(m, 3), _int(m, 1), short && spaced || day.length == 1 ? 1 : (short ? 2 : 3));
  });
  collect(_dMonY, (m, before, _) {
    final mon = _month(m[3]!), loose = m[2]!.isNotEmpty && m[2]!.trim().isEmpty;
    if (mon == null || !_startsClean(before, m[1]!, afterSpace: !loose)) return null;
    return full(_year(m[4]!), mon, _int(m, 1), m[1]!.length == 1 ? 1 : 3);
  });
  collect(_monY, (m, before, alone) {
    final mon = _month(m[1]!);
    if (mon == null || !_startsClean(before, m[1]!) || m[2]!.length == 2 && !keyword && !alone) return null;
    return month(_year(m[2]!), mon, 2);
  });
  collect(_my4, (m, before, _) => _startsClean(before, m[1]!) ? month(_int(m, 2), _int(m, 1), 2) : null);
  // Ohne Schlüsselwort sind zwei kurze Zahlen auch oft ein Preis oder eine Uhrzeit.
  collect(_my2, (m, before, alone) =>
      _startsClean(before, m[1]!) && (keyword || alone) ? month(_year(m[2]!), _int(m, 1), 1) : null);
  return result..sort((a, b) => a.at.compareTo(b.at));
}

/// Ob ein Datum mit [digits] beginnt oder [before] noch ein Teil davon sein
/// könnte: „1 4.02.“, „T4.02.“ oder „12:05.2027“. Vor einem zweistelligen Tag
/// darf mit einem Leerzeichen Abstand auch anderes stehen ([afterSpace]).
bool _startsClean(String before, String digits, {bool afterSpace = false}) {
  if (digits.length == 1) {
    return _cleanBefore.hasMatch(before) && !RegExp(r'#\s*(?:-\s+)?$|[A-ZÄÖÜ]$').hasMatch(before);
  }
  return _cleanBefore.hasMatch(before) || afterSpace && RegExp(r'(?:^|(?<!\d\s*[.,/\-]\s*)\s)\(?$').hasMatch(before);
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
  if (lines.any(_produced.hasMatch)) return null;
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
