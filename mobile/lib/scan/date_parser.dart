import 'dart:math' as math;

import 'package:clock/clock.dart';

import 'text_layout.dart' show cutMark, unclearMark;

/// Ob ein gelesenes Datum auch das Herstelldatum sein könnte, während das MHD
/// noch nicht im Bild ist. [no]: Es liegt in der Zukunft, oder „MHD“ steht direkt
/// davor. [unlikely]: Es ist erreicht oder vorbei, „MHD“ steht in der Zeile
/// darüber. [likely]: Es ist erreicht oder vorbei, und ein Schlüsselwort fehlt,
/// oder am Bildrand ist zu sehen, dass noch ein Datum folgt.
enum MaybeMade { no, unlikely, likely }

/// Ein aus OCR-Text gelesenes Mindesthaltbarkeitsdatum.
class DateReading {
  final DateTime date;

  /// Nur Monat und Jahr waren aufgedruckt, [date] ist dann der Monatsletzte.
  final bool monthOnly;

  /// Nur Tag und Monat waren aufgedruckt, das Jahr ist ergänzt.
  final bool yearAdded;

  /// Davor steht etwas, das der falsch gelesene Tag sein könnte.
  final bool maybeDay;

  /// Verlässlichkeit von 1 (mehrdeutig) bis 3 (Schlüsselwort oder volles Jahr).
  final int confidence;

  final MaybeMade maybeMade;

  const DateReading(this.date,
      {this.monthOnly = false,
      this.yearAdded = false,
      this.maybeDay = false,
      required this.confidence,
      this.maybeMade = MaybeMade.no});

  /// Ob vom Datum etwas fehlen könnte. Dann zählt es erst, wenn das Bild ruhig steht.
  bool get incomplete => yearAdded || maybeDay;

  DateReading _with({required int confidence, MaybeMade? maybeMade}) => DateReading(date,
      monthOnly: monthOnly, yearAdded: yearAdded, maybeDay: maybeDay, //
      confidence: confidence, maybeMade: maybeMade ?? this.maybeMade);

  /// Dasselbe Datum, höchstens so verlässlich wie [most].
  DateReading limited(int most) => _with(confidence: math.min(confidence, most));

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
final _monthWord = RegExp('(?<![A-ZÄÖÜ])(?:${[
  for (final name in _months.keys)
    for (var n = 3; n <= name.length; n++) name.substring(0, n),
].join('|')})(?![A-ZÄÖÜ])');
int? _month(String word) => _months.entries.where((e) => e.key.startsWith(word)).firstOrNull?.value;

// Schlüsselwörter und wofür sie stehen. Aus „haltbar“ in schmaler Schrift macht
// die OCR oft „hatbar“. Ein bloßes „bis“ kann auch zu einer
// Aktion gehören und zählt deshalb weniger als „MHD“.
const _bestBefore = 2, _until = 1, _produced = -1, _otherDate = -2;

const _bestBeforeWords =
    r'MHD|HA[LFIT1]?TB(?:AR)?|VERBR(?:AUCH(?!ER)|\b|(?=DAT))|MINDESTH\b|HOUDB(?:AAR)?|VERFALL|ABLAUFDAT(?:UM)?|BEST(?!E|\.|AND|IMM)|'
    r'BBE?\b|BBD|EXP(?![EOR])|USE BY|\bE:';
// „edatum“ ist ein abgeschnittenes „Legedatum“, „sdatum“ könnte alles sein und
// „HB-Datum“ ist das MHD.
const _wordEnd = '[A-ZÄÖÜ]?[A-RT-ZÄÖÜ]';
final _labelWords = {
  // „Siehe Deckel“ heißt: Das Datum steht woanders. „3 Tage haltbar“ ist keins.
  RegExp('(?<!\\d\\s*TAGE?\\s+)(?:$_bestBeforeWords)(?![^\\d#]*\\b(?:SIEHE|SEE)\\b)'): _bestBefore,
  // „Bis zu 3 Tage“ und „bis +7 °C“ nennen kein Datum.
  RegExp(r'\bBIS\b(?!\s*(?:ZU\b|MAX\b|#)|[^\d#]*\bSIEHE\b)'): _until,
  // „Tiefgefroren“, „in Deutschland hergestellt“ und „unter Schutzatmosphäre
  // verpackt“ stehen oft über dem MHD. Es zählt nur, worauf ein Datum folgen soll,
  // auch wenn am Bildrand der Anfang des Wortes fehlt: „efüllt 12.10.26“.
  RegExp(r'(?:LLT|CKT|DUZIERT|DUCED|PACKED|(?<!TIEF)GEFROREN|GEERNTET|GESCHLACHTET|GELEGT)'
      r'(?=\s*(?:ON\b|:|\d|#))|(?<!\bBIS )\bAM\b(?=\s*(?:[:\d#]|$))|'
      r'(?:\bHERST(?:ELL(?:UNGS?)?)?|\bPROD(?:U[KC]TIONS?)?|VERPACKUNGS|\bVERP|ABPACK|ABF.LL)'
      r'[\s.\-]*(?:DAT(?:UM|E)\b|[:\d#]|$)|'
      // Röstdatum, Legedatum, Pack.Dat. und alle anderen außer dem Haltbarkeitsdatum
      '(?<![A-ZÄÖÜ.\\-])(?!\\S*(?:$_bestBeforeWords|KEITS)|ENDDAT)(?:[A-ZÄÖÜ]{3,}[.\\-]*|$_wordEnd)DAT(?:UM)?\\b|'
      r'\b(?:EINSENDE|TEILNAHME|AKTIONS|ANNAHME)SCHLUSS|\bPACK(?:ING)? DATE|\bMF[GD]\b(?!\.? BY)|\bPKD\b'): _produced,
  RegExp(r'AKTION|ANGEBOT|COUPON|EINL.S|EINSENDE|G.LTIG|GEWINN|GUTSCHEIN|RABATT|TEILNAHME|ZEITRAUM|\bERNTE|\bREZEPT|'
      // „Code eingeben bis“, aber nicht „Lot Code 1234“
      r'\bSTAND\b|\bANAL[YI]S|\bCODE\b(?=[^\d#]*\bBIS\b)'): _otherDate,
};

// Zeichen, die die OCR in Zahlen häufig verwechselt.
const _lookalikes = {'O': '0', 'Q': '0', 'D': '0', 'I': '1', 'L': '1', '|': '1', 'Z': '2', 'S': '5', 'B': '8'};

// Losnummern und Uhrzeiten werden vor dem Lesen durch „####“ ersetzt. „L4“
// bleibt stehen, das könnte auch eine falsch gelesene 14 sein. „1 L“ am Anfang,
// „6 x 1 L“, „0,5 L“ und „Milch 1 L“ sind Mengen, „Linie 1 L 19.08.26“ nicht.
// Ein einzelner Buchstabe dahinter gehört zur Losnummer.
const _lotWord = r'(?:LOT|LOS|CHARGEN?|CH|BATCH|PARTIE|L)(?:[\s.\-]*(?:NUMMER|NR|NO|CODE|B))?[\s.:\-]*';
const _drink = r'(?:MILCH|SAHNE|SAFT|NEKTAR|WASSER|SCHORLE|COLA|LIMO(?:NADE)?|DRINK|GETR.NK|TEE|SIRUP|ESSIG|ÖL|'
    r'INHALT|F.LLMENGE|NETTO|FETT|%|^E)[\s:]*';
const _amount = '(?:(?:^|\\d\\s?X|$_drink)\\s*\\d|'
    r'(?<![\d.,])(?:\d[.,]\d|0\.\d\d|\d,\d\d))\s';
final _lot = RegExp('(?<![A-ZÄÖÜ])(?<!$_amount)(?!L\\s?\\d(?!\\S))'
    '$_lotWord[A-Z]{0,2}[\\-/]?\\d\\S*(?:\\s[A-Z](?!\\S))?');
// „MHD/Los-Nr.: 12.05.2027“: Hier ist das MHD zugleich die Losnummer. In
// „MHD (L 19.08.26)“ und „MHD/L 11.27“ steht eher nur die Losnummer.
final _dateAsLot = RegExp('(?<=(?:$_bestBeforeWords|\\bBIS\\b)[A-ZÄÖÜ]*\\s*[/=+&]\\s*)$_lotWord'
    r'(?=\d{1,2}\s?(?:[.,/\-]\s?\d{1,2}\s?[.,/\-]\s?(?:20)?|[.,/\-]\s?20|[/\-]\s?)\d{2}(?!\d))');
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
// „13.01“ auf Eiern: Was höchstens drei Monate hält, braucht kein Jahr. Dahinter
// darf nichts stehen, das ein schlecht gelesenes Jahr sein könnte.
final _dm = RegExp('$_start(\\d{2})\\s?\\.\\s?(\\d{2})\\.?(?=\\s*\$|\\s+[A-ZÄÖÜ][^\\d#$cutMark]*\$)$_noUnit');
// Ein Jahr irgendwo im Text könnte dazugehören, auch hinter einer Losnummer.
final _restYear = RegExp(r'(?<!\d)20\d{2}(?!\d)|^\s*(?:[.,/\-]\s*\d{2}(?!\d)|\d{2}\s*$)');
// Bei „12 05 2027“ verschluckt die OCR oft eine Lücke oder macht zwei Zeilen daraus.
final _gaps = RegExp('(?<!\\d)(\\d{2})(?:\\s+(\\d{2})\\s*|(\\d{2})\\s+)(20\\d{2})$_end');
final _compact = RegExp('(?<!\\d)(\\d{2})(\\d{2})(20\\d{2}|$_year2)(?!\\d)');

// Was vor einem Datum stehen darf, ohne dass davor eine Ziffer fehlen könnte:
// nichts, etwas schon Erkanntes, ein Schlüsselwort oder ein ganzes Wort.
final _cleanBefore = RegExp(r'(?:^|#|\b(?:BBE?:?|BY:?|E:|DE:)|(?:MHD|EXP|BBD|BIS)[.\-]|[A-ZÄÖÜ]{3,}(?:[.\-](?=\s)|\s*:)?)'
    r'\s*(?:-\s+)?$');
// „R1 12/2027“: ein Kürzel der Abfüllung, kein falsch gelesener Tag. Ein Punkt
// geht beim Lesen leicht verloren, dann könnte „T4 02.2027“ der 14.02. sein. Dort
// zählen nur Buchstaben, die keiner Ziffer ähneln, und längere Nummern.
const _noDigit = '[HKMNPRVWX]';
final _codeBeforeDot = RegExp('(?:^|[\\s#])(?:$_noDigit[A-Z\\d]|[A-ZÄÖÜ]{0,4}\\d{3,})\\s+\$');
// Ein verlorener Schrägstrich ist seltener. Nur was wie ein Tag aussieht, bleibt
// offen: „O5 06/2028“ oder „141 02/2027“.
final _codeBeforeSlash = RegExp('(?:^|[\\s#])(?!$_bestBeforeWords|BIS)(?![0-3ODQILTZ][\\dOQILSZB]?[17IL]?\\s)(?:$_noDigit|[A-ZÄÖÜ][A-Z\\d]+|\\d{3,})\\s+\$');
final _maybeDayBefore = RegExp(r'(?:^|[\s#])(?=\S*[A-Z])[A-Z\d]{1,2}\s+$');
bool _codeBefore(String before, String date) =>
    !date.contains('-') && // eher eine Telefonnummer
    (date.contains('/') ? _codeBeforeSlash : _codeBeforeDot).hasMatch(before);

final _onlyLabelBefore = RegExp('^\\s*\$|(?:$_bestBeforeWords|\\bBIS\\b)[^\\d#$cutMark]*\$');

/// Direkt hinter dem Schlüsselwort, höchstens „Ende“ oder „Date“ dazwischen. Ein
/// anderes Zeichen wie in „EXP ? 08 2027“ kann der falsch gelesene Tag sein. Jedes
/// Wort darf nur auf eine Art zerlegbar sein, sonst dauert die Suche ewig.
final _labelJustBefore = RegExp('(?:$_bestBeforeWords)(?:KEIT|HEID|EN|BIS|ENDE?|OF|BY|BEFORE|IRY|S?DAT(?:UM|E)?|'
    r'[\s:]|\.(?!\s*\.)|[/\-](?=\s*[A-ZÄÖÜ]))*$');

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
final _yearAlone = RegExp(r'^\s*[.,/\-]?\s*20\d{2}\s*(?:$|#)');
// „29 01 28“ und „4.3.27“ zählen nicht überall, könnten aber ein Datum sein.
final _maybeDate = RegExp(r'\d{1,2}[.,/\-\s]+\d{1,2}[.,/\-\s]+(?:20)?\d{2}(?!\d)');

// „19.08.26 / 19.08.27“ und „08/2026 - 08/2027“
const _oneOfPair = r'(?:\d{1,2}([.,/\-])\d{1,2}\#(?:20\d{2}|(?!20)\d{2})|\d{2}[./\-]20\d{2})';
final _pair = RegExp('$_start(${_oneOfPair.replaceFirst('#', '2')})\\s*([/&+|\\-–])\\s*'
    '(${_oneOfPair.replaceFirst('#', '5')})$_end$_noPrice');
// Hinter einem alten Datum geht es weiter, vielleicht mit dem MHD.
final _moreBehind = RegExp('[/&+|\\-–]\\s*(?:\$|\\d)|(?<!\\d)20\\d{2}(?!\\d)|(?:$_bestBeforeWords)\\D*[\\d$cutMark]|'
    '${_maybeDate.pattern}');
// „04.01. …“: Am Bildrand steht noch ein Datum. „… ROD/EXP: 19.08.26“ und
// „… EXP: 19.08.26“: Vielleicht folgen zwei.
final _cutDate = RegExp('\\d{1,2}[./\\-]\\s*(?:\\d{1,2}[./\\-]\\s*)?$cutMark');
final _cutPair = RegExp('$cutMark\\s*(?:[A-ZÄÖÜ.]*\\s*[/&+]|EXP)');
// Ein Stück Datum hinter „MHD“ und eine Zeile darunter ganz ohne Buchstaben
final _pieceBehind = RegExp('\\d\\s?[./\\-]|$cutMark');
final _pieceBelow = RegExp('^(?=.*[\\d$cutMark])[^A-ZÄÖÜ]*\$');
// „Abgefüllt/MHD“ und „Verpackt“ am Zeilenende, aber nicht „unter Schutzatmosphäre verpackt“
final _madeBeside = RegExp('(?:LLT|(?<!PH.RE VERPA)CKT|DUZIERT|\\bP?R?OD)\\.?\\s*(?:\$|$cutMark|[/&+]|\\b(?:AM|ON)\\b)');
// „Verpackt am“ oder „PROD/EXP“, ohne dass gleich ein Datum folgt
final _madeAlone = RegExp('(?:\\b(?:AM|ON|PROD|MF[GD]|HERST|VERP)\\b|(?:LLT|CKT)\\s*:)[\\s.:]*'
    '(?:\$|$cutMark|[/&+\\-–]\\s*[^\\s\\d#])');

/// Sucht im OCR-Text das wahrscheinlichste Mindesthaltbarkeitsdatum.
///
/// Ein falsches Datum ist schlimmer als keines. Unmögliche Tage (31.02.), Daten
/// weit außerhalb von [now], Herstelldaten und alles, wovor eine Ziffer fehlen
/// könnte, werden deshalb verworfen. Stehen mehrere Daten im Bild, zählt zuerst
/// ein Schlüsselwort wie „MHD“, dann die Eindeutigkeit des Formats, dann das spätere
/// Datum. Bleibt offen, welches das Herstelldatum ist, gibt es kein Ergebnis.
/// Abgelaufene Daten werden als solche zurückgegeben, nie umgedeutet. Ob es auch
/// das Herstelldatum sein könnte, sagt [DateReading.maybeMade].
DateReading? parseBestBefore(String text, {DateTime? now}) {
  if (text.startsWith(unclearMark)) return null;
  final time = now ?? DateTime.now(), today = DateTime(time.year, time.month, time.day);
  final reading = _parse(text, today);
  if (reading != null) return reading;
  final repaired = _repair(text);
  return repaired == null ? null : _parse(repaired, today)?._with(confidence: 1);
}

// „112029“, „1804.2029“ und „27.88.2829“: Bei Punktschrift übersieht die OCR oft
// ein Trennzeichen und liest eine durchgestrichene Null als 8 oder 9.
final _looseDate = RegExp(r'(?<![A-ZÄÖÜ\d.,:/\-])(?:(\d{2})([./\-]?))?(\d{2})([./\-]?)(2[089]\d{2})(?!\d|[.,:/\-]\d)');

/// Kürzel wie „P2“, aber nicht „NR“, „PK“ oder eine Füllmenge.
final _codeJustBefore = RegExp('(?:^|[\\s#])$_noDigit\\d\\s+\$');

/// Der Text mit ergänzten Trennzeichen und Nullen oder null, wenn nichts zu
/// ergänzen ist. Was sich auf zwei Arten lesen lässt, bleibt stehen.
String? _repair(String text) {
  // In „MAY 112028“ ist die 11 der Tag.
  if (_monthWord.hasMatch(text.toUpperCase())) return null;
  var changed = false;
  final lines = [
    for (final line in text.toUpperCase().split('\n'))
      _fixDigits(line).replaceAllMapped(_looseDate, (m) {
        final [day, sep1, month, sep2, year] = m.groups([1, 2, 3, 4, 5]);
        // Ganz ohne Trennzeichen ist es auch leicht eine andere Nummer.
        final bare = (sep1 ?? '').isEmpty && sep2!.isEmpty;
        if (bare && RegExp(r'\d{3}').hasMatch(m.input.replaceRange(m.start, m.end, ''))) return m[0]!;
        var d = day, mon = month!;
        if (RegExp('[89]').hasMatch(mon[0])) mon = '0${mon[1]}';
        // „81“ kann auch der 31. sein und „88“ der 30.
        if (d != null && RegExp('[89][2-7]').hasMatch(d)) d = '0${d[1]}';
        final y = '20${year!.substring(2)}';
        // Außer hinter „P2“ und ähnlichen Kürzeln, dort steht oft Monat und Jahr.
        if (bare && y != year && !_codeJustBefore.hasMatch(m.input.substring(0, m.start))) return m[0]!;
        // Dann könnte die 18 auch eine 10 sein.
        if ((d != day || mon != month || y != year) && d != null && RegExp('[12][89]').hasMatch(d)) return m[0]!;
        final sign = [sep1 ?? '', sep2!, '.'].firstWhere((s) => s.isNotEmpty);
        final fixed = [?d, mon, y].join(sign);
        changed |= fixed != m[0];
        return fixed;
      }),
  ];
  return changed ? lines.join('\n') : null;
}

DateReading? _parse(String text, DateTime today) {
  final readable = [
    for (final line in text.toUpperCase().split('\n'))
      if (line.trim().isNotEmpty) _fixDigits(line.replaceAllMapped(_gluedLetter, (m) => '${m[1]} ')),
  ];
  final lines = readable.map(_hideOthers).toList();
  final maybeLot = readable.any(_dateAsLot.hasMatch), yearAlone = lines.any(_yearAlone.hasMatch);
  final cutDate = lines.any(_cutDate.hasMatch);
  final dayNearby = lines.any(_loneDayWithSign.hasMatch);
  final candidates = <_Candidate>[];
  DateReading? digitsOnly;
  // Schlüsselwörter, deren Datum noch fehlt. Oft steht „MHD:“ in der Zeile darüber,
  // bei zwei Spalten auch „Hergestellt am“ und „Haltbar bis“ hintereinander.
  final open = <int>[];
  var openCut = false; // Hinter dem Schlüsselwort darüber fehlt am Bildrand etwas.
  final columns = <_Candidate>[]; // Daten, deren Spalte noch nicht feststeht
  var unsure = false; // Am MHD steht etwas, das nicht sicher zu lesen ist.
  _Candidate? below; // zuletzt gelesenes Datum unter einem Schlüsselwort
  var waiting = false, missed = false; // Hinter oder unter „MHD“ steht nur ein Stück Datum.
  var madeAlone = lines.any(_madeAlone.hasMatch); // „Verpackt am“ ohne Datum in der Zeile
  var count = 0; // ganz gelesene Daten, auch Herstelldaten
  var dateAtEnd = false; // Die Zeile davor endet mit einem ganzen Datum.

  for (final (i, line) in lines.indexed) {
    final labels = _labels(line);
    // „mindestens haltbar“ und „bis:“ stehen manchmal in zwei Zeilen.
    if (labels.firstOrNull?.kind == _until && open.lastOrNull == _bestBefore) {
      labels[0] = (at: labels[0].at, kind: open.removeLast());
    }
    madeAlone |= labels.any((l) => l.kind == _produced && !line.contains(RegExp(r'[\d#]'), l.at));
    final pair = _readPair(line, labels, open, today);
    final found = switch (pair) {
      != null => [pair.found],
      _ when i > 0 && _yearAtEnd.hasMatch(lines[i - 1]) && _restOfYear.hasMatch(line) => const <_Found>[],
      _ => _readLine(line, labels, open, today,
          labelAbove: open.contains(_bestBefore) && _labelJustBefore.hasMatch(lines[i - 1])),
    };
    final dayBefore = i > 0 && !dateAtEnd && _dayAtEnd.hasMatch(lines[i - 1]);
    var used = 0;
    _Candidate? first;
    for (final f in found) {
      final own = labels.where((l) => l.at < f.at).lastOrNull;
      final fromAbove = own == null && open.isNotEmpty;
      final int label;
      if (pair != null) {
        label = pair.label;
        used = open.length;
      } else if (own != null) {
        label = own.kind;
      } else if (fromAbove) {
        label = open[math.min(used++, open.length - 1)];
      } else {
        // „12.05.27 verpackt am 20.12.26“: Das Schlüsselwort gehört zum zweiten Datum.
        label = found.last.at > (labels.firstOrNull?.at ?? 0) ? 0 : labels.firstOrNull?.kind ?? 0;
      }
      if (label < 0) {
        count++;
        continue;
      }
      // Vor „02.2027“ und „4.02.2027“ könnte noch eine Ziffer stehen. In der Zeile
      // darüber nicht, wenn das Schlüsselwort vor dem Datum steht oder sie selbst
      // mit einem ganzen Datum endet.
      final split = f.short && (dayNearby || own == null && dayBefore) ||
          i + 1 < lines.length && (f.next?.hasMatch(lines[i + 1]) ?? false) ||
          f.next == _yearAtStart && yearAlone ||
          f.next == _restYear && lines.any(_restYear.hasMatch);
      if (split) {
        unsure |= label == _bestBefore;
        continue;
      }
      count += pair != null ? 2 : 1;
      // Bei „4.02.“ kann die OCR eine Ziffer übersehen haben. Das zeigt erst der
      // Vergleich mehrerer Bilder, auch mit Schlüsselwort.
      final reading = f.reading;
      final sure = label == _bestBefore && !reading.incomplete && (reading.monthOnly || !f.short);
      // Ein altes Datum neben etwas, das ein neueres sein könnte
      final made = _reached(reading, today), behind = f.rest.substring(f.at);
      if (made && (_moreBehind.hasMatch(behind) || label == 0 && _maybeDate.hasMatch(f.rest))) {
        unsure |= label == _bestBefore;
        continue;
      }
      final maybeMade = switch (label) {
        _ when !made => MaybeMade.no,
        _ when label == 0 || cutDate => MaybeMade.likely,
        _ when own != null && !_cutPair.hasMatch(line.substring(0, f.at)) =>
          behind.contains(cutMark) ? MaybeMade.unlikely : MaybeMade.no,
        // Von „… auchen bis“ fehlt der Anfang, vom Herstelldatum dann wohl auch.
        _ when label == _until && line.contains(cutMark) => MaybeMade.likely,
        _ => fromAbove && !openCut || pair != null ? MaybeMade.unlikely : MaybeMade.likely,
      };
      final candidate = (
        reading: reading._with(confidence: sure ? 3 : reading.confidence, maybeMade: maybeMade),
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
              ? f.rank >= below.rank || _reached(below.reading, today)
              : !made && (f.rank > below.rank || f.rank == 1))) {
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

    waiting = found.isEmpty && (waiting || last != null);
    missed |= waiting &&
        (last != null ? _pieceBehind.hasMatch(line.substring(last.at)) : _pieceBelow.hasMatch(line));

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
      if (labels.isNotEmpty) openCut = line.contains(cutMark, labels.last.at);
      for (final label in labels) {
        if (!unread && label.kind != _otherDate && label.kind.sign != open.lastOrNull?.sign) open.add(label.kind);
      }
    }
    dateAtEnd = found.isNotEmpty && !found.last.short && RegExp(r'#\s*$').hasMatch(found.last.rest);
  }
  final others = [...candidates];
  if (unsure) candidates.removeWhere((c) => c.label < _bestBefore);
  if (candidates.isEmpty) return digitsOnly ?? (unsure ? null : _readGaps(lines, today));
  final best = _choose(candidates, today);
  if (best == null) return null;
  final made = _reached(best, today);
  // „Verpackt am / Haltbar bis“, aber nur ein Datum, und das ist schon vorbei.
  // Oder das MHD ist nicht zu lesen, und das alte Datum steht ohne Schlüsselwort.
  if (made && (count == 1 && madeAlone || missed && candidates.every((c) => c.label == 0))) return null;
  // „MHD/L 19.08.26“ und in einer anderen Zeile „12.03.2027“
  final other = others.any((c) => (made || c.rank > 1) && c.reading.date != best.date && !_reached(c.reading, today));
  if ((made || maybeLot) && other) return null;
  // „Abgefüllt/MHD“, darunter nur ein Datum: Das zweite ist vielleicht nicht im Bild.
  return best.maybeMade == MaybeMade.unlikely && count == 1 && lines.any(_madeBeside.hasMatch)
      ? best._with(confidence: best.confidence, maybeMade: MaybeMade.likely)
      : best;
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
  if (!_reached(best.reading, today)) return best.reading;
  // „05.07.26“ und „10/2027“: Das ältere ist das Herstelldatum, auch wenn sein
  // Format eindeutiger ist. „10.27“ könnte dagegen auch ein Preis sein.
  return latest.beside || latest.rank > 1 ? latest.reading : null;
}

/// Ob [reading] erreicht oder vorbei ist. Dann könnte es auch das Herstelldatum sein.
bool _reached(DateReading reading, DateTime today) {
  final date = reading.date;
  return !(reading.monthOnly ? DateTime(date.year, date.month) : date).isAfter(today);
}

/// Von zwei Daten wie in „PROD/EXP: 19.08.26 / 19.08.27“ das MHD. Ist nur eines
/// davon vorbei, ist es das andere.
({_Found found, int label})? _readPair(
    String line, List<({int at, int kind})> labels, List<int> open, DateTime today) {
  final m = _pair.firstMatch(line);
  if (m == null) return null;
  final day = m[1]!.split(RegExp(r'\D')).first;
  if (!_startsClean(line.substring(0, m.start), day, afterSpace: true)) return null;
  _Found? read(String date) => _readLine(date, const [], const [_bestBefore], today, labelAbove: true).firstOrNull;
  final first = read(m[1]!), second = read(m[4]!);
  if (first == null || second == null) return null;
  final firstMade = _reached(first.reading, today);
  if (firstMade == _reached(second.reading, today)) return null;
  final kinds = {...open, ...labels.map((l) => l.kind)};
  final rest = line.replaceRange(m.start, m.end, '#' * m[0]!.length);
  final alone = !RegExp(r'[^\s#]').hasMatch(rest);
  final keyword = kinds.any((kind) => kind > 0);
  // Ohne Schlüsselwort könnte es auch ein Zeitraum sein, vor allem mit „-“.
  if (kinds.contains(_otherDate) || !keyword && (kinds.isNotEmpty || !alone || m[3] != '/')) return null;
  final f = firstMade ? second : first;
  return (
    found: (at: m.start, reading: f.reading, rank: f.rank, short: false, next: null, rest: rest),
    label: keyword ? _bestBefore : 0,
  );
}

/// Verdeckt, was sicher kein Datum ist.
String _hideOthers(String line) => line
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
            !(pattern == _my4 && _codeBefore(before, m[0]!)) &&
            (reading.monthOnly || reading.confidence == 1 && m[pattern == _monDY ? 2 : 1]!.length == 1),
        next: switch (pattern) {
          _ when pattern == _yM => _dayAtStart,
          _ when pattern == _monY && m[2]!.length == 2 => _yearAtStart,
          _ when pattern == _dm => _restYear,
          _ => null,
        },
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
    // In „22.1.2027“ fehlt vielleicht die 0 der 10.
    final doubtful = short && spaced || day.length == 1 || mon.length == 1;
    return full(_year(year), _int(m, 3), _int(m, 1), doubtful ? 1 : (short ? 2 : 3));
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
    final reading = full(_year(m[3]!), mon, _int(m, 2), day.length == 1 ? 1 : 3);
    // „AUG 28 23“ ist eher der August 2028 mit einer Zahl dahinter.
    return short && reading != null && !_recent(reading.date, today) ? null : reading;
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
  collect(_my4, rank: 2, (m, before, _) {
    // Vor „2/2027“ fehlt eher die 1, als dass die 0 nicht gedruckt ist.
    if (m[1]!.length == 1 && !direct(before)) return null;
    final reading = month(_int(m, 2), _int(m, 1), 2);
    if (reading == null || _startsClean(before, m[1]!) || _codeBefore(before, m[0]!)) return reading;
    if (!_maybeDayBefore.hasMatch(before)) return null;
    return DateReading(reading.date, monthOnly: true, maybeDay: true, confidence: 1);
  });
  // Hinter „R1“ kann kein Tag fehlen, nur das Trennzeichen. „MA 04 2027“ ist der 4. Mai.
  collect(_mSpaceY, rank: 2, (m, before, _) =>
      direct(before) || _codeBefore(before, '') && RegExp(r'\d\s+$').hasMatch(before)
          ? month(_int(m, 2), _int(m, 1), 1)
          : null);
  // Zwei kurze Zahlen sind auch oft ein Preis oder eine Uhrzeit.
  for (final sign in ['/', '-', '.']) {
    collect(_my2, rank: sign == '.' ? 1 : 2, (m, before, alone) {
      if (m[2] != sign || !_startsClean(before, m[1]!)) return null;
      final beside = direct(before) && before.trim().isNotEmpty;
      if (!beside && (sign == '.' && m[1]!.length == 1 || !alone && !direct(before))) return null;
      return month(_year(m[3]!), _int(m, 1), 1);
    });
  }
  collect(_dm, rank: 1, (m, before, _) {
    if (!direct(before)) return null;
    final date = _nearest(_int(m, 1), _int(m, 2), today);
    return date == null ? null : DateReading(date, yearAdded: true, confidence: 1);
  });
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
    final made = !date.isAfter(today);
    // „PROD/EXP 190826 / 190827“
    if (made && line.contains(RegExp('[\\d$cutMark]'), m.end)) return null;
    return DateReading(date, confidence: 2, maybeMade: made ? MaybeMade.unlikely : MaybeMade.no);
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
      return DateReading(date, confidence: 1, maybeMade: date.isAfter(today) ? MaybeMade.no : MaybeMade.likely);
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

/// Der Tag im passenden Jahr, höchstens drei Monate entfernt. Länger hält nichts,
/// auf dem das Jahr fehlen darf.
DateTime? _nearest(int day, int month, DateTime today) => [
      for (final year in [today.year - 1, today.year, today.year + 1]) ?_date(year, month, day),
    ].where((d) => d.difference(today).inDays.abs() <= 93).firstOrNull;

/// Was auf Lebensmitteln stehen kann, auch wenn sie seit Jahren im Schrank sind.
bool _plausible(DateTime date, DateTime today) =>
    date.isAfter(DateTime(today.year - 5, today.month, today.day)) &&
    date.isBefore(DateTime(today.year + 10, today.month, today.day));

/// Höchstens ein Jahr abgelaufen. Ältere Daten sind selten das gesuchte.
bool _recent(DateTime date, DateTime today) => date.isAfter(DateTime(today.year - 1, today.month, today.day));

/// Sammelt Lesungen aus mehreren Kamerabildern und gibt ein Datum erst frei,
/// wenn genug davon übereinstimmen. Ein einzelner OCR-Fehler reicht so nicht.
///
/// Fehlt das Jahr oder vielleicht der Tag, muss das Bild [_incompleteFor] lang
/// ruhig stehen: Meist hat die OCR sie dann nur noch nicht gelesen.
///
/// Nur Monat und Jahr zählen erst, wenn sie [_monthOnlyFor] lang ohne Tag zu
/// lesen waren, falls die OCR den Tag in einzelnen Bildern übersieht. Ein Tag
/// außerhalb des Bildes ist schon durch den Schutzrahmen ausgeschlossen.
///
/// Haben andere Bilder oder Filter ein anderes Datum gelesen, spricht das doppelt
/// dagegen. Aus einer 6 wird ohne Filter vielleicht immer eine 5 und mit Filter
/// nicht, oder umgekehrt: Wer recht hat, ist nicht zu erkennen. Bleibt es in jedem
/// Umlauf dabei, gibt es kein Ergebnis. Ist das richtige Datum viel seltener zu
/// lesen als ein falsches, gewinnt trotzdem das falsche.
///
/// Hing das Datum in einem Bild von der Zuordnung der Zeilen ab, zählt bis [reset]
/// keins mehr. ML Kit liefert die Zeilen nicht immer in derselben Reihenfolge, und
/// in der anderen sieht das falsche eindeutig aus.
///
/// Was auch das Herstelldatum sein könnte, zählt erst, wenn das Bild so lange
/// ruhig steht wie in [_hold]. Beim Schwenken kommt oft erst das Herstelldatum
/// ins Bild und dann das MHD.
class DateVote {
  DateVote({this.cycle = 5});

  /// Nach so vielen Bildern ist derselbe Filter wieder dran.
  final int cycle;

  static const _hold = {
    MaybeMade.no: Duration.zero,
    MaybeMade.unlikely: Duration(milliseconds: 500),
    MaybeMade.likely: Duration(milliseconds: 1500),
  };
  static const _monthOnlyFor = Duration(milliseconds: 400);
  static const _incompleteFor = Duration(milliseconds: 1500);
  static const _maxGap = Duration(milliseconds: 500);
  // Bei ruhigem Bild. Auf einem langsamen Handy dauert ein Umlauf länger. Länger warten
  // darf „nur Monat“ trotzdem nicht: Mit Aussetzern käme dann öfter ein Monat ohne Tag durch.
  static const _maxGapStill = Duration(milliseconds: 900);
  static const _needed = 5;

  /// So viele Bilder zählen mit. Bei der Hälfte blieb manches schwer lesbare Datum
  /// unerkannt, und ein Widerspruch war eher wieder vergessen.
  int get _window => 6 * cycle + 1;

  final List<DateReading?> _recent = [];
  bool _unclear = false;
  DateReading? _pending;
  DateTime _since = DateTime(0), _lastSeen = DateTime(0);

  /// [still] ist die Zeit, seit der das Bild ruhig steht, siehe [StillWatch].
  /// [unclear] heißt, der Text beginnt mit [unclearMark].
  DateReading? add(DateReading? reading, {Duration still = const Duration(days: 1), bool unclear = false}) {
    _recent.add(reading);
    if (_recent.length > _window) _recent.removeAt(0);
    _unclear |= unclear;
    if (reading == null || _unclear) return null;
    final now = clock.now();
    final hold = reading.incomplete ? _incompleteFor : _hold[reading.maybeMade]!, gap = now.difference(_lastSeen);
    // Bei ruhigem Bild ist es auch nach einer Lücke noch derselbe Aufdruck.
    final sameView = still >= gap && (hold > Duration.zero || gap <= _maxGapStill);
    if (reading != _pending || gap > _maxGap && !sameView) {
      _pending = reading;
      _since = now;
    }
    _lastSeen = now;
    final seen = now.difference(_since);
    if (reading.monthOnly && seen < _monthOnlyFor || seen < hold || still < hold) return null;
    // War eben noch ein Tag dazu zu lesen, fehlt er jetzt nur.
    if (reading.monthOnly && _recent.nonNulls.any((r) => !r.monthOnly && _sameMonth(r, reading))) return null;
    final same = _recent.nonNulls.where((r) => r == reading);
    final weight = same.fold(0, (sum, r) => sum + r.confidence);
    return same.length >= 2 && weight - 2 * _against(reading) >= _needed ? reading : null;
  }

  static bool _sameMonth(DateReading a, DateReading b) => a.date.year == b.date.year && a.date.month == b.date.month;

  /// Das Gewicht des Datums, das [reading] am stärksten widerspricht. „02.2027“
  /// und „14.02.2027“ widersprechen sich nicht, ein Herstelldatum auch nicht.
  int _against(DateReading reading) {
    final others = <DateReading, int>{};
    for (final r in _recent.nonNulls) {
      if (r == reading || r.monthOnly && _sameMonth(r, reading) || r.maybeMade != MaybeMade.no) continue;
      others[r] = (others[r] ?? 0) + r.confidence;
    }
    return others.values.fold(0, math.max);
  }

  /// Ob ein Datum gerade eben zu lesen war und noch nicht zählt.
  bool get waiting => _pending != null && clock.now().difference(_lastSeen) <= _maxGapStill;

  /// Ob seit [reset] ein unklares Bild dabei war.
  bool get unclear => _unclear;

  void reset() {
    _recent.clear();
    _unclear = false;
    _pending = null;
  }
}
