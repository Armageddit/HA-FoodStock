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
  'JAN': 1, 'FEB': 2, 'MAR': 3, 'MRZ': 3, 'MÄR': 3, 'MAE': 3, 'APR': 4, 'MAI': 5, 'MAY': 5, 'JUN': 6, //
  'JUL': 7, 'AUG': 8, 'SEP': 9, 'OKT': 10, 'OCT': 10, 'NOV': 11, 'DEZ': 12, 'DEC': 12,
};

final _bestBefore = RegExp(r'MHD|HALTBAR|VERBRAUCH|BEST|BBE?\b|BBD|EXP|USE BY|\bBIS\b|\bE:');
final _produced = RegExp(r'HERGESTELLT|HERST|PROD(?!UKT)|VERPACKT|ABGEF|ABPACK|\bMFG|\bPKD');

// Zeichen, die die OCR in Zahlen häufig verwechselt.
const _lookalikes = {'O': '0', 'Q': '0', 'D': '0', 'I': '1', 'L': '1', '|': '1', 'Z': '2', 'S': '5', 'B': '8'};

const _sep = r'(?:\s*[.,/\-·•]\s*|\s+)';
const _start = r'(?<!\d)(?<!\d[.,/\-])';
const _end = r'(?![\d]|[.,/\-]\d)';

// Vor Monat und Jahr darf nichts stehen, was ein Tag sein könnte: weder eine
// abgeschnittene Zahl noch ein falsch gelesenes „O4.“ oder ein Punkt ohne Tag.
const _noDayBefore = '(?<!$cutMark\\s*)(?<!(?:^|\\s)\\S{0,2}(?:[.,/]\\s*|-))';
const _notCutAfter = '(?!\\s*$cutMark)';

final _loneDigitAtEdge = RegExp('$cutMark\\s*\\d(?!\\d)|(?<!\\d)\\d\\s*$cutMark');

final _ymd = RegExp('$_start(20\\d{2})$_sep(\\d{1,2})$_sep(\\d{1,2})$_end');
final _dmy = RegExp('$_start(\\d{1,2})$_sep(\\d{1,2})$_sep(20\\d{2}|\\d{2})$_end');
final _dMonY = RegExp('$_start(\\d{1,2})[\\s.\\-/]*([A-ZÄ]{3})[A-ZÄ]*[\\s.\\-/]*(20\\d{2}|\\d{2})$_end');
final _monY = RegExp('$_noDayBefore(?<![A-ZÄ\\d])([A-ZÄ]{3})[A-ZÄ]*[\\s.\\-/]+(20\\d{2}|\\d{2})$_end$_notCutAfter');
final _my4 = RegExp('$_noDayBefore$_start(\\d{1,2})\\s*[./\\-]\\s*(20\\d{2})$_end$_notCutAfter');
final _my2 = RegExp('$_noDayBefore$_start(\\d{1,2})\\s*[./\\-]\\s*(\\d{2})$_end$_notCutAfter');
// Bei „12 05 2027“ verschluckt die OCR oft eine Lücke oder macht zwei Zeilen daraus.
final _gaps = RegExp(r'(?<!\d)(\d{2})(?:\s+(\d{2})\s*|(\d{2})\s+)(20\d{2})(?!\d)');
final _compact = RegExp(r'(?<!\d)(\d{2})(\d{2})(20\d{2}|\d{2})(?!\d)');

/// Sucht im OCR-Text das wahrscheinlichste Mindesthaltbarkeitsdatum.
///
/// Unmögliche Tage (31.02.) und Daten weit außerhalb von [now] werden
/// verworfen. Stehen mehrere Daten im Bild, zählt zuerst ein Schlüsselwort wie
/// „MHD“, dann die Eindeutigkeit des Formats, dann das spätere Datum.
DateReading? parseBestBefore(String text, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final candidates = <(DateReading, int)>[];
  var keywordAbove = 0;

  for (final rawLine in text.toUpperCase().split('\n')) {
    final keyword = _bestBefore.hasMatch(rawLine) ? 1 : (_produced.hasMatch(rawLine) ? -1 : 0);
    // Oft steht „MHD:“ in der Zeile über dem Datum.
    final context = keyword != 0 ? keyword : keywordAbove;
    final found = _readLine(_fixDigits(rawLine), context > 0, today);
    for (final reading in found) {
      final confidence = context > 0 ? 3 : (context < 0 ? 1 : reading.confidence);
      candidates.add((
        DateReading(reading.date, monthOnly: reading.monthOnly, confidence: confidence),
        context * 10 + reading.confidence,
      ));
    }
    keywordAbove = found.isEmpty ? keyword : 0;
  }
  if (candidates.isEmpty) {
    final m = _gaps.firstMatch(text);
    final date = m == null ? null : _date(_int(m, 4), int.parse(m[2] ?? m[3]!), _int(m, 1));
    return date != null && _plausible(date, today) ? DateReading(date, confidence: 1) : null;
  }
  candidates.sort((a, b) {
    final byScore = b.$2.compareTo(a.$2);
    return byScore != 0 ? byScore : b.$1.date.compareTo(a.$1.date);
  });
  return candidates.first.$1;
}

/// Ersetzt verwechselte Buchstaben, aber nur in Wörtern, die Ziffern enthalten
/// und keinen Monatsnamen.
String _fixDigits(String line) => line.replaceAllMapped(RegExp(r'[^\s]+'), (m) {
      final word = m[0]!;
      if (!word.contains(RegExp(r'\d')) || _months.keys.any(word.contains)) return word;
      // „L1234“ ist eine Losnummer und „MHD:12.05.27“ enthält ein Schlüsselwort.
      return word.replaceAllMapped(
        RegExp(r'(?<=[\d.,/\-])[OQDIL|ZSB]+(?=[\d.,/\-]|$)|(?<=^|[:.,/\-])[OQDIL|ZSB](?=\d[.,/\-])'),
        (c) => c[0]!.split('').map((ch) => _lookalikes[ch] ?? ch).join(),
      );
    });

List<DateReading> _readLine(String line, bool keyword, DateTime today) {
  final result = <DateReading>[];
  // Einer einzelnen Ziffer am Bildrand fehlt vielleicht die zweite.
  var rest = line.replaceAll(_loneDigitAtEdge, cutMark);

  void collect(RegExp pattern, DateReading? Function(RegExpMatch) read) {
    rest = rest.replaceAllMapped(pattern, (m) {
      final reading = read(m as RegExpMatch);
      if (reading == null || !_plausible(reading.date, today)) return m[0]!;
      result.add(reading);
      return ' # '; // Treffer entfernen, damit „05/27“ nicht erneut aus „12/05/27“ gelesen wird.
    });
  }

  DateReading? full(int y, int m, int d, int confidence) {
    final date = _date(y, m, d);
    return date == null ? null : DateReading(date, confidence: confidence);
  }

  DateReading? month(int y, int m, int confidence) {
    if (m < 1 || m > 12) return null;
    return DateReading(DateTime(y, m + 1, 0), monthOnly: true, confidence: confidence);
  }

  collect(_ymd, (m) => full(_int(m, 1), _int(m, 2), _int(m, 3), 3));
  collect(_dmy, (m) {
    final year = _year(m[3]!);
    final reading = full(year, _int(m, 2), _int(m, 1), m[3]!.length == 4 ? 3 : 2);
    if (reading != null && _plausible(reading.date, today)) return reading;
    // Seltener: JJ.MM.TT, nur für nahe Jahre, sonst würde aus „31.02.27“ das Jahr 2031.
    if (m[1]!.length != 2 || m[3]!.length != 2 || _year(m[1]!) > today.year + 3) return null;
    return full(_year(m[1]!), _int(m, 2), _int(m, 3), 1);
  });
  collect(_dMonY, (m) {
    final mon = _months[m[2]];
    return mon == null ? null : full(_year(m[3]!), mon, _int(m, 1), 3);
  });
  collect(_monY, (m) {
    final mon = _months[m[1]];
    return mon == null ? null : month(_year(m[2]!), mon, 2);
  });
  collect(_my4, (m) => month(_int(m, 2), _int(m, 1), 2));
  collect(_my2, (m) => month(_year(m[2]!), _int(m, 1), 1));
  // Ziffern ohne Trennzeichen könnten auch eine Losnummer sein.
  if (keyword) collect(_compact, (m) => full(_year(m[3]!), _int(m, 2), _int(m, 1), 2));
  return result;
}

int _int(RegExpMatch m, int group) => int.parse(m[group]!);
int _year(String digits) => digits.length == 2 ? 2000 + int.parse(digits) : int.parse(digits);

DateTime? _date(int y, int m, int d) {
  if (m < 1 || m > 12 || d < 1) return null;
  final date = DateTime(y, m, d);
  return date.day == d && date.month == m ? date : null;
}

bool _plausible(DateTime date, DateTime today) =>
    date.isAfter(DateTime(today.year - 1, today.month, today.day)) &&
    date.isBefore(DateTime(today.year + 10, today.month, today.day));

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
