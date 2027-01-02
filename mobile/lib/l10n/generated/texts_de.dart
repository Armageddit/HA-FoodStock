// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'texts.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class TextsDe extends Texts {
  TextsDe([String locale = 'de']) : super(locale);

  @override
  String get languageName => 'Deutsch';

  @override
  String get languageFlag => '🇩🇪';

  @override
  String get language => 'Sprache';

  @override
  String get languageOfPhone => 'Wie das Handy';

  @override
  String date({
    required Object d,
    required Object dd,
    required String m,
    required Object mm,
    required Object yyyy,
  }) {
    return '$dd.$mm.$yyyy';
  }

  @override
  String dayAndTime({required Object day, required Object time}) {
    return '$day, $time Uhr';
  }

  @override
  String pieces({required num n}) {
    return '$n Stück';
  }

  @override
  String get piecesUnit => 'Stück';

  @override
  String amountOf({required Object amount, required Object part}) {
    return '$part von $amount';
  }

  @override
  String inStockAmount({required Object amount}) {
    return '$amount im Bestand';
  }

  @override
  String packages({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Packungen',
      one: '$n Packung',
    );
    return '$_temp0';
  }

  @override
  String packagesExact({required Object packages, required Object total}) {
    return '$packages = $total';
  }

  @override
  String packagesAndRest({
    required Object packages,
    required Object rest,
    required Object total,
  }) {
    return '$packages und $rest = $total';
  }

  @override
  String get left => 'links';

  @override
  String get right => 'rechts';

  @override
  String get top => 'oben';

  @override
  String get bottom => 'unten';

  @override
  String nthFromLeft({required Object n}) {
    return '$n. von links';
  }

  @override
  String nthFromTop({required Object n}) {
    return '$n. von oben';
  }

  @override
  String mergeUnclear({
    required Object amount,
    required Object source,
    required Object target,
  }) {
    return '„$source“ gibt es nicht mehr. Ob es in „$target“ aufgegangen ist, lässt sich nicht feststellen. Dort sind jetzt $amount im Bestand.';
  }

  @override
  String mergeFailed({required Object source, required Object target}) {
    return '„$source“ gibt es nicht mehr. In „$target“ ist es nicht aufgegangen.';
  }

  @override
  String get all => 'Alle';

  @override
  String get expired => 'Abgelaufen';

  @override
  String get urgent => 'Dringend';

  @override
  String get soon => 'Bald';

  @override
  String get nothingExpiring => 'In den nächsten 14 Tagen läuft nichts ab.';

  @override
  String get nothingExpired => 'Nichts ist abgelaufen.';

  @override
  String get nothingUrgent =>
      'Heute und in den nächsten 3 Tagen läuft nichts ab.';

  @override
  String get nothingSoon => 'In 4 bis 7 Tagen läuft nichts ab.';

  @override
  String undoTakeOutBy({required Object amount, required Object title}) {
    return '$title: Der Bestand steigt um $amount. MHD und Lagerort bleiben, wie sie waren.';
  }

  @override
  String undoTakeOutTo({
    required Object amount,
    required Object before,
    required Object title,
  }) {
    return '$title: Der Bestand steigt von $before auf $amount. MHD und Lagerort bleiben, wie sie waren.';
  }

  @override
  String putBackDone({required Object amount, required Object title}) {
    return '$title zurückgelegt. Bestand: $amount';
  }

  @override
  String get assignBarcode => 'Barcode zuordnen';

  @override
  String get assignBarcodeQuestion => 'Barcode zuordnen?';

  @override
  String get assign => 'Zuordnen';

  @override
  String assignBarcodeTo({required Object barcode, required Object product}) {
    return 'Der Barcode $barcode gehört dann zu „$product“.';
  }

  @override
  String assignBarcodeToSize({
    required Object barcode,
    required Object product,
    required Object size,
  }) {
    return 'Der Barcode $barcode gehört dann zu „$product“, $size.';
  }

  @override
  String entriesStillWaiting({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Buchungen warten noch',
      one: '$n Buchung wartet noch',
    );
    return '$_temp0';
  }

  @override
  String entriesOfOthers({
    required num n,
    required Object name,
    required Object names,
  }) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'werden sie',
      one: 'wird sie',
    );
    return 'Gebucht von: $names. Nach der Anmeldung $_temp0 unter dem Namen „$name“ gesendet.\n\nSoll das nicht so sein, melde dich zuerst mit dem richtigen Namen an.';
  }

  @override
  String dateBy({required Object date, required Object who}) {
    return '$date von $who';
  }

  @override
  String taskDone({required Object name}) {
    return '„$name“ erledigt.';
  }

  @override
  String taskDoneNext({required Object date, required Object name}) {
    return '„$name“ erledigt. Nächstes Mal am $date.';
  }

  @override
  String taskOpen({required Object name}) {
    return '„$name“ ist wieder offen.';
  }

  @override
  String taskOpenDue({required Object date, required Object name}) {
    return '„$name“ ist wieder offen, Termin $date.';
  }

  @override
  String daysWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Tage',
      one: 'Tag',
    );
    return '$_temp0';
  }

  @override
  String weeksWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Wochen',
      one: 'Woche',
    );
    return '$_temp0';
  }

  @override
  String monthsWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Monate',
      one: 'Monat',
    );
    return '$_temp0';
  }

  @override
  String yearsWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Jahre',
      one: 'Jahr',
    );
    return '$_temp0';
  }

  @override
  String everyDays({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'alle $n Tage',
      one: 'jeden Tag',
    );
    return '$_temp0';
  }

  @override
  String everyWeeks({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'alle $n Wochen',
      one: 'jede Woche',
    );
    return '$_temp0';
  }

  @override
  String everyMonths({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'alle $n Monate',
      one: 'jeden Monat',
    );
    return '$_temp0';
  }

  @override
  String everyYears({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'alle $n Jahre',
      one: 'jedes Jahr',
    );
    return '$_temp0';
  }

  @override
  String removedWithStock({required Object stock}) {
    return 'Entfernt, $stock';
  }

  @override
  String minimumIs({required Object n}) {
    return 'Sollbestand $n';
  }

  @override
  String idealIs({required Object n}) {
    return 'Idealbestand $n';
  }

  @override
  String mergeLosesOne({required Object product, required Object what}) {
    return '$what von „$product“ fällt weg.';
  }

  @override
  String mergeLosesBoth({
    required Object ideal,
    required Object minimum,
    required Object product,
  }) {
    return '$minimum und $ideal von „$product“ fallen weg.';
  }

  @override
  String mergeStockLess({required Object after, required Object amount}) {
    return 'Dort wurden $amount mehr entnommen als eingelagert, danach sind es $after.';
  }

  @override
  String mergeStockMore({
    required Object after,
    required Object amount,
    required num n,
  }) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'kommen',
      one: 'kommt',
    );
    return '$amount $_temp0 dazu, danach sind es $after. Zählt ein Sechserpack dort als 1, bleibt das so. Die Menge kannst du danach mit „Korrigieren“ ändern.';
  }

  @override
  String storeTitle({required Object n, required Object title}) {
    return '$n × $title einlagern';
  }

  @override
  String takeOutTitle({required Object n, required Object title}) {
    return '$n × $title auslagern';
  }

  @override
  String fromPackage({required Object package}) {
    return 'aus der Packung $package';
  }

  @override
  String packageNumber({required Object n}) {
    return 'Nr. $n';
  }

  @override
  String stillListed({required Object amount, required Object app}) {
    return 'Unter „Bestand“ stehen noch $amount. $app weiß nicht, welche Packungen davon fehlen.';
  }

  @override
  String get stillListedFix => 'Mit „Korrigieren“ kannst du sie austragen.';

  @override
  String get packageNotAvailable =>
      'Die gewählte Packung steht nicht mehr zur Wahl.';

  @override
  String get firstAgain => 'Jetzt gilt wieder die zuerst ablaufende.';

  @override
  String openedHalf({required Object error, required Object title}) {
    return '1 × $title ist entnommen, aber noch nicht mit neuem MHD zurückgebucht: $error Du findest es bei den wartenden Buchungen.';
  }

  @override
  String get queuedLater => 'Auf dem Handy gespeichert, wird später gesendet.';

  @override
  String get queuedBehindRefused =>
      'Auf dem Handy gespeichert, wird nach der abgelehnten Buchung davor gesendet.';

  @override
  String productKnown({required Object n}) {
    return 'Bekannt, aktuell $n im Bestand';
  }

  @override
  String productRemoved({required Object n}) {
    return 'Entfernt, aktuell $n im Bestand';
  }

  @override
  String isAdminNow({required Object name}) {
    return '$name ist jetzt Administrator';
  }

  @override
  String isUserNow({required Object name}) {
    return '$name ist jetzt normaler Benutzer';
  }

  @override
  String isUnblocked({required Object name}) {
    return '$name ist entsperrt';
  }

  @override
  String isBlocked({required Object name}) {
    return '$name ist gesperrt';
  }

  @override
  String get blocked => 'gesperrt';

  @override
  String get reasonCounted => 'Nachgezählt';

  @override
  String get reasonThrownAway => 'Weggeworfen';

  @override
  String get reasonGivenAway => 'Verschenkt';

  @override
  String changeLess({required Object change}) {
    return '$change weniger.';
  }

  @override
  String changeMoreListed({required Object change, required Object listed}) {
    return '$change mehr. Unter „Bestand“ stehen noch $listed.';
  }

  @override
  String changeMore({required Object change}) {
    return '$change mehr, ohne MHD.';
  }

  @override
  String takenFromThis({required Object amount, required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$amount wurden schon vorher entnommen. Waren sie',
      one: '$amount wurde schon vorher entnommen. War es',
    );
    return '$_temp0 aus dieser Packung?';
  }

  @override
  String takenFromThese({
    required Object amount,
    required num n,
    required Object quantity,
  }) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$amount wurden schon vorher entnommen. Waren sie',
      one: '$amount wurde schon vorher entnommen. War es',
    );
    return '$_temp0 aus diesen $quantity?';
  }

  @override
  String takenMore({required Object amount}) {
    return 'Bei „Ja“ ist alles davon schon verbraucht, und es fehlen weiter $amount.';
  }

  @override
  String noThereAre({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Nein, es sind $n',
      one: 'Nein, es ist $n',
    );
    return '$_temp0';
  }

  @override
  String yesLeft({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Ja, dann sind es noch $n',
      one: 'Ja, dann ist es noch $n',
    );
    return '$_temp0';
  }

  @override
  String perPackage({required Object amount}) {
    return '$amount pro Packung';
  }

  @override
  String barcodeSize({required Object barcode, required Object size}) {
    return 'Barcode $barcode: $size.';
  }

  @override
  String sizeNotSaved({
    required Object barcode,
    required Object error,
    required Object n,
  }) {
    return 'Nur die Packungsgröße $n ist noch nicht eingetragen: $error\nDu kannst sie oben beim Barcode $barcode ändern.';
  }

  @override
  String barcodesSame({required Object amount, required Object n}) {
    return '$n Barcodes mit je $amount';
  }

  @override
  String barcodesDifferent({
    required Object first,
    required Object last,
    required Object n,
  }) {
    return '$n Barcodes mit $first und $last';
  }

  @override
  String barcodeAndMore({required Object barcode, required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n weitere',
      one: '$n weiterer',
    );
    return '$barcode und $_temp0';
  }

  @override
  String showProducts({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Produkte anzeigen',
      one: '$n Produkt anzeigen',
    );
    return '$_temp0';
  }

  @override
  String nextDays({required Object n}) {
    return 'Nächste $n Tage';
  }

  @override
  String lastDays({required Object n}) {
    return 'Letzte $n Tage';
  }

  @override
  String olderThanDays({required Object n}) {
    return 'Vor mehr als $n Tagen';
  }

  @override
  String get lastStored => 'Zuletzt eingelagert';

  @override
  String daysLeft({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'noch $n Tage',
      one: 'noch $n Tag',
    );
    return '$_temp0';
  }

  @override
  String entriesKept({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Buchungen warten noch auf diesem Handy. Sie bleiben erhalten.',
      one: '$n Buchung wartet noch auf diesem Handy. Sie bleibt erhalten.',
    );
    return '$_temp0';
  }

  @override
  String entriesNotSentHere({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Buchungen für dieses Produkt sind',
      one: '$n Buchung für dieses Produkt ist',
    );
    return '$_temp0 noch nicht beim Server.';
  }

  @override
  String entriesNotSent({required num n, required Object product}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Buchungen für „$product“ sind',
      one: '$n Buchung für „$product“ ist',
    );
    return '$_temp0 noch nicht beim Server.';
  }

  @override
  String sentWhenReachable({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Werden',
      one: 'Wird',
    );
    return '$_temp0 gesendet, sobald der Server erreichbar ist';
  }

  @override
  String entriesElsewhere({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Buchungen',
      one: '$n Buchung',
    );
    return '$_temp0 für eine andere Serveradresse';
  }

  @override
  String entriesWaiting({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Buchungen warten',
      one: '$n Buchung wartet',
    );
    return '$_temp0';
  }

  @override
  String get todayInText => 'heute';

  @override
  String picturesWaiting({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '$n Produktbilder werden gespeichert, sobald der Server erreichbar ist.',
      one: '$n Produktbild wird gespeichert, sobald der Server erreichbar ist.',
    );
    return '$_temp0';
  }

  @override
  String pictureMissing({required Object error, required Object product}) {
    return '„$product“ ist eingelagert, aber das Bild fehlt: $error Du kannst es auch später nachholen, unter „Optionen → Produkte“.';
  }

  @override
  String get vegetarian => 'Vegetarisch';

  @override
  String get vegan => 'Vegan';

  @override
  String get glutenFree => 'Glutenfrei';

  @override
  String get lactoseFree => 'Laktosefrei';

  @override
  String get nuts => 'Nüsse';

  @override
  String get peanuts => 'Erdnüsse';

  @override
  String get milk => 'Milch';

  @override
  String get eggs => 'Eier';

  @override
  String get soy => 'Soja';

  @override
  String get fish => 'Fisch';

  @override
  String get crustaceans => 'Krebstiere';

  @override
  String get molluscs => 'Weichtiere';

  @override
  String get celery => 'Sellerie';

  @override
  String get mustard => 'Senf';

  @override
  String get sesame => 'Sesam';

  @override
  String get lupin => 'Lupinen';

  @override
  String get sulphites => 'Sulfite';

  @override
  String get gluten => 'Gluten';

  @override
  String without({required Object what}) {
    return 'ohne $what';
  }

  @override
  String get promptNeeds =>
      'Das gilt für jedes Rezept und geht allem anderen vor:';

  @override
  String promptDiet({required Object list}) {
    return 'Ernährung: $list';
  }

  @override
  String promptAllergies({required Object list}) {
    return 'Allergien, darf auch nicht in Spuren enthalten sein: $list';
  }

  @override
  String promptOther({required Object text}) {
    return 'Außerdem: $text';
  }

  @override
  String get promptSkip =>
      'Lass Lebensmittel aus meinem Vorrat weg, die nicht dazu passen, auch wenn sie bald ablaufen.';

  @override
  String get promptCheck =>
      'Nenne die Produkte, bei denen ich die Zutatenliste auf der Packung prüfen muss.';

  @override
  String get sessionExpired => 'Anmeldung abgelaufen. Bitte neu anmelden.';

  @override
  String savedLoginUnreadable({required Object error}) {
    return 'Gespeicherte Anmeldung nicht lesbar: $error';
  }

  @override
  String get start => 'Start';

  @override
  String get scan => 'Scannen';

  @override
  String get stock => 'Bestand';

  @override
  String get options => 'Optionen';

  @override
  String packagesNone({required Object amount}) {
    return '$amount, keine ganze Packung';
  }

  @override
  String get noCamera => 'Keine Kamera gefunden';

  @override
  String get cameraError => 'Kamerafehler';

  @override
  String get cameraNotStarting => 'Die Kamera startet nicht.';

  @override
  String cameraErrorDetails({required Object error}) {
    return 'Kamerafehler: $error';
  }

  @override
  String get cameraStalled => 'Die Kamera liefert keine Bilder mehr.';

  @override
  String get enterAddress => 'Bitte Adresse eingeben';

  @override
  String get invalidAddress => 'Ungültige Adresse, z. B. 192.168.1.10:8000';

  @override
  String get otherServerLogin =>
      'Unter dieser Adresse bist du noch nicht angemeldet. Bitte neu anmelden.';

  @override
  String get noLoginToken => 'Der Server hat keinen Anmelde-Token geliefert.';

  @override
  String get pleaseLogIn => 'Bitte neu anmelden.';

  @override
  String get adminsOnly => 'Das dürfen nur Administratoren.';

  @override
  String checkNoHttps({required Object message}) {
    return '$message\nOhne https könnten andere im Internet das Passwort mitlesen.';
  }

  @override
  String get checkNoDatabase =>
      'Server läuft, erreicht aber seine Datenbank nicht.';

  @override
  String checkNotOurs({required Object app, required Object status}) {
    return 'Unter dieser Adresse antwortet kein $app (HTTP $status).';
  }

  @override
  String get checkOk => 'Verbunden. Server und Datenbank antworten.';

  @override
  String get checkLoginValid =>
      'Verbunden. Die gespeicherte Anmeldung ist gültig.';

  @override
  String get checkLoginExpired =>
      'Verbunden, aber die gespeicherte Anmeldung ist abgelaufen.';

  @override
  String checkLoginUnknown({required Object status}) {
    return 'Verbunden. Anmeldung nicht prüfbar (HTTP $status).';
  }

  @override
  String unexpectedAnswer({required Object app}) {
    return 'Unerwartete Antwort. Ist das die $app-Adresse?';
  }

  @override
  String serverStillBusy({required Object seconds}) {
    return 'Der Server ist nach $seconds s noch nicht fertig.';
  }

  @override
  String serverNoAnswer({required Object seconds}) {
    return 'Der Server antwortet nicht ($seconds s gewartet).';
  }

  @override
  String get serverOffline => 'Server nicht erreichbar. WLAN oder VPN prüfen.';

  @override
  String get tlsFailed =>
      'Sichere Verbindung fehlgeschlagen (Zertifikat prüfen).';

  @override
  String get notAllowed => 'Dafür fehlt die Berechtigung.';

  @override
  String get notFound => 'Nicht gefunden.';

  @override
  String tooManyAttempts({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n Sekunden',
      one: '$n Sekunde',
    );
    return 'Zu viele Versuche. Bitte in $_temp0 noch einmal versuchen.';
  }

  @override
  String get tooManyAttemptsLater =>
      'Zu viele Versuche. Bitte später noch einmal versuchen.';

  @override
  String serverError({required Object status}) {
    return 'Serverfehler (HTTP $status).';
  }

  @override
  String requestFailed({required Object status}) {
    return 'Anfrage fehlgeschlagen (HTTP $status).';
  }

  @override
  String get taskChanged =>
      'Die Aufgabe hat sich inzwischen geändert. Bitte noch einmal ansehen.';

  @override
  String get photoUnreadable => 'Das Foto ist auf dem Handy nicht lesbar.';

  @override
  String get serverChanged => 'Die Serveradresse wurde geändert.';

  @override
  String get queueUnreadable =>
      'Die wartenden Buchungen auf dem Handy sind nicht lesbar.';

  @override
  String get queueNotSaved =>
      'Die Buchung ließ sich auf dem Handy nicht speichern.';

  @override
  String get appError =>
      'Unerwarteter Fehler in der App. Bleibt das so, verwirf die Buchung und buche neu.';

  @override
  String get forChosenPackage => 'Für eine bestimmte Packung';

  @override
  String get forSettling => 'Zum Verrechnen mit schon Entnommenem';

  @override
  String get entryWithoutProduct =>
      'Zu dieser Buchung fehlt das Produkt. Bitte verwirf sie und buche neu.';

  @override
  String get productMissing => 'Das Produkt gibt es auf dem Server nicht.';

  @override
  String get productRemovedStore =>
      'Dieses Produkt wurde entfernt. Ein Administrator kann es unter „Optionen → Produkte“ im Menü „Entfernte Produkte“ zurückholen, danach geht das Einlagern.';

  @override
  String get noPicture => 'Kein Bild.';

  @override
  String get noConnection => 'Keine Verbindung.';

  @override
  String get notAPicture => 'Die Antwort ist kein Bild.';

  @override
  String get forThis => 'Dafür';

  @override
  String get forReducing => 'Zum Verringern';

  @override
  String imageTypeNotAllowed({required Object app}) {
    return '$app nimmt nur JPEG, PNG und WebP.';
  }

  @override
  String get photoTooLarge => 'Das Foto ist größer als 10 MB.';

  @override
  String serverTooOld({
    required Object app,
    required Object version,
    required Object what,
  }) {
    return '$what braucht der Server $app $version oder neuer.';
  }

  @override
  String get expiry => 'Ablauf';

  @override
  String get history => 'Änderungsverlauf';

  @override
  String get undoTakeOut => 'Auslagerung rückgängig machen?';

  @override
  String get putBack => 'Zurücklegen';

  @override
  String unclearBooking({required Object message}) {
    return '$message Ob es angekommen ist, ist offen. Ein zweiter Versuch bucht nicht doppelt.';
  }

  @override
  String get noEntries => 'Noch keine Buchungen.';

  @override
  String get noMatch => 'Kein Treffer.';

  @override
  String lastEntries({required Object n}) {
    return 'Hier stehen nur die letzten $n Buchungen.';
  }

  @override
  String get undo => 'Rückgängig';

  @override
  String get stored => 'Eingelagert';

  @override
  String get used => 'Verbraucht';

  @override
  String get corrected => 'Korrigiert';

  @override
  String get merged => 'Zusammengeführt';

  @override
  String mergedWith({required Object product}) {
    return 'Zusammengeführt mit „$product“';
  }

  @override
  String get openedReason => 'geöffnet';

  @override
  String get takeOutUndone => 'Auslagerung rückgängig gemacht';

  @override
  String get missingWrittenOff => 'Fehlmenge beim Einlagern ausgebucht';

  @override
  String get takenBeforeStoring => 'schon vor dem Einlagern entnommen';

  @override
  String get settledWithNew => 'Fehlmenge mit der neuen Packung verrechnet';

  @override
  String settledToo({required Object reason}) {
    return '$reason, Fehlmenge ausgeglichen';
  }

  @override
  String get takenBeforeMerging => 'schon vor dem Zusammenführen entnommen';

  @override
  String get settledByMerging => 'Fehlmenge beim Zusammenführen verrechnet';

  @override
  String get takenAfterwards => 'danach schon entnommen';

  @override
  String get settledWithPutBack =>
      'Fehlmenge mit der zurückgelegten Packung verrechnet';

  @override
  String bookedBy({
    required Object time,
    required Object what,
    required Object who,
  }) {
    return '$what von $who, $time';
  }

  @override
  String bestBeforeOn({required Object date}) {
    return 'MHD $date';
  }

  @override
  String reasonIs({required Object reason}) {
    return 'Grund: $reason';
  }

  @override
  String get undone => 'Rückgängig gemacht';

  @override
  String get today => 'Heute';

  @override
  String get yesterday => 'Gestern';

  @override
  String get promptCopied => 'Kopiert. Jetzt in eine KI deiner Wahl einfügen.';

  @override
  String get maintenance => 'Wartung';

  @override
  String get foodTotal => 'Lebensmittel gesamt';

  @override
  String get urgentDays => 'Dringend (bis 3 Tage)';

  @override
  String get soonDays => 'Bald (4 bis 7 Tage)';

  @override
  String get shoppingList => 'Einkaufsliste';

  @override
  String tasksSoon({required Object n}) {
    return '$n in den nächsten 7 Tagen';
  }

  @override
  String get storageLocations => 'Lagerorte';

  @override
  String get notLoaded => 'Nicht geladen';

  @override
  String get recipeIdeas => 'Rezeptideen';

  @override
  String get copyStockForAi => 'Vorrat für KI kopieren';

  @override
  String usedOne({required Object amount, required Object title}) {
    return '$amount $title verbraucht';
  }

  @override
  String savedForLater({required Object message}) {
    return '$message. Gespeichert, wird später gesendet.';
  }

  @override
  String get filterAndSort => 'Filtern und sortieren';

  @override
  String get noLocation => 'Ohne Lagerort';

  @override
  String locations({required Object n}) {
    return '$n Lagerorte';
  }

  @override
  String filterExpiry({required Object rule}) {
    return 'MHD: $rule';
  }

  @override
  String filterStored({required Object rule}) {
    return 'Eingelagert: $rule';
  }

  @override
  String get removeFilter => 'Filter aufheben';

  @override
  String get nothingStored => 'Noch nichts eingelagert.';

  @override
  String get useOne => '1 verbraucht';

  @override
  String storedOn({required Object date}) {
    return 'eingelagert am $date';
  }

  @override
  String get stillWaiting => 'wartet noch';

  @override
  String get search => 'Suchen';

  @override
  String get chooseProduct => 'Produkt auswählen';

  @override
  String get newLocation => 'Neuer Lagerort';

  @override
  String get locationCreated => 'Lagerort angelegt';

  @override
  String get renameLocation => 'Lagerort umbenennen';

  @override
  String get locationRenamed => 'Lagerort umbenannt';

  @override
  String removeLocationQuestion({required Object name}) {
    return 'Lagerort „$name“ entfernen?';
  }

  @override
  String get removeLocationHint => 'Eingelagerte Produkte bleiben erhalten.';

  @override
  String get remove => 'Entfernen';

  @override
  String get locationRemoved => 'Lagerort entfernt';

  @override
  String get add => 'Hinzufügen';

  @override
  String get noLocations => 'Noch keine Lagerorte vorhanden.';

  @override
  String renameItem({required Object name}) {
    return '$name umbenennen';
  }

  @override
  String removeItem({required Object name}) {
    return '$name entfernen';
  }

  @override
  String unexpectedError({required Object error}) {
    return 'Unerwarteter Fehler: $error';
  }

  @override
  String get logInAnyway => 'Trotzdem anmelden';

  @override
  String get changeAddress => 'Adresse ändern';

  @override
  String get unknownUser => 'unbekannt';

  @override
  String get offlineOnlyOldAddress =>
      'Unter dieser Adresse bist du nicht angemeldet. Ohne Verbindung geht es nur mit der bisherigen weiter.';

  @override
  String version({required Object version}) {
    return 'Version $version';
  }

  @override
  String get stillLoggedIn =>
      'Du bist noch angemeldet. Sobald der Server erreichbar ist, geht es hier weiter. Ein- und Auslagern geht auch ohne Verbindung.';

  @override
  String get reconnect => 'Wiederverbinden';

  @override
  String get continueOffline => 'Ohne Verbindung weiter';

  @override
  String get logInAsOther => 'Mit anderem Benutzer anmelden';

  @override
  String get username => 'Benutzername';

  @override
  String get enterUsername => 'Bitte Benutzername eingeben';

  @override
  String get password => 'Passwort';

  @override
  String get hidePassword => 'Passwort verbergen';

  @override
  String get showPassword => 'Passwort anzeigen';

  @override
  String get enterPassword => 'Bitte Passwort eingeben';

  @override
  String get logIn => 'Anmelden';

  @override
  String get enterName => 'Bitte einen Namen eingeben';

  @override
  String upTo({required Object max, required Object min}) {
    return '$min bis $max';
  }

  @override
  String get chooseDate => 'Bitte einen Termin wählen';

  @override
  String get nextDueDate => 'Nächster Termin';

  @override
  String get lastDoneOn => 'Zuletzt erledigt am';

  @override
  String removedMeanwhile({required Object name}) {
    return '„$name“ wurde inzwischen entfernt.';
  }

  @override
  String created({required Object name}) {
    return '„$name“ angelegt.';
  }

  @override
  String savedItem({required Object name}) {
    return '„$name“ gespeichert.';
  }

  @override
  String unclearSave({required Object message}) {
    return '$message\nOb es angekommen ist, ist offen. Du kannst noch einmal speichern.';
  }

  @override
  String get newTask => 'Neue Aufgabe';

  @override
  String get editTask => 'Aufgabe bearbeiten';

  @override
  String get name => 'Name';

  @override
  String get taskExample => 'z. B. Wasserfilter wechseln';

  @override
  String get noteOptional => 'Hinweis (freiwillig)';

  @override
  String get repeat => 'Wiederholen';

  @override
  String get repeatHint =>
      'Nach „Erledigt“ kommt der nächste Termin von selbst.';

  @override
  String get onceHint => 'Einmalige Aufgabe, nach „Erledigt“ ist sie fertig.';

  @override
  String get lastDoneHint => 'Freiwillig, nur um den Termin auszurechnen';

  @override
  String get removeDate => 'Datum entfernen';

  @override
  String get noDueDate => 'Keiner, die Aufgabe ist erledigt';

  @override
  String get pleaseChoose => 'Bitte wählen';

  @override
  String get calculateDueDate => 'Termin aus dem Abstand ausrechnen';

  @override
  String get create => 'Anlegen';

  @override
  String get save => 'Speichern';

  @override
  String get every => 'Alle';

  @override
  String get done => 'Erledigt';

  @override
  String get due => 'Fällig';

  @override
  String get dueSoon => 'Demnächst';

  @override
  String get dueLater => 'Später';

  @override
  String get noTasks => 'Noch keine Aufgaben.';

  @override
  String tasksHint({required Object app}) {
    return 'Hier steht, was regelmäßig dran ist, zum Beispiel „Wasserfilter wechseln, alle 4 Wochen“. Nach „Erledigt“ rechnet $app den nächsten Termin aus.';
  }

  @override
  String get tasksAdminsOnly => 'Anlegen können sie nur Administratoren.';

  @override
  String get neverDone => 'noch nie';

  @override
  String get whenDone => 'Wann wurde es erledigt?';

  @override
  String takeBackQuestion({required Object date}) {
    return 'Eintrag vom $date zurücknehmen?';
  }

  @override
  String get takeBackHint =>
      'Danach gilt wieder der Termin davor. Wurde der Termin seitdem von Hand geändert, bleibt er so.';

  @override
  String get takeBack => 'Zurücknehmen';

  @override
  String removeTaskQuestion({required Object name}) {
    return 'Aufgabe „$name“ entfernen?';
  }

  @override
  String get removeTaskHint =>
      'Sie steht dann nicht mehr unter „Wartung“. Ihr Verlauf bleibt auf dem Server erhalten.';

  @override
  String removed({required Object name}) {
    return '„$name“ entfernt.';
  }

  @override
  String isBack({required Object name}) {
    return '„$name“ ist wieder da.';
  }

  @override
  String stillRemoved({required Object message, required Object name}) {
    return '„$name“ ist noch entfernt. $message';
  }

  @override
  String get task => 'Aufgabe';

  @override
  String get taskGone => 'Diese Aufgabe gibt es nicht mehr.';

  @override
  String get doneState => 'erledigt';

  @override
  String get note => 'Hinweis';

  @override
  String get once => 'einmalig';

  @override
  String get lastDone => 'Zuletzt erledigt';

  @override
  String get doneOtherDay => 'An einem anderen Tag erledigt';

  @override
  String get edit => 'Bearbeiten';

  @override
  String get entries => 'Verlauf';

  @override
  String get notOffline => 'Ohne Verbindung nicht zu sehen.';

  @override
  String get noEntry => 'Noch kein Eintrag.';

  @override
  String lastTaskEntries({required Object n}) {
    return 'Hier stehen nur die letzten $n Einträge.';
  }

  @override
  String recordedAt({required Object time}) {
    return 'Eingetragen $time';
  }

  @override
  String dueSinceDays({required Object n}) {
    return 'seit $n Tagen fällig';
  }

  @override
  String get dueSinceYesterday => 'seit gestern fällig';

  @override
  String get dueToday => 'heute fällig';

  @override
  String get tomorrow => 'morgen';

  @override
  String inDays({required Object n}) {
    return 'in $n Tagen';
  }

  @override
  String get doneToday => 'Heute erledigt';

  @override
  String get tryOnlineAgain =>
      'Bitte mit Verbindung noch einmal versuchen, doppelt zählt es nicht.';

  @override
  String get unclearTask =>
      'Ob es angekommen ist, ist offen. Ein zweiter Versuch zählt nicht doppelt.';

  @override
  String get merge => 'Zusammenführen';

  @override
  String mergeWhich({required Object product}) {
    return 'Welches Produkt gehört zu „$product“ und soll darin aufgehen?';
  }

  @override
  String get mergeAfterwards => 'Erst danach lässt es sich zusammenführen.';

  @override
  String get unclearMerge =>
      'Ob es geklappt hat, ist offen. Ein zweiter Versuch zählt nichts doppelt.';

  @override
  String get mergeQuestion => 'Ein Produkt daraus machen?';

  @override
  String get cannotUndo => 'Das lässt sich nicht rückgängig machen.';

  @override
  String get stays => 'Bleibt';

  @override
  String get goes => 'Verschwindet';

  @override
  String differentUnits({
    required Object source,
    required Object sourceUnit,
    required Object target,
    required Object targetUnit,
  }) {
    return 'Achtung, verschiedene Einheiten: „$source“ zählt in $sourceUnit, „$target“ in $targetUnit. Die Zahlen werden trotzdem einfach zusammengezählt.';
  }

  @override
  String get mergeRest => 'Auch der Verlauf und die Barcodes gehen mit.';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get leaveIt => 'Abbrechen';

  @override
  String mergeSize({required Object amount, required Object barcode}) {
    return 'Der Barcode $barcode steht dort mit $amount pro Packung. Stimmt das nicht, tippe die richtige Zahl an.';
  }

  @override
  String remembersForBarcode({required Object app}) {
    return '$app merkt sich die Zahl für diesen Barcode.';
  }

  @override
  String barcodeSizeAfter({required Object barcode, required Object size}) {
    return 'Barcode $barcode: danach $size';
  }

  @override
  String get change => 'Ändern';

  @override
  String get mergeStockSame => 'Am Bestand ändert sich nichts.';

  @override
  String get ocrLab => 'OCR-Testlabor';

  @override
  String get holdDateInFrame => 'MHD in den Rahmen halten';

  @override
  String get confirmedDate => 'Bestätigtes Datum';

  @override
  String get readText => 'Gelesener Text';

  @override
  String get discardEntryQuestion => 'Buchung verwerfen?';

  @override
  String discardEntry({required Object entry}) {
    return '„$entry“ wird nicht mehr gesendet.';
  }

  @override
  String get discardTaken =>
      'Das Stück ist auf dem Server schon entnommen und wird dann nicht mit neuem MHD zurückgebucht.';

  @override
  String get discardMaybeSent =>
      'Hat der Server sie doch schon bekommen, bleibt sie dort gebucht.';

  @override
  String get keep => 'Behalten';

  @override
  String get discard => 'Verwerfen';

  @override
  String openedTitle({required Object title}) {
    return '$title geöffnet';
  }

  @override
  String markedTitle({required Object title}) {
    return '$title abgehakt';
  }

  @override
  String unmarkedTitle({required Object title}) {
    return '$title wieder offen';
  }

  @override
  String get noDate => 'ohne MHD';

  @override
  String bestBefore({required Object date}) {
    return 'MHD $date';
  }

  @override
  String alreadyTaken({required num n}) {
    return '$n davon schon entnommen';
  }

  @override
  String get withOwnPhoto => 'mit eigenem Foto';

  @override
  String get withPublicPicture => 'mit Bild von Open Food Facts';

  @override
  String bookedAt({required Object time}) {
    return 'gebucht $time';
  }

  @override
  String get waitingEntries => 'Wartende Buchungen';

  @override
  String get allSent => 'Alles gesendet, nichts wartet mehr.';

  @override
  String waitingForAddress({required Object server}) {
    return 'Wartet auf die Adresse $server. Gesendet wird erst, wenn sie wieder eingestellt ist.';
  }

  @override
  String get sending => 'Wird synchronisiert …';

  @override
  String get sendNow => 'Jetzt senden';

  @override
  String refused({required Object error}) {
    return 'Abgelehnt: $error';
  }

  @override
  String willRetry({required Object error}) {
    return 'Wird erneut versucht: $error';
  }

  @override
  String get waitsForRefused => 'Wartet auf die abgelehnte Buchung davor';

  @override
  String get takenNotPutBack => 'Entnommen, noch nicht zurückgebucht';

  @override
  String get sendAgain => 'Erneut senden';

  @override
  String get products => 'Produkte';

  @override
  String get removedProducts => 'Entfernte Produkte';

  @override
  String get noProducts => 'Noch keine Produkte.';

  @override
  String tooMuchListed({required Object amount}) {
    return 'Unter „Bestand“ stehen $amount zu viel. Bitte korrigieren.';
  }

  @override
  String locationsNotLoaded({required Object message}) {
    return 'Lagerorte nicht geladen: $message';
  }

  @override
  String get stockWrongUntilThen => 'Bis dahin stimmt der Bestand hier nicht.';

  @override
  String correctedChanged({required Object amount}) {
    return 'Bestand korrigiert. Inzwischen wurde noch etwas gebucht, jetzt sind es $amount.';
  }

  @override
  String correctedPackages({required Object amount}) {
    return 'Die fehlenden Packungen sind ausgetragen. Es bleiben $amount.';
  }

  @override
  String correctedTo({required Object amount, required Object before}) {
    return 'Bestand korrigiert: von $before auf $amount.';
  }

  @override
  String stockNotUpdated({required Object error}) {
    return 'Bestand nicht aktualisiert: $error';
  }

  @override
  String removeQuestion({required Object name}) {
    return '„$name“ entfernen?';
  }

  @override
  String removeStillStored({required Object amount, required num n}) {
    return 'Achtung: Davon sind noch $amount eingelagert. Sie bleiben unter „Bestand“ stehen, bis sie verbraucht sind.';
  }

  @override
  String get removeProductHint =>
      'Das Produkt verschwindet aus der Produktliste. Dort findest du es im Menü oben rechts unter „Entfernte Produkte“ wieder und kannst es zurückholen.';

  @override
  String get productsAdminsOnly =>
      'Produkte ändern dürfen nur Administratoren.';

  @override
  String get barcodeUnknownThere =>
      'Open Food Facts kennt diesen Barcode nicht.';

  @override
  String get brand => 'Marke';

  @override
  String get category => 'Kategorie';

  @override
  String get piecesPerPackage => 'Stück pro Packung';

  @override
  String get dataUpToDate =>
      'Die Daten stimmen schon mit Open Food Facts überein.';

  @override
  String get acceptedNotSaved =>
      'Übernommen. Zum Sichern noch „Speichern“ antippen.';

  @override
  String get packageSizeHint =>
      'Diese Menge wird beim Einlagern vorgeschlagen, z. B. 10 bei Eiern.';

  @override
  String get editProduct => 'Produkt bearbeiten';

  @override
  String get removeProduct => 'Produkt entfernen';

  @override
  String currentStock({required Object stock}) {
    return 'Aktuell $stock';
  }

  @override
  String get correct => 'Korrigieren';

  @override
  String get nameHint => 'Ohne Marke. Sie wird überall davor angezeigt.';

  @override
  String get barcode => 'Barcode';

  @override
  String get updateData => 'Daten aktualisieren';

  @override
  String get saveBarcodeFirst =>
      'Der Barcode ist geändert. Bitte erst speichern, dann aktualisieren.';

  @override
  String get usualLocation => 'Üblicher Lagerort';

  @override
  String get usualLocationHint => 'Wird beim Einlagern vorgeschlagen';

  @override
  String get none => 'Keiner';

  @override
  String get mainBarcode => 'Hauptbarcode';

  @override
  String get minimumStock => 'Sollbestand';

  @override
  String get minimumOff => 'Aus: Das Produkt kommt nie auf die Einkaufsliste.';

  @override
  String minimumOn({required Object n}) {
    return 'Sind weniger als $n da, kommt es auf die Einkaufsliste.';
  }

  @override
  String get idealStock => 'Idealbestand';

  @override
  String idealHint({required Object n}) {
    return 'Nachgekauft wird, bis wieder $n da sind.';
  }

  @override
  String get publicData => 'Daten von Open Food Facts';

  @override
  String get beforeEmpty => 'Bisher leer';

  @override
  String before({required Object old}) {
    return 'Bisher: $old';
  }

  @override
  String get accept => 'Übernehmen';

  @override
  String get barcodeTooShort => 'Der Barcode ist zu kurz.';

  @override
  String get addBarcode => 'Barcode hinzufügen';

  @override
  String get holdBarcode => 'Barcode ins Bild halten';

  @override
  String get orByHand => 'Oder von Hand eingeben';

  @override
  String severalWhich({required Object n}) {
    return '$n Barcodes im Bild. Welcher gehört dazu?';
  }

  @override
  String get scanAgain => 'Neu scannen';

  @override
  String get recipeSuggestions => 'Rezeptvorschläge';

  @override
  String get recipeNeedsHint =>
      'Was du hier auswählst, steht im Text, den du auf „Start“ unter „Rezeptideen“ kopierst.';

  @override
  String get diet => 'Ernährung';

  @override
  String get allergies => 'Allergien, nicht verwenden';

  @override
  String get anythingElse => 'Fehlt etwas?';

  @override
  String get addYourself => 'Selbst eintragen';

  @override
  String get otherNeedsExample => 'z. B. kein Koriander, wenig Zucker';

  @override
  String get aiWarning =>
      'Eine KI kann sich irren. Prüfe bei einer Allergie immer die Zutatenliste auf der Packung.';

  @override
  String isBackShort({required Object name}) {
    return '$name ist wieder da';
  }

  @override
  String get noRemovedProducts => 'Keine entfernten Produkte.';

  @override
  String get restore => 'Zurückholen';

  @override
  String sentMeanwhile({required Object what}) {
    return '$what. Inzwischen gesendet.';
  }

  @override
  String get allWaitingSent => 'Alle wartenden Buchungen sind gesendet.';

  @override
  String confirmedStock({required Object n, required Object what}) {
    return '$what, jetzt $n im Bestand';
  }

  @override
  String get unknownProduct => 'Unbekanntes Produkt';

  @override
  String get nameNotAvailable => 'Name nicht abrufbar';

  @override
  String get eanTooShort => 'Die EAN ist zu kurz.';

  @override
  String get linkToProduct => 'Gehört zu einem vorhandenen Produkt';

  @override
  String get cameraNoImage =>
      'Die Kamera hat kein Bild geliefert. Bitte noch einmal versuchen.';

  @override
  String photoNotRead({required Object error}) {
    return 'Foto konnte nicht ausgewertet werden: $error';
  }

  @override
  String photoFailed({required Object error}) {
    return 'Das Foto hat nicht geklappt: $error';
  }

  @override
  String get bestBeforeDate => 'Mindesthaltbarkeitsdatum';

  @override
  String get missingRestore => 'Zurückholen des Produkts';

  @override
  String get missingName => 'Produktname';

  @override
  String get missingDate => 'MHD';

  @override
  String get missingSize => 'Stück pro Packung';

  @override
  String get missingLocations => 'Lagerorte vom Server';

  @override
  String get missingLocation => 'Lagerort';

  @override
  String inputKept({required Object message}) {
    return '$message Deine Eingaben sind noch da.';
  }

  @override
  String get locationGone =>
      'Den gewählten Lagerort gibt es nicht mehr. Bitte prüfen und noch einmal einlagern.';

  @override
  String storedDone({required Object n, required Object title}) {
    return '$n × $title eingelagert';
  }

  @override
  String takenOutDone({required Object n, required Object title}) {
    return '$n × $title ausgelagert';
  }

  @override
  String openedDone({required Object date, required Object title}) {
    return '$title geöffnet, haltbar bis $date';
  }

  @override
  String get toStart => 'Zur Startseite';

  @override
  String get startOver => 'Neu beginnen';

  @override
  String get store => 'Einlagern';

  @override
  String get takeOut => 'Auslagern';

  @override
  String removedFromList({required Object name}) {
    return '„$name“ wurde aus der Produktliste entfernt.';
  }

  @override
  String get removedCannotStore =>
      'Einlagern geht erst, wenn ein Administrator es zurückholt.';

  @override
  String get removedCanTakeOut => 'Was noch da ist, kannst du auslagern.';

  @override
  String severalBarcodes({required Object n}) {
    return '$n Barcodes im Bild';
  }

  @override
  String get whichItem => 'Welchen Artikel meinst du?';

  @override
  String get searchingName => 'Name wird gesucht …';

  @override
  String get holdDate => 'MHD mittig in den Rahmen halten';

  @override
  String get dateNearEdge => 'Datum weiter in die Mitte halten';

  @override
  String get dateSideways => 'Packung oder Handy drehen';

  @override
  String get dateHoldStill => 'Ruhig halten';

  @override
  String get noDateYet =>
      'Noch kein Datum erkannt. Licht einschalten, Abstand ändern oder das Datum von Hand wählen.';

  @override
  String get takeDatePhoto => 'Foto auswerten';

  @override
  String get byHand => 'Von Hand';

  @override
  String get phoneCamera => 'Handy-Kamera';

  @override
  String get withoutDate => 'Ohne MHD';

  @override
  String get foundDate => 'Erkanntes Datum';

  @override
  String get monthOnly =>
      'Nur Monat und Jahr gelesen, deshalb gilt der letzte Tag. Steht auf der Packung auch ein Tag? Dann bitte neu aufnehmen.';

  @override
  String yearAdded({required Object year}) {
    return 'Kein Jahr gelesen, deshalb ist $year ergänzt. Steht auf der Packung ein Jahr? Dann bitte neu aufnehmen.';
  }

  @override
  String get maybeMade =>
      'Ist das vielleicht das Herstelldatum? Dann bitte das MHD neu aufnehmen.';

  @override
  String get noDateFound => 'Kein Datum erkannt.';

  @override
  String get retake => 'Neu aufnehmen';

  @override
  String get eanByHand => 'EAN von Hand eingeben';

  @override
  String get searchEan => 'EAN suchen';

  @override
  String get searchAgain => 'Produkt erneut suchen';

  @override
  String get product => 'Produkt';

  @override
  String get productSuggested =>
      'Neu. Vorschlag von Open Food Facts, bitte prüfen';

  @override
  String get productNew => 'Neues Produkt, bitte Namen eingeben';

  @override
  String get productOffline =>
      'Bitte Marke und Namen eingeben. Kennt der Server den Barcode schon, gilt das vorhandene Produkt.';

  @override
  String get productOfflineCheck =>
      'Bitte prüfen. Kennt der Server den Barcode schon, gilt das vorhandene Produkt.';

  @override
  String get publicSearching =>
      'Keine Verbindung zum Server. Die App sucht bei Open Food Facts …';

  @override
  String get publicFound =>
      'Keine Verbindung zum Server. Der Vorschlag kommt direkt von Open Food Facts.';

  @override
  String get publicUnknown =>
      'Keine Verbindung zum Server. Open Food Facts kennt diesen Barcode nicht.';

  @override
  String get publicUnreachable =>
      'Weder der Server noch Open Food Facts ist erreichbar. WLAN, VPN oder mobile Daten prüfen.';

  @override
  String get retakeDate => 'MHD neu aufnehmen';

  @override
  String get storageLocation => 'Lagerort';

  @override
  String get noneAvailable => 'Keine vorhanden';

  @override
  String get reloadLocations => 'Lagerorte neu laden';

  @override
  String get addLocation => 'Lagerort hinzufügen';

  @override
  String get productPicture => 'Produktbild';

  @override
  String get ownPhoto => 'Eigenes Foto';

  @override
  String get publicPicture => 'Bild von Open Food Facts';

  @override
  String get takePhoto => 'Foto aufnehmen';

  @override
  String get noPictureChoice => 'Kein Bild';

  @override
  String get offlineTakeOutOnly =>
      'Ohne Verbindung lassen sich nur Artikel auslagern, die auf dem Handy bekannt sind.';

  @override
  String get notInStock => 'Dieses Produkt ist aktuell nicht eingelagert.';

  @override
  String get nextProduct => 'Nächstes Produkt';

  @override
  String get takeFirst => 'Zuerst entnehmen';

  @override
  String get takeFromThis => 'Aus dieser Packung entnehmen';

  @override
  String get chooseOtherPackage => 'Andere Packung wählen';

  @override
  String get packageLess => '− Packung';

  @override
  String get packageMore => '+ Packung';

  @override
  String piecesPerPackageIs({required Object n}) {
    return 'Stück pro Packung: $n';
  }

  @override
  String rememberedSize({required Object size}) {
    return 'Bisher gemerkt: $size.';
  }

  @override
  String sizeInName({required Object amount}) {
    return 'Im Namen stehen $amount. Ist das der Inhalt einer Packung?';
  }

  @override
  String acceptNumber({required Object n}) {
    return '$n übernehmen';
  }

  @override
  String get quantity => 'Menge';

  @override
  String stillMissing({required Object what}) {
    return 'Es fehlt noch: $what';
  }

  @override
  String storePieces({required Object amount}) {
    return '$amount einlagern';
  }

  @override
  String get opened => 'Geöffnet';

  @override
  String get addressSaved => 'Adresse gespeichert';

  @override
  String get loggedIn => 'Angemeldet';

  @override
  String loggedInAs({required Object name}) {
    return 'Angemeldet als $name';
  }

  @override
  String get userNotLoaded => 'Benutzer nicht geladen';

  @override
  String get historyHint => 'Wer wann was gebucht hat';

  @override
  String get users => 'Benutzer';

  @override
  String get usersHint => 'Anlegen, sperren, Passwort und Rechte';

  @override
  String get settings => 'Einstellungen';

  @override
  String get productsHint =>
      'Alles, was schon gescannt wurde, auch ohne Bestand';

  @override
  String get recipeNeedsEmpty => 'Ernährung und Allergien angeben';

  @override
  String get maintenanceTasks => 'Wartungsaufgaben';

  @override
  String get maintenanceHint =>
      'Zum Beispiel Filter wechseln. Fälliges steht auf „Start“.';

  @override
  String get server => 'Server';

  @override
  String get saveAddress => 'Adresse speichern';

  @override
  String get appearance => 'Darstellung';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Hell';

  @override
  String get themeDark => 'Dunkel';

  @override
  String get showOcr => 'OCR-Rohtext anzeigen';

  @override
  String get showOcrHint => 'Zeigt beim MHD-Scan, was die Erkennung liest.';

  @override
  String get ocrLabHint => 'MHD-Erkennung ausprobieren, ohne etwas zu buchen.';

  @override
  String get logOutHint => 'Du kommst zurück zur Anmeldung.';

  @override
  String get logOutQuestion => 'Abmelden?';

  @override
  String get logOut => 'Abmelden';

  @override
  String get shoppingEmpty =>
      'Nichts einzukaufen. Produkte erscheinen hier, sobald ihr Sollbestand unterschritten ist. Den Sollbestand stellst du unter „Optionen → Produkte“ ein.';

  @override
  String get roleAdmin => 'Administrator';

  @override
  String get roleUser => 'Benutzer';

  @override
  String userCanLogIn({required Object name}) {
    return '$name kann sich jetzt anmelden';
  }

  @override
  String get thisIsYou =>
      'Das bist du. Sperren und Rechte ändern kann nur ein anderer Administrator.';

  @override
  String get newPassword => 'Neues Passwort';

  @override
  String get newPasswordLogsOut => 'Beendet die Anmeldung auf allen Geräten';

  @override
  String get newPasswordNextLogin => 'Gilt ab der nächsten Anmeldung';

  @override
  String get revokeAdmin => 'Administratorrechte entziehen';

  @override
  String get revokeAdminHint => 'Kann weiter einlagern und verbrauchen';

  @override
  String get makeAdmin => 'Zum Administrator machen';

  @override
  String get makeAdminHint => 'Darf dann auch Benutzer und Produkte verwalten';

  @override
  String get block => 'Sperren';

  @override
  String get blockHint => 'Kommt sofort nicht mehr hinein';

  @override
  String get unblock => 'Entsperren';

  @override
  String get unblockHint => 'Kann sich wieder anmelden';

  @override
  String get ownPasswordSaved =>
      'Neues Passwort gespeichert. Bitte damit neu anmelden.';

  @override
  String passwordSaved({required Object name}) {
    return 'Neues Passwort für $name gespeichert';
  }

  @override
  String makeAdminQuestion({required Object name}) {
    return '$name zum Administrator machen?';
  }

  @override
  String get makeAdminWarning =>
      'Administratoren dürfen alles, auch andere Benutzer sperren und deren Passwort ändern.';

  @override
  String get giveRights => 'Rechte geben';

  @override
  String blockQuestion({required Object name}) {
    return '$name sperren?';
  }

  @override
  String get blockWarning =>
      'Die Anmeldung endet auf allen Geräten. Gebuchtes bleibt erhalten, Entsperren geht jederzeit.';

  @override
  String get newUser => 'Neuer Benutzer';

  @override
  String userYou({required Object name}) {
    return '$name (du)';
  }

  @override
  String get saveAnyway => 'Trotzdem speichern';

  @override
  String unclearPassword({required Object message}) {
    return '$message\nOb das neue Passwort schon gilt, ist offen.';
  }

  @override
  String newPasswordFor({required Object name}) {
    return 'Neues Passwort für $name';
  }

  @override
  String get ownPasswordHint =>
      'Danach musst du dich mit dem neuen Passwort neu anmelden, auch auf diesem Handy. Wartende Buchungen bleiben erhalten.';

  @override
  String passwordHint({required Object name}) {
    return 'Danach muss sich $name auf allen Geräten neu anmelden.';
  }

  @override
  String get usernameRules =>
      'Mindestens 3 Zeichen: Buchstaben ohne Umlaute, Ziffern, Punkt, _ und -';

  @override
  String atLeast({required Object n}) {
    return 'Mindestens $n Zeichen';
  }

  @override
  String atLeastSoFar({required Object count, required Object n}) {
    return 'Mindestens $n Zeichen, bisher $count';
  }

  @override
  String atMost({required Object n}) {
    return 'Höchstens $n Zeichen';
  }

  @override
  String get adminHint => 'Darf auch Benutzer und Produkte verwalten';

  @override
  String barcodeAt({required Object barcode, required Object position}) {
    return 'Barcode $position, $barcode';
  }

  @override
  String get cameraDenied =>
      'Ohne Kamera-Berechtigung geht nur die Eingabe von Hand.';

  @override
  String get openSettings => 'Einstellungen öffnen';

  @override
  String get restartCamera => 'Kamera neu starten';

  @override
  String get tapBarcode => 'Barcode antippen oder in die Mitte halten';

  @override
  String get tapOrHold => 'Kurz halten oder einen anderen antippen';

  @override
  String get zoom => 'Zoom';

  @override
  String get lightOff => 'Licht aus';

  @override
  String get lightOn => 'Licht an';

  @override
  String get stockReloaded =>
      'Der Bestand ist neu geladen. Bitte prüfe deine Angaben noch einmal.';

  @override
  String get unclearCorrection =>
      'Ob die Korrektur angekommen ist, ist offen. „Erneut versuchen“ bucht sie nicht doppelt.';

  @override
  String stockChange({
    required Object after,
    required Object before,
    required Object n,
  }) {
    return 'Von $before auf $after, also $n';
  }

  @override
  String get correctStock => 'Bestand korrigieren';

  @override
  String howMuchReally({required Object name}) {
    return 'Wie viel $name ist wirklich da?';
  }

  @override
  String sameButListed({required Object app, required Object listed}) {
    return 'So viel steht schon in $app, unter „Bestand“ aber noch $listed.';
  }

  @override
  String sameStock({required Object app}) {
    return 'So viel steht schon in $app.';
  }

  @override
  String get reason => 'Grund';

  @override
  String get tryAgain => 'Erneut versuchen';

  @override
  String get whichMissingOne => 'Welche fehlt?';

  @override
  String whichMissing({required Object n}) {
    return 'Welche $n fehlen?';
  }

  @override
  String chosenOf({required Object all, required Object n}) {
    return 'Ausgewählt: $n von $all';
  }

  @override
  String get discardChanges => 'Änderungen verwerfen?';

  @override
  String get keepEditing => 'Weiter bearbeiten';

  @override
  String get notProtected => 'Verbindung ist nicht geschützt';

  @override
  String notProtectedText({required Object address}) {
    return '$address liegt nicht im Heimnetz. Benutzername und Passwort gehen unverschlüsselt durchs Internet, andere könnten sie mitlesen.\n\nKann der Server https, gib die Adresse mit „https://“ am Anfang ein.';
  }

  @override
  String get whichPackage => 'Aus welcher Packung?';

  @override
  String get firstToExpire => 'Zuerst ablaufende';

  @override
  String get standard => 'Vorgabe';

  @override
  String get waitingForServer => 'wartet noch auf den Server';

  @override
  String remembersForProduct({required Object app}) {
    return '$app merkt sich die Zahl für dieses Produkt.';
  }

  @override
  String get howManyInPackage => 'Wie viele Stück sind in einer Packung?';

  @override
  String get otherNumber => 'Andere Zahl';

  @override
  String get ok => 'OK';

  @override
  String get alreadyTakenQuestion => 'Schon etwas entnommen?';

  @override
  String get yesNothingLeft => 'Ja, es ist nichts mehr da';

  @override
  String get productOpened => 'Produkt geöffnet';

  @override
  String get howLongOpened =>
      'Wie viele Tage ist das Produkt nach dem Öffnen haltbar?';

  @override
  String get cannotKeepLonger =>
      'Produkt kann nicht länger haltbar gemacht werden.';

  @override
  String newDate({required Object date}) {
    return 'Neues MHD: $date';
  }

  @override
  String get less => 'Weniger';

  @override
  String get enterNumber => 'Zahl eingeben';

  @override
  String get more => 'Mehr';

  @override
  String sizeFromPublic({required Object amount}) {
    return '$amount, laut Open Food Facts';
  }

  @override
  String get otherSize => 'Andere';

  @override
  String sizeSuggested({required Object n}) {
    return 'Laut Open Food Facts sind es $n. Bitte antippen, was stimmt.';
  }

  @override
  String barcodeAlreadyHere({required Object barcode}) {
    return 'Den Barcode $barcode hat dieses Produkt schon.';
  }

  @override
  String addBarcodeHint({required Object barcode}) {
    return 'Der Barcode $barcode gehört dann zu diesem Produkt.';
  }

  @override
  String barcodeAdded({required Object barcode, required Object size}) {
    return 'Barcode $barcode hinzugefügt, $size.';
  }

  @override
  String sameProduct({required Object message}) {
    return '$message. Ist das dasselbe Produkt?';
  }

  @override
  String mergedHere({required Object amount, required Object product}) {
    return '„$product“ ist jetzt hier enthalten. Im Bestand sind $amount.';
  }

  @override
  String remembersForOneBarcode({
    required Object app,
    required Object barcode,
  }) {
    return '$app merkt sich die Zahl für den Barcode $barcode.';
  }

  @override
  String get removeBarcodeQuestion => 'Barcode entfernen?';

  @override
  String removeBarcodeHint({required Object barcode}) {
    return 'Beim nächsten Scannen ist $barcode wieder unbekannt. Am Bestand ändert sich nichts.';
  }

  @override
  String barcodeRemoved({required Object barcode}) {
    return 'Barcode $barcode entfernt.';
  }

  @override
  String get noBarcodeYet => 'Noch keiner';

  @override
  String get barcodes => 'Barcodes';

  @override
  String get furtherBarcodes => 'Weitere';

  @override
  String get noBarcode => 'Dieses Produkt hat keinen Barcode.';

  @override
  String get mergeWithOther => 'Mit anderem Produkt zusammenführen';

  @override
  String changeBarcode({required Object barcode}) {
    return 'Barcode $barcode ändern';
  }

  @override
  String get changeSize => 'Packungsgröße ändern';

  @override
  String cameraNotOpening({required Object error}) {
    return 'Die Kamera lässt sich nicht öffnen: $error';
  }

  @override
  String photoNotReadable({required Object error}) {
    return 'Das Foto lässt sich nicht lesen: $error';
  }

  @override
  String get searchingPicture => 'Der Server sucht bei Open Food Facts …';

  @override
  String get noPublicPicture =>
      'Open Food Facts hat kein Bild zu diesem Produkt.';

  @override
  String get fetchingPicture =>
      'Der Server holt das Bild. Das dauert bis zu 20 Sekunden.';

  @override
  String get pictureAccepted => 'Bild übernommen.';

  @override
  String get takeThisPicture => 'Dieses Bild nehmen?';

  @override
  String get pictureReplaced => 'Das jetzige Bild geht dabei verloren.';

  @override
  String get replace => 'Ersetzen';

  @override
  String get cameraOpening => 'Die Kamera wird geöffnet …';

  @override
  String get photoUploading => 'Das Foto wird hochgeladen …';

  @override
  String get photoSaved => 'Foto gespeichert.';

  @override
  String get removePictureQuestion => 'Bild entfernen?';

  @override
  String get removePictureHint => 'Das Bild wird auf dem Server gelöscht.';

  @override
  String get pictureRemoving => 'Das Bild wird entfernt …';

  @override
  String get pictureRemoved => 'Bild entfernt.';

  @override
  String get uploadAgain => 'Foto noch einmal hochladen';

  @override
  String get removePicture => 'Bild entfernen';

  @override
  String get cropPicture => 'Bild zuschneiden';

  @override
  String get crop => 'Zuschneiden';

  @override
  String get cropHint =>
      'Ecken oder Ränder ziehen, bis nur noch das Produkt zu sehen ist.';

  @override
  String get wholePicture => 'Ganzes Bild';

  @override
  String get cropFailed => 'Das Bild lässt sich nicht zuschneiden.';

  @override
  String get fetchPicture => 'Bild aus Open Food Facts holen';

  @override
  String get pictureLoading => 'Bild wird geladen …';

  @override
  String get pictureNotShown =>
      'Das Bild lässt sich gerade nicht anzeigen. Du kannst es trotzdem nehmen, der Server holt es selbst.';

  @override
  String get loadAgain => 'Noch einmal laden';

  @override
  String address({required Object app}) {
    return '$app-Adresse';
  }

  @override
  String get checking => 'Prüfe …';

  @override
  String get checkConnection => 'Verbindung prüfen';

  @override
  String get expiryDate => 'Ablaufdatum';

  @override
  String get sortBy => 'Sortieren nach';

  @override
  String get reset => 'Zurücksetzen';

  @override
  String get choosePeriod => 'Zeitraum wählen';

  @override
  String notCurrent({required Object error}) {
    return 'Nicht aktuell: $error';
  }

  @override
  String expiredDays({required Object n}) {
    return 'seit $n Tagen abgelaufen';
  }

  @override
  String get expiredYesterday => 'gestern abgelaufen';

  @override
  String get expiresToday => 'läuft heute ab';

  @override
  String get openWaiting =>
      'Tippe auf der Startseite auf die wartenden Buchungen, um sie zu klären.';

  @override
  String refusedCount({required num n}) {
    return '$n abgelehnt, bitte ansehen';
  }

  @override
  String get tapToView => 'Antippen zum Ansehen';

  @override
  String get sendingFailed =>
      'Beim Senden gab es einen Fehler. Es wird erneut versucht.';

  @override
  String offlineAsOf({required Object time}) {
    return 'Keine Verbindung. Stand von $time.';
  }

  @override
  String get discardPictures => 'Bilder verwerfen?';

  @override
  String get discardPicturesHint =>
      'Eingelagert bleibt alles, nur die Bilder werden nicht mehr gesendet.';

  @override
  String get continueWithoutPicture => 'Ohne Bild weiter';

  @override
  String get sendPictureAgain => 'Bild noch einmal senden';

  @override
  String picturesForAddress({required Object server}) {
    return 'Produktbilder warten auf die Adresse $server. Gesendet werden sie erst, wenn sie wieder eingestellt ist.';
  }

  @override
  String get discardPicturesButton => 'Bilder verwerfen';
}
