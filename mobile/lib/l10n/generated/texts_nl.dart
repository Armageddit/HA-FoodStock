// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'texts.dart';

// ignore_for_file: type=lint

/// The translations for Dutch Flemish (`nl`).
class TextsNl extends Texts {
  TextsNl([String locale = 'nl']) : super(locale);

  @override
  String get languageName => 'Nederlands';

  @override
  String get languageFlag => '🇳🇱';

  @override
  String get language => 'Taal';

  @override
  String get languageOfPhone => 'Zoals de telefoon';

  @override
  String date({
    required Object d,
    required Object dd,
    required String m,
    required Object mm,
    required Object yyyy,
  }) {
    return '$dd-$mm-$yyyy';
  }

  @override
  String dayAndTime({required Object day, required Object time}) {
    return '$day, $time';
  }

  @override
  String pieces({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n stuks',
      one: '$n stuk',
    );
    return '$_temp0';
  }

  @override
  String get piecesUnit => 'stuks';

  @override
  String amountOf({required Object amount, required Object part}) {
    return '$part van $amount';
  }

  @override
  String inStockAmount({required Object amount}) {
    return '$amount op voorraad';
  }

  @override
  String packages({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n verpakkingen',
      one: '$n verpakking',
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
    return '$packages en $rest = $total';
  }

  @override
  String get left => 'links';

  @override
  String get right => 'rechts';

  @override
  String get top => 'boven';

  @override
  String get bottom => 'onder';

  @override
  String nthFromLeft({required Object n}) {
    return 'nr. $n van links';
  }

  @override
  String nthFromTop({required Object n}) {
    return 'nr. $n van boven';
  }

  @override
  String mergeUnclear({
    required Object amount,
    required Object source,
    required Object target,
  }) {
    return '“$source” bestaat niet meer. Of het is samengevoegd met “$target”, is niet vast te stellen. Daar is nu $amount op voorraad.';
  }

  @override
  String mergeFailed({required Object source, required Object target}) {
    return '“$source” bestaat niet meer. Het is niet samengevoegd met “$target”.';
  }

  @override
  String get all => 'Alle';

  @override
  String get expired => 'Over de datum';

  @override
  String get urgent => 'Dringend';

  @override
  String get soon => 'Binnenkort';

  @override
  String get nothingExpiring =>
      'Niets gaat in de komende 14 dagen over de datum.';

  @override
  String get nothingExpired => 'Niets is over de datum.';

  @override
  String get nothingUrgent =>
      'Niets gaat vandaag of in de komende 3 dagen over de datum.';

  @override
  String get nothingSoon => 'Niets gaat over 4 tot 7 dagen over de datum.';

  @override
  String undoTakeOutBy({required Object amount, required Object title}) {
    return '$title: de voorraad stijgt met $amount. Houdbaarheid en bewaarplek blijven zoals ze waren.';
  }

  @override
  String undoTakeOutTo({
    required Object amount,
    required Object before,
    required Object title,
  }) {
    return '$title: de voorraad stijgt van $before naar $amount. Houdbaarheid en bewaarplek blijven zoals ze waren.';
  }

  @override
  String putBackDone({required Object amount, required Object title}) {
    return '$title teruggelegd. Voorraad: $amount';
  }

  @override
  String get assignBarcode => 'Barcode koppelen';

  @override
  String get assignBarcodeQuestion => 'Barcode koppelen?';

  @override
  String get assign => 'Koppelen';

  @override
  String assignBarcodeTo({required Object barcode, required Object product}) {
    return 'De barcode $barcode hoort dan bij “$product”.';
  }

  @override
  String assignBarcodeToSize({
    required Object barcode,
    required Object product,
    required Object size,
  }) {
    return 'De barcode $barcode hoort dan bij “$product”, $size.';
  }

  @override
  String entriesStillWaiting({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n boekingen wachten nog',
      one: '$n boeking wacht nog',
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
      other: 'worden ze',
      one: 'wordt deze',
    );
    return 'Ingevoerd door: $names. Na het inloggen $_temp0 verzonden onder de naam “$name”.\n\nWilt u dat niet, log dan eerst in met de juiste naam.';
  }

  @override
  String dateBy({required Object date, required Object who}) {
    return '$date door $who';
  }

  @override
  String taskDone({required Object name}) {
    return '“$name” is klaar.';
  }

  @override
  String taskDoneNext({required Object date, required Object name}) {
    return '“$name” is klaar. Volgende keer op $date.';
  }

  @override
  String taskOpen({required Object name}) {
    return '“$name” staat weer open.';
  }

  @override
  String taskOpenDue({required Object date, required Object name}) {
    return '“$name” staat weer open, datum $date.';
  }

  @override
  String daysWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'dagen',
      one: 'dag',
    );
    return '$_temp0';
  }

  @override
  String weeksWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'weken',
      one: 'week',
    );
    return '$_temp0';
  }

  @override
  String monthsWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'maanden',
      one: 'maand',
    );
    return '$_temp0';
  }

  @override
  String yearsWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'jaar',
      one: 'jaar',
    );
    return '$_temp0';
  }

  @override
  String everyDays({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'elke $n dagen',
      one: 'elke dag',
    );
    return '$_temp0';
  }

  @override
  String everyWeeks({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'elke $n weken',
      one: 'elke week',
    );
    return '$_temp0';
  }

  @override
  String everyMonths({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'elke $n maanden',
      one: 'elke maand',
    );
    return '$_temp0';
  }

  @override
  String everyYears({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'elke $n jaar',
      one: 'elk jaar',
    );
    return '$_temp0';
  }

  @override
  String removedWithStock({required Object stock}) {
    return 'Verwijderd, $stock';
  }

  @override
  String minimumIs({required Object n}) {
    return 'Minimumvoorraad $n';
  }

  @override
  String idealIs({required Object n}) {
    return 'Ideale voorraad $n';
  }

  @override
  String mergeLosesOne({required Object product, required Object what}) {
    return '$what van “$product” vervalt.';
  }

  @override
  String mergeLosesBoth({
    required Object ideal,
    required Object minimum,
    required Object product,
  }) {
    return '$minimum en $ideal van “$product” vervallen.';
  }

  @override
  String mergeStockLess({required Object after, required Object amount}) {
    return 'Daar is $amount meer uitgehaald dan ingeruimd. Voorraad daarna: $after.';
  }

  @override
  String mergeStockMore({
    required Object after,
    required Object amount,
    required num n,
  }) {
    return 'Er komt $amount bij. Voorraad daarna: $after. Telt een sixpack daar als 1, dan blijft dat zo. U kunt het aantal daarna wijzigen met “Corrigeren”.';
  }

  @override
  String storeTitle({required Object n, required Object title}) {
    return '$n × $title inruimen';
  }

  @override
  String takeOutTitle({required Object n, required Object title}) {
    return '$n × $title uithalen';
  }

  @override
  String fromPackage({required Object package}) {
    return 'uit verpakking $package';
  }

  @override
  String packageNumber({required Object n}) {
    return 'nr. $n';
  }

  @override
  String stillListed({required Object amount, required Object app}) {
    return 'Onder “Voorraad” staat nog $amount. $app weet niet welke verpakkingen ontbreken.';
  }

  @override
  String get stillListedFix => 'Met “Corrigeren” kunt u ze verwijderen.';

  @override
  String get packageNotAvailable =>
      'De gekozen verpakking is niet meer beschikbaar.';

  @override
  String get firstAgain =>
      'Nu geldt weer de verpakking die als eerste verloopt.';

  @override
  String openedHalf({required Object error, required Object title}) {
    return '1 × $title is uitgehaald, maar nog niet teruggelegd met de nieuwe houdbaarheid: $error U vindt het bij de wachtende boekingen.';
  }

  @override
  String get queuedLater => 'Opgeslagen op de telefoon, wordt later verzonden.';

  @override
  String get queuedBehindRefused =>
      'Opgeslagen op de telefoon, wordt verzonden na de geweigerde boeking ervoor.';

  @override
  String productKnown({required Object n}) {
    return 'Bekend, nu $n op voorraad';
  }

  @override
  String productRemoved({required Object n}) {
    return 'Verwijderd, nu $n op voorraad';
  }

  @override
  String isAdminNow({required Object name}) {
    return '$name is nu beheerder';
  }

  @override
  String isUserNow({required Object name}) {
    return '$name is nu een gewone gebruiker';
  }

  @override
  String isUnblocked({required Object name}) {
    return '$name is gedeblokkeerd';
  }

  @override
  String isBlocked({required Object name}) {
    return '$name is geblokkeerd';
  }

  @override
  String get blocked => 'geblokkeerd';

  @override
  String get reasonCounted => 'Nageteld';

  @override
  String get reasonThrownAway => 'Weggegooid';

  @override
  String get reasonGivenAway => 'Weggegeven';

  @override
  String changeLess({required Object change}) {
    return '$change minder.';
  }

  @override
  String changeMoreListed({required Object change, required Object listed}) {
    return '$change meer. Onder “Voorraad” staat nog $listed.';
  }

  @override
  String changeMore({required Object change}) {
    return '$change meer, zonder houdbaarheid.';
  }

  @override
  String takenFromThis({required Object amount, required num n}) {
    return 'Er was al eerder $amount uitgehaald. Kwam dat uit deze verpakking?';
  }

  @override
  String takenFromThese({
    required Object amount,
    required num n,
    required Object quantity,
  }) {
    return 'Er was al eerder $amount uitgehaald. Kwam dat uit deze $quantity?';
  }

  @override
  String takenMore({required Object amount}) {
    return 'Bij “Ja” is dit allemaal al op en ontbreekt er nog $amount.';
  }

  @override
  String noThereAre({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Nee, er zijn er $n',
      one: 'Nee, er is er $n',
    );
    return '$_temp0';
  }

  @override
  String yesLeft({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Ja, dan zijn er nog $n',
      one: 'Ja, dan is er nog $n',
    );
    return '$_temp0';
  }

  @override
  String perPackage({required Object amount}) {
    return '$amount per verpakking';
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
    return 'Alleen het aantal per verpakking ($n) is nog niet opgeslagen: $error\nU kunt het hierboven wijzigen bij de barcode $barcode.';
  }

  @override
  String barcodesSame({required Object amount, required Object n}) {
    return '$n barcodes met elk $amount';
  }

  @override
  String barcodesDifferent({
    required Object first,
    required Object last,
    required Object n,
  }) {
    return '$n barcodes met $first en $last';
  }

  @override
  String barcodeAndMore({required Object barcode, required num n}) {
    return '$barcode en nog $n';
  }

  @override
  String showProducts({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n producten tonen',
      one: '$n product tonen',
    );
    return '$_temp0';
  }

  @override
  String nextDays({required Object n}) {
    return 'Komende $n dagen';
  }

  @override
  String lastDays({required Object n}) {
    return 'Afgelopen $n dagen';
  }

  @override
  String olderThanDays({required Object n}) {
    return 'Meer dan $n dagen geleden';
  }

  @override
  String get lastStored => 'Laatst ingeruimd';

  @override
  String daysLeft({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'nog $n dagen',
      one: 'nog $n dag',
    );
    return '$_temp0';
  }

  @override
  String entriesKept({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n boekingen wachten nog op deze telefoon. Ze blijven bewaard.',
      one: '$n boeking wacht nog op deze telefoon. Die blijft bewaard.',
    );
    return '$_temp0';
  }

  @override
  String entriesNotSentHere({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n boekingen voor dit product zijn',
      one: '$n boeking voor dit product is',
    );
    return '$_temp0 nog niet bij de server.';
  }

  @override
  String entriesNotSent({required num n, required Object product}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n boekingen voor “$product” zijn',
      one: '$n boeking voor “$product” is',
    );
    return '$_temp0 nog niet bij de server.';
  }

  @override
  String sentWhenReachable({required num n}) {
    return 'Wordt verzonden zodra de server bereikbaar is';
  }

  @override
  String entriesElsewhere({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n boekingen',
      one: '$n boeking',
    );
    return '$_temp0 voor een ander serveradres';
  }

  @override
  String entriesWaiting({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n boekingen wachten',
      one: '$n boeking wacht',
    );
    return '$_temp0';
  }

  @override
  String get todayInText => 'vandaag';

  @override
  String picturesWaiting({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '$n productafbeeldingen worden opgeslagen zodra de server bereikbaar is.',
      one:
          '$n productafbeelding wordt opgeslagen zodra de server bereikbaar is.',
    );
    return '$_temp0';
  }

  @override
  String pictureMissing({required Object error, required Object product}) {
    return '“$product” is ingeruimd, maar de afbeelding ontbreekt: $error U kunt die ook later toevoegen, onder “Opties → Producten”.';
  }

  @override
  String get vegetarian => 'Vegetarisch';

  @override
  String get vegan => 'Veganistisch';

  @override
  String get glutenFree => 'Glutenvrij';

  @override
  String get lactoseFree => 'Lactosevrij';

  @override
  String get nuts => 'Noten';

  @override
  String get peanuts => 'Pinda’s';

  @override
  String get milk => 'Melk';

  @override
  String get eggs => 'Eieren';

  @override
  String get soy => 'Soja';

  @override
  String get fish => 'Vis';

  @override
  String get crustaceans => 'Schaaldieren';

  @override
  String get molluscs => 'Weekdieren';

  @override
  String get celery => 'Selderij';

  @override
  String get mustard => 'Mosterd';

  @override
  String get sesame => 'Sesam';

  @override
  String get lupin => 'Lupine';

  @override
  String get sulphites => 'Sulfieten';

  @override
  String get gluten => 'Gluten';

  @override
  String without({required Object what}) {
    return 'zonder $what';
  }

  @override
  String get promptNeeds =>
      'Dit geldt voor elk recept en gaat voor al het andere:';

  @override
  String promptDiet({required Object list}) {
    return 'Voeding: $list';
  }

  @override
  String promptAllergies({required Object list}) {
    return 'Allergieën, ook sporen zijn niet toegestaan: $list';
  }

  @override
  String promptOther({required Object text}) {
    return 'Verder: $text';
  }

  @override
  String get promptSkip =>
      'Laat eten uit mijn voorraad weg dat hier niet bij past, ook als het bijna over de datum is.';

  @override
  String get promptCheck =>
      'Noem de producten waarvan ik de ingrediëntenlijst op de verpakking moet controleren.';

  @override
  String get sessionExpired => 'Uw sessie is verlopen. Log opnieuw in.';

  @override
  String savedLoginUnreadable({required Object error}) {
    return 'De opgeslagen aanmelding is niet leesbaar: $error';
  }

  @override
  String get start => 'Start';

  @override
  String get scan => 'Scannen';

  @override
  String get stock => 'Voorraad';

  @override
  String get options => 'Opties';

  @override
  String packagesNone({required Object amount}) {
    return '$amount, geen hele verpakking';
  }

  @override
  String get noCamera => 'Geen camera gevonden';

  @override
  String get cameraError => 'Camerafout';

  @override
  String get cameraNotStarting => 'De camera start niet.';

  @override
  String cameraErrorDetails({required Object error}) {
    return 'Camerafout: $error';
  }

  @override
  String get cameraStalled => 'De camera levert geen beelden meer.';

  @override
  String get enterAddress => 'Voer een adres in';

  @override
  String get invalidAddress => 'Ongeldig adres, bijv. 192.168.1.10:8000';

  @override
  String get otherServerLogin =>
      'U bent op dit adres nog niet ingelogd. Log opnieuw in.';

  @override
  String get noLoginToken => 'De server heeft geen inlogtoken gestuurd.';

  @override
  String get pleaseLogIn => 'Log opnieuw in.';

  @override
  String get adminsOnly => 'Dit mogen alleen beheerders.';

  @override
  String checkNoHttps({required Object message}) {
    return '$message\nZonder https kunnen anderen op internet het wachtwoord meelezen.';
  }

  @override
  String get checkNoDatabase =>
      'De server draait, maar kan zijn database niet bereiken.';

  @override
  String checkNotOurs({required Object app, required Object status}) {
    return 'Op dit adres antwoordt geen $app (HTTP $status).';
  }

  @override
  String get checkOk => 'Verbonden. Server en database antwoorden.';

  @override
  String get checkLoginValid =>
      'Verbonden. De opgeslagen aanmelding is geldig.';

  @override
  String get checkLoginExpired =>
      'Verbonden, maar de opgeslagen aanmelding is verlopen.';

  @override
  String checkLoginUnknown({required Object status}) {
    return 'Verbonden. Aanmelding niet te controleren (HTTP $status).';
  }

  @override
  String unexpectedAnswer({required Object app}) {
    return 'Onverwacht antwoord. Is dit het adres van $app?';
  }

  @override
  String serverStillBusy({required Object seconds}) {
    return 'De server is na $seconds s nog niet klaar.';
  }

  @override
  String serverNoAnswer({required Object seconds}) {
    return 'De server antwoordt niet ($seconds s gewacht).';
  }

  @override
  String get serverOffline => 'Server niet bereikbaar. Controleer wifi of VPN.';

  @override
  String get tlsFailed =>
      'Beveiligde verbinding mislukt (controleer het certificaat).';

  @override
  String get notAllowed => 'U hebt hiervoor geen toestemming.';

  @override
  String get notFound => 'Niet gevonden.';

  @override
  String tooManyAttempts({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n seconden',
      one: '$n seconde',
    );
    return 'Te veel pogingen. Probeer het over $_temp0 opnieuw.';
  }

  @override
  String get tooManyAttemptsLater =>
      'Te veel pogingen. Probeer het later opnieuw.';

  @override
  String serverError({required Object status}) {
    return 'Serverfout (HTTP $status).';
  }

  @override
  String requestFailed({required Object status}) {
    return 'Verzoek mislukt (HTTP $status).';
  }

  @override
  String get taskChanged =>
      'De taak is intussen gewijzigd. Bekijk die nog eens.';

  @override
  String get photoUnreadable => 'De foto op de telefoon is niet leesbaar.';

  @override
  String get serverChanged => 'Het serveradres is gewijzigd.';

  @override
  String get queueUnreadable =>
      'De wachtende boekingen op de telefoon zijn niet leesbaar.';

  @override
  String get queueNotSaved =>
      'De boeking kon niet op de telefoon worden opgeslagen.';

  @override
  String get appError =>
      'Onverwachte fout in de app. Blijft dit zo, verwijder dan de boeking en voer die opnieuw in.';

  @override
  String get forChosenPackage => 'Voor een bepaalde verpakking';

  @override
  String get forSettling => 'Voor het verrekenen van wat al is uitgehaald';

  @override
  String get entryWithoutProduct =>
      'Bij deze boeking ontbreekt het product. Verwijder de boeking en voer die opnieuw in.';

  @override
  String get productMissing => 'Dit product bestaat niet op de server.';

  @override
  String get productRemovedStore =>
      'Dit product is verwijderd. Een beheerder kan het terughalen onder “Opties → Producten”, in het menu “Verwijderde producten”. Daarna kunt u het inruimen.';

  @override
  String get noPicture => 'Geen afbeelding.';

  @override
  String get noConnection => 'Geen verbinding.';

  @override
  String get notAPicture => 'Het antwoord is geen afbeelding.';

  @override
  String get forThis => 'Hiervoor';

  @override
  String get forReducing => 'Om de voorraad te verlagen';

  @override
  String imageTypeNotAllowed({required Object app}) {
    return '$app accepteert alleen JPEG, PNG en WebP.';
  }

  @override
  String get photoTooLarge => 'De foto is groter dan 10 MB.';

  @override
  String serverTooOld({
    required Object app,
    required Object version,
    required Object what,
  }) {
    return '$what heeft de server $app $version of nieuwer nodig.';
  }

  @override
  String get expiry => 'Houdbaarheid';

  @override
  String get history => 'Wijzigingen';

  @override
  String get undoTakeOut => 'Uithalen ongedaan maken?';

  @override
  String get putBack => 'Terugleggen';

  @override
  String unclearBooking({required Object message}) {
    return '$message Of het is aangekomen, is niet duidelijk. Een tweede poging telt niet dubbel.';
  }

  @override
  String get noEntries => 'Nog geen boekingen.';

  @override
  String get noMatch => 'Niets gevonden.';

  @override
  String lastEntries({required Object n}) {
    return 'Hier staan alleen de laatste $n boekingen.';
  }

  @override
  String get undo => 'Ongedaan maken';

  @override
  String get stored => 'Ingeruimd';

  @override
  String get used => 'Gebruikt';

  @override
  String get corrected => 'Gecorrigeerd';

  @override
  String get merged => 'Samengevoegd';

  @override
  String mergedWith({required Object product}) {
    return 'Samengevoegd met “$product”';
  }

  @override
  String get openedReason => 'geopend';

  @override
  String get takeOutUndone => 'Uithalen ongedaan gemaakt';

  @override
  String get missingWrittenOff => 'tekort afgeboekt bij het inruimen';

  @override
  String get takenBeforeStoring => 'al uitgehaald vóór het inruimen';

  @override
  String get settledWithNew => 'tekort verrekend met de nieuwe verpakking';

  @override
  String settledToo({required Object reason}) {
    return '$reason, tekort verrekend';
  }

  @override
  String get takenBeforeMerging => 'al uitgehaald vóór het samenvoegen';

  @override
  String get settledByMerging => 'tekort verrekend bij het samenvoegen';

  @override
  String get takenAfterwards => 'daarna al uitgehaald';

  @override
  String get settledWithPutBack =>
      'tekort verrekend met de teruggelegde verpakking';

  @override
  String bookedBy({
    required Object time,
    required Object what,
    required Object who,
  }) {
    return '$what door $who, $time';
  }

  @override
  String bestBeforeOn({required Object date}) {
    return 'Houdbaar tot $date';
  }

  @override
  String reasonIs({required Object reason}) {
    return 'Reden: $reason';
  }

  @override
  String get undone => 'Ongedaan gemaakt';

  @override
  String get today => 'Vandaag';

  @override
  String get yesterday => 'Gisteren';

  @override
  String get promptCopied =>
      'Gekopieerd. Plak de tekst nu in een AI naar keuze.';

  @override
  String get maintenance => 'Onderhoud';

  @override
  String get foodTotal => 'Al het eten';

  @override
  String get urgentDays => 'Dringend (t/m 3 dagen)';

  @override
  String get soonDays => 'Binnenkort (4 tot 7 dagen)';

  @override
  String get shoppingList => 'Boodschappenlijst';

  @override
  String tasksSoon({required Object n}) {
    return '$n in de komende 7 dagen';
  }

  @override
  String get storageLocations => 'Bewaarplekken';

  @override
  String get notLoaded => 'Niet geladen';

  @override
  String get recipeIdeas => 'Receptideeën';

  @override
  String get copyStockForAi => 'Voorraad kopiëren voor AI';

  @override
  String usedOne({required Object amount, required Object title}) {
    return '$amount $title gebruikt';
  }

  @override
  String savedForLater({required Object message}) {
    return '$message. Opgeslagen, wordt later verzonden.';
  }

  @override
  String get filterAndSort => 'Filteren en sorteren';

  @override
  String get noLocation => 'Zonder bewaarplek';

  @override
  String locations({required Object n}) {
    return '$n bewaarplekken';
  }

  @override
  String filterExpiry({required Object rule}) {
    return 'Houdbaar tot: $rule';
  }

  @override
  String filterStored({required Object rule}) {
    return 'Ingeruimd: $rule';
  }

  @override
  String get removeFilter => 'Filter opheffen';

  @override
  String get nothingStored => 'Nog niets op voorraad.';

  @override
  String get useOne => 'Gebruik 1';

  @override
  String storedOn({required Object date}) {
    return 'ingeruimd op $date';
  }

  @override
  String get stillWaiting => 'wacht nog';

  @override
  String get search => 'Zoeken';

  @override
  String get chooseProduct => 'Product kiezen';

  @override
  String get newLocation => 'Nieuwe bewaarplek';

  @override
  String get locationCreated => 'Bewaarplek aangemaakt';

  @override
  String get renameLocation => 'Naam van bewaarplek wijzigen';

  @override
  String get locationRenamed => 'Naam van bewaarplek gewijzigd';

  @override
  String removeLocationQuestion({required Object name}) {
    return 'Bewaarplek “$name” verwijderen?';
  }

  @override
  String get removeLocationHint =>
      'Producten die daar liggen, blijven bewaard.';

  @override
  String get remove => 'Verwijderen';

  @override
  String get locationRemoved => 'Bewaarplek verwijderd';

  @override
  String get add => 'Toevoegen';

  @override
  String get noLocations => 'Nog geen bewaarplekken.';

  @override
  String renameItem({required Object name}) {
    return 'Naam van $name wijzigen';
  }

  @override
  String removeItem({required Object name}) {
    return '$name verwijderen';
  }

  @override
  String unexpectedError({required Object error}) {
    return 'Onverwachte fout: $error';
  }

  @override
  String get logInAnyway => 'Toch inloggen';

  @override
  String get changeAddress => 'Adres wijzigen';

  @override
  String get unknownUser => 'onbekend';

  @override
  String get offlineOnlyOldAddress =>
      'U bent op dit adres niet ingelogd. Zonder verbinding kunt u alleen verder met het vorige adres.';

  @override
  String version({required Object version}) {
    return 'Versie $version';
  }

  @override
  String get stillLoggedIn =>
      'U bent nog ingelogd. Zodra de server bereikbaar is, kunt u hier verder. Inruimen en uithalen kan ook zonder verbinding.';

  @override
  String get reconnect => 'Opnieuw verbinden';

  @override
  String get continueOffline => 'Verder zonder verbinding';

  @override
  String get logInAsOther => 'Inloggen als andere gebruiker';

  @override
  String get username => 'Gebruikersnaam';

  @override
  String get enterUsername => 'Voer een gebruikersnaam in';

  @override
  String get password => 'Wachtwoord';

  @override
  String get hidePassword => 'Wachtwoord verbergen';

  @override
  String get showPassword => 'Wachtwoord tonen';

  @override
  String get enterPassword => 'Voer een wachtwoord in';

  @override
  String get logIn => 'Inloggen';

  @override
  String get enterName => 'Voer een naam in';

  @override
  String upTo({required Object max, required Object min}) {
    return '$min tot $max';
  }

  @override
  String get chooseDate => 'Kies een datum';

  @override
  String get nextDueDate => 'Volgende datum';

  @override
  String get lastDoneOn => 'Laatst gedaan op';

  @override
  String removedMeanwhile({required Object name}) {
    return '“$name” is intussen verwijderd.';
  }

  @override
  String created({required Object name}) {
    return '“$name” aangemaakt.';
  }

  @override
  String savedItem({required Object name}) {
    return '“$name” opgeslagen.';
  }

  @override
  String unclearSave({required Object message}) {
    return '$message\nOf het is aangekomen, is niet duidelijk. U kunt nog een keer opslaan.';
  }

  @override
  String get newTask => 'Nieuwe taak';

  @override
  String get editTask => 'Taak bewerken';

  @override
  String get name => 'Naam';

  @override
  String get taskExample => 'bijv. waterfilter vervangen';

  @override
  String get noteOptional => 'Opmerking (optioneel)';

  @override
  String get repeat => 'Herhalen';

  @override
  String get repeatHint => 'Na “Klaar” volgt de volgende datum vanzelf.';

  @override
  String get onceHint => 'Eenmalige taak, na “Klaar” is die afgerond.';

  @override
  String get lastDoneHint => 'Optioneel, alleen om de datum te berekenen';

  @override
  String get removeDate => 'Datum wissen';

  @override
  String get noDueDate => 'Geen, de taak is klaar';

  @override
  String get pleaseChoose => 'Maak een keuze';

  @override
  String get calculateDueDate => 'Datum berekenen op basis van het interval';

  @override
  String get create => 'Aanmaken';

  @override
  String get save => 'Opslaan';

  @override
  String get every => 'Elke';

  @override
  String get done => 'Klaar';

  @override
  String get due => 'Aan de beurt';

  @override
  String get dueSoon => 'Binnenkort';

  @override
  String get dueLater => 'Later';

  @override
  String get noTasks => 'Nog geen taken.';

  @override
  String tasksHint({required Object app}) {
    return 'Hier staat wat regelmatig moet gebeuren, bijvoorbeeld “waterfilter vervangen, elke 4 weken”. Na “Klaar” berekent $app de volgende datum.';
  }

  @override
  String get tasksAdminsOnly => 'Alleen beheerders kunnen taken aanmaken.';

  @override
  String get neverDone => 'nog nooit';

  @override
  String get whenDone => 'Wanneer is het gedaan?';

  @override
  String takeBackQuestion({required Object date}) {
    return 'Invoer van $date ongedaan maken?';
  }

  @override
  String get takeBackHint =>
      'Daarna geldt weer de vorige datum. Is de datum sindsdien met de hand gewijzigd, dan blijft die zo.';

  @override
  String get takeBack => 'Invoer ongedaan maken';

  @override
  String removeTaskQuestion({required Object name}) {
    return 'Taak “$name” verwijderen?';
  }

  @override
  String get removeTaskHint =>
      'De taak staat dan niet meer onder “Onderhoud”. De geschiedenis blijft op de server bewaard.';

  @override
  String removed({required Object name}) {
    return '“$name” verwijderd.';
  }

  @override
  String isBack({required Object name}) {
    return '“$name” is er weer.';
  }

  @override
  String stillRemoved({required Object message, required Object name}) {
    return '“$name” is nog verwijderd. $message';
  }

  @override
  String get task => 'Taak';

  @override
  String get taskGone => 'Deze taak bestaat niet meer.';

  @override
  String get doneState => 'klaar';

  @override
  String get note => 'Opmerking';

  @override
  String get once => 'eenmalig';

  @override
  String get lastDone => 'Laatst gedaan';

  @override
  String get doneOtherDay => 'Op een andere dag gedaan';

  @override
  String get edit => 'Bewerken';

  @override
  String get entries => 'Geschiedenis';

  @override
  String get notOffline => 'Niet te zien zonder verbinding.';

  @override
  String get noEntry => 'Nog geen invoer.';

  @override
  String lastTaskEntries({required Object n}) {
    return 'Hier staan alleen de laatste $n regels.';
  }

  @override
  String recordedAt({required Object time}) {
    return 'Ingevoerd: $time';
  }

  @override
  String dueSinceDays({required Object n}) {
    return 'al $n dagen aan de beurt';
  }

  @override
  String get dueSinceYesterday => 'sinds gisteren aan de beurt';

  @override
  String get dueToday => 'vandaag aan de beurt';

  @override
  String get tomorrow => 'morgen';

  @override
  String inDays({required Object n}) {
    return 'over $n dagen';
  }

  @override
  String get doneToday => 'Vandaag gedaan';

  @override
  String get tryOnlineAgain =>
      'Probeer het met verbinding opnieuw, het telt niet dubbel.';

  @override
  String get unclearTask =>
      'Of het is aangekomen, is niet duidelijk. Een tweede poging telt niet dubbel.';

  @override
  String get merge => 'Samenvoegen';

  @override
  String mergeWhich({required Object product}) {
    return 'Welk product hoort bij “$product” en moet daarmee worden samengevoegd?';
  }

  @override
  String get mergeAfterwards => 'Pas daarna kunt u het samenvoegen.';

  @override
  String get unclearMerge =>
      'Of het is gelukt, is niet duidelijk. Een tweede poging telt niets dubbel.';

  @override
  String get mergeQuestion => 'Hier één product van maken?';

  @override
  String get cannotUndo => 'Dit kan niet ongedaan worden gemaakt.';

  @override
  String get stays => 'Blijft';

  @override
  String get goes => 'Verdwijnt';

  @override
  String differentUnits({
    required Object source,
    required Object sourceUnit,
    required Object target,
    required Object targetUnit,
  }) {
    return 'Let op, verschillende eenheden: “$source” telt in $sourceUnit, “$target” in $targetUnit. De getallen worden toch gewoon opgeteld.';
  }

  @override
  String get mergeRest => 'De geschiedenis en de barcodes gaan ook mee.';

  @override
  String get cancel => 'Annuleren';

  @override
  String get leaveIt => 'Annuleren';

  @override
  String mergeSize({required Object amount, required Object barcode}) {
    return 'De barcode $barcode staat daar met $amount per verpakking. Klopt dat niet, tik dan het juiste getal aan.';
  }

  @override
  String remembersForBarcode({required Object app}) {
    return '$app onthoudt het getal voor deze barcode.';
  }

  @override
  String barcodeSizeAfter({required Object barcode, required Object size}) {
    return 'Barcode $barcode: daarna $size';
  }

  @override
  String get change => 'Wijzigen';

  @override
  String get mergeStockSame => 'De voorraad verandert niet.';

  @override
  String get ocrLab => 'OCR-testlab';

  @override
  String get holdDateInFrame => 'Houd de houdbaarheidsdatum in het kader';

  @override
  String get confirmedDate => 'Bevestigde datum';

  @override
  String get readText => 'Gelezen tekst';

  @override
  String get discardEntryQuestion => 'Boeking verwijderen?';

  @override
  String discardEntry({required Object entry}) {
    return '“$entry” wordt niet meer verzonden.';
  }

  @override
  String get discardTaken =>
      'Op de server is het al uitgehaald. Het wordt dan niet teruggelegd met de nieuwe houdbaarheid.';

  @override
  String get discardMaybeSent =>
      'Heeft de server de boeking toch al ontvangen, dan blijft die daar staan.';

  @override
  String get keep => 'Behouden';

  @override
  String get discard => 'Verwijderen';

  @override
  String openedTitle({required Object title}) {
    return '$title geopend';
  }

  @override
  String markedTitle({required Object title}) {
    return '$title afgevinkt';
  }

  @override
  String unmarkedTitle({required Object title}) {
    return '$title weer open';
  }

  @override
  String get noDate => 'zonder houdbaarheid';

  @override
  String bestBefore({required Object date}) {
    return 'houdbaar tot $date';
  }

  @override
  String alreadyTaken({required num n}) {
    return 'waarvan $n al uitgehaald';
  }

  @override
  String get withOwnPhoto => 'met eigen foto';

  @override
  String get withPublicPicture => 'met afbeelding van Open Food Facts';

  @override
  String bookedAt({required Object time}) {
    return 'ingevoerd: $time';
  }

  @override
  String get waitingEntries => 'Wachtende boekingen';

  @override
  String get allSent => 'Alles is verzonden, er wacht niets meer.';

  @override
  String waitingForAddress({required Object server}) {
    return 'Wacht op het adres $server. Verzenden gebeurt pas als dat weer is ingesteld.';
  }

  @override
  String get sending => 'Synchroniseren…';

  @override
  String get sendNow => 'Nu verzenden';

  @override
  String refused({required Object error}) {
    return 'Geweigerd: $error';
  }

  @override
  String willRetry({required Object error}) {
    return 'Wordt opnieuw geprobeerd: $error';
  }

  @override
  String get waitsForRefused => 'Wacht op de geweigerde boeking ervoor';

  @override
  String get takenNotPutBack => 'Uitgehaald, nog niet teruggelegd';

  @override
  String get sendAgain => 'Opnieuw verzenden';

  @override
  String get products => 'Producten';

  @override
  String get removedProducts => 'Verwijderde producten';

  @override
  String get noProducts => 'Nog geen producten.';

  @override
  String tooMuchListed({required Object amount}) {
    return 'Onder “Voorraad” staat $amount te veel. Corrigeer dit.';
  }

  @override
  String locationsNotLoaded({required Object message}) {
    return 'Bewaarplekken niet geladen: $message';
  }

  @override
  String get stockWrongUntilThen => 'Tot die tijd klopt de voorraad hier niet.';

  @override
  String correctedChanged({required Object amount}) {
    return 'Voorraad gecorrigeerd. Intussen is er nog iets geboekt, nu is het $amount.';
  }

  @override
  String correctedPackages({required Object amount}) {
    return 'De ontbrekende verpakkingen zijn verwijderd. Er blijft $amount over.';
  }

  @override
  String correctedTo({required Object amount, required Object before}) {
    return 'Voorraad gecorrigeerd: van $before naar $amount.';
  }

  @override
  String stockNotUpdated({required Object error}) {
    return 'Voorraad niet bijgewerkt: $error';
  }

  @override
  String removeQuestion({required Object name}) {
    return '“$name” verwijderen?';
  }

  @override
  String removeStillStored({required Object amount, required num n}) {
    return 'Let op, nog op voorraad: $amount. Dit blijft onder “Voorraad” staan tot het op is.';
  }

  @override
  String get removeProductHint =>
      'Het product verdwijnt uit de productlijst. U vindt het terug in het menu rechtsboven in die lijst, onder “Verwijderde producten”, en kunt het daar terughalen.';

  @override
  String get productsAdminsOnly =>
      'Alleen beheerders mogen producten wijzigen.';

  @override
  String get barcodeUnknownThere => 'Open Food Facts kent deze barcode niet.';

  @override
  String get brand => 'Merk';

  @override
  String get category => 'Categorie';

  @override
  String get piecesPerPackage => 'Stuks per verpakking';

  @override
  String get dataUpToDate =>
      'De gegevens komen al overeen met Open Food Facts.';

  @override
  String get acceptedNotSaved =>
      'Overgenomen. Tik nog op “Opslaan” om de wijzigingen te bewaren.';

  @override
  String get packageSizeHint =>
      'Dit aantal wordt voorgesteld bij het inruimen, bijv. 10 bij eieren.';

  @override
  String get editProduct => 'Product bewerken';

  @override
  String get removeProduct => 'Product verwijderen';

  @override
  String currentStock({required Object stock}) {
    return 'Nu $stock';
  }

  @override
  String get correct => 'Corrigeren';

  @override
  String get nameHint => 'Zonder het merk. Dat staat overal voor de naam.';

  @override
  String get barcode => 'Barcode';

  @override
  String get updateData => 'Gegevens bijwerken';

  @override
  String get saveBarcodeFirst =>
      'De barcode is gewijzigd. Sla eerst op en werk daarna bij.';

  @override
  String get usualLocation => 'Vaste bewaarplek';

  @override
  String get usualLocationHint => 'Wordt voorgesteld bij het inruimen';

  @override
  String get none => 'Geen';

  @override
  String get mainBarcode => 'Hoofdbarcode';

  @override
  String get minimumStock => 'Minimum­voorraad';

  @override
  String get minimumOff =>
      'Uit: het product komt nooit op de boodschappenlijst.';

  @override
  String minimumOn({required Object n}) {
    return 'Zijn er minder dan $n, dan komt het op de boodschappenlijst.';
  }

  @override
  String get idealStock => 'Ideale voorraad';

  @override
  String idealHint({required Object n}) {
    return 'Bijkopen tot er weer $n zijn.';
  }

  @override
  String get publicData => 'Gegevens van Open Food Facts';

  @override
  String get beforeEmpty => 'Tot nu toe leeg';

  @override
  String before({required Object old}) {
    return 'Tot nu toe: $old';
  }

  @override
  String get accept => 'Overnemen';

  @override
  String get barcodeTooShort => 'De barcode is te kort.';

  @override
  String get addBarcode => 'Barcode toevoegen';

  @override
  String get holdBarcode => 'Richt de camera op de barcode';

  @override
  String get orByHand => 'Of voer de barcode met de hand in';

  @override
  String severalWhich({required Object n}) {
    return '$n barcodes in beeld. Welke hoort erbij?';
  }

  @override
  String get scanAgain => 'Opnieuw scannen';

  @override
  String get recipeSuggestions => 'Receptsuggesties';

  @override
  String get recipeNeedsHint =>
      'Wat u hier kiest, staat in de tekst die u op “Start” onder “Receptideeën” kopieert.';

  @override
  String get diet => 'Voeding';

  @override
  String get allergies => 'Allergieën, niet gebruiken';

  @override
  String get anythingElse => 'Ontbreekt er iets?';

  @override
  String get addYourself => 'Zelf invullen';

  @override
  String get otherNeedsExample => 'bijv. geen koriander, weinig suiker';

  @override
  String get aiWarning =>
      'Een AI kan zich vergissen. Controleer bij een allergie altijd de ingrediëntenlijst op de verpakking.';

  @override
  String isBackShort({required Object name}) {
    return '$name is er weer';
  }

  @override
  String get noRemovedProducts => 'Geen verwijderde producten.';

  @override
  String get restore => 'Terughalen';

  @override
  String sentMeanwhile({required Object what}) {
    return '$what. Intussen verzonden.';
  }

  @override
  String get allWaitingSent => 'Alle wachtende boekingen zijn verzonden.';

  @override
  String confirmedStock({required Object n, required Object what}) {
    return '$what, nu $n op voorraad';
  }

  @override
  String get unknownProduct => 'Onbekend product';

  @override
  String get nameNotAvailable => 'Naam niet beschikbaar';

  @override
  String get eanTooShort => 'De EAN is te kort.';

  @override
  String get linkToProduct => 'Hoort bij een bestaand product';

  @override
  String get cameraNoImage =>
      'De camera heeft geen foto geleverd. Probeer het opnieuw.';

  @override
  String photoNotRead({required Object error}) {
    return 'De foto kon niet worden gelezen: $error';
  }

  @override
  String photoFailed({required Object error}) {
    return 'De foto is niet gelukt: $error';
  }

  @override
  String get bestBeforeDate => 'Houdbaarheidsdatum';

  @override
  String get missingRestore => 'het product terughalen';

  @override
  String get missingName => 'productnaam';

  @override
  String get missingDate => 'houdbaarheidsdatum';

  @override
  String get missingSize => 'stuks per verpakking';

  @override
  String get missingLocations => 'bewaarplekken van de server';

  @override
  String get missingLocation => 'bewaarplek';

  @override
  String inputKept({required Object message}) {
    return '$message Uw invoer staat er nog.';
  }

  @override
  String get locationGone =>
      'De gekozen bewaarplek bestaat niet meer. Controleer dit en ruim opnieuw in.';

  @override
  String storedDone({required Object n, required Object title}) {
    return '$n × $title ingeruimd';
  }

  @override
  String takenOutDone({required Object n, required Object title}) {
    return '$n × $title uitgehaald';
  }

  @override
  String openedDone({required Object date, required Object title}) {
    return '$title geopend, houdbaar tot $date';
  }

  @override
  String get toStart => 'Naar de startpagina';

  @override
  String get startOver => 'Opnieuw';

  @override
  String get store => 'Inruimen';

  @override
  String get takeOut => 'Uithalen';

  @override
  String removedFromList({required Object name}) {
    return '“$name” is uit de productlijst verwijderd.';
  }

  @override
  String get removedCannotStore =>
      'Inruimen kan pas als een beheerder het heeft teruggehaald.';

  @override
  String get removedCanTakeOut => 'Wat er nog is, kunt u uithalen.';

  @override
  String severalBarcodes({required Object n}) {
    return '$n barcodes in beeld';
  }

  @override
  String get whichItem => 'Welk artikel bedoelt u?';

  @override
  String get searchingName => 'Naam wordt gezocht…';

  @override
  String get holdDate => 'Houd de houdbaarheidsdatum midden in het kader';

  @override
  String get dateNearEdge => 'Houd de datum meer in het midden';

  @override
  String get dateSideways => 'Draai de verpakking of de telefoon';

  @override
  String get dateHoldStill => 'Stilhouden';

  @override
  String get noDateYet =>
      'Nog geen datum herkend. Doe het licht aan, verander de afstand of kies de datum met de hand.';

  @override
  String get takeDatePhoto => 'Lezen van foto';

  @override
  String get byHand => 'Met de hand';

  @override
  String get phoneCamera => 'Camera-app';

  @override
  String get withoutDate => 'Zonder houdbaarheid';

  @override
  String get foundDate => 'Herkende datum';

  @override
  String get monthOnly =>
      'Alleen maand en jaar zijn gelezen, daarom geldt de laatste dag. Staat er ook een dag op de verpakking? Maak dan een nieuwe foto.';

  @override
  String yearAdded({required Object year}) {
    return 'Er is geen jaar gelezen, daarom is $year toegevoegd. Staat er een jaar op de verpakking? Maak dan een nieuwe foto.';
  }

  @override
  String get maybeMade =>
      'Is dit misschien de productiedatum? Maak dan een foto van de houdbaarheidsdatum.';

  @override
  String get noDateFound => 'Geen datum herkend.';

  @override
  String get retake => 'Nieuwe foto';

  @override
  String get eanByHand => 'EAN met de hand invoeren';

  @override
  String get searchEan => 'EAN zoeken';

  @override
  String get searchAgain => 'Product opnieuw zoeken';

  @override
  String get product => 'Product';

  @override
  String get productSuggested =>
      'Nieuw. Voorstel van Open Food Facts, controleer het';

  @override
  String get productNew => 'Nieuw product, voer een naam in';

  @override
  String get productOffline =>
      'Voer merk en naam in. Kent de server de barcode al, dan geldt het bestaande product.';

  @override
  String get productOfflineCheck =>
      'Controleer dit. Kent de server de barcode al, dan geldt het bestaande product.';

  @override
  String get publicSearching =>
      'Geen verbinding met de server. De app zoekt bij Open Food Facts…';

  @override
  String get publicFound =>
      'Geen verbinding met de server. Het voorstel komt rechtstreeks van Open Food Facts.';

  @override
  String get publicUnknown =>
      'Geen verbinding met de server. Open Food Facts kent deze barcode niet.';

  @override
  String get publicUnreachable =>
      'De server en Open Food Facts zijn allebei niet bereikbaar. Controleer wifi, VPN of mobiele data.';

  @override
  String get retakeDate => 'Houdbaarheid opnieuw scannen';

  @override
  String get storageLocation => 'Bewaarplek';

  @override
  String get noneAvailable => 'Geen beschikbaar';

  @override
  String get reloadLocations => 'Bewaarplekken opnieuw laden';

  @override
  String get addLocation => 'Bewaarplek toevoegen';

  @override
  String get productPicture => 'Productafbeelding';

  @override
  String get ownPhoto => 'Eigen foto';

  @override
  String get publicPicture => 'Afbeelding van Open Food Facts';

  @override
  String get takePhoto => 'Foto maken';

  @override
  String get noPictureChoice => 'Geen afbeelding';

  @override
  String get offlineTakeOutOnly =>
      'Zonder verbinding kunt u alleen artikelen uithalen die op de telefoon bekend zijn.';

  @override
  String get notInStock => 'Dit product is nu niet op voorraad.';

  @override
  String get nextProduct => 'Volgend product';

  @override
  String get takeFirst => 'Eerst uithalen';

  @override
  String get takeFromThis => 'Uit deze verpakking halen';

  @override
  String get chooseOtherPackage => 'Andere verpakking kiezen';

  @override
  String get packageLess => '− verpakking';

  @override
  String get packageMore => '+ verpakking';

  @override
  String piecesPerPackageIs({required Object n}) {
    return 'Stuks per verpakking: $n';
  }

  @override
  String rememberedSize({required Object size}) {
    return 'Tot nu toe onthouden: $size.';
  }

  @override
  String sizeInName({required Object amount}) {
    return 'In de naam staat $amount. Is dat de inhoud van één verpakking?';
  }

  @override
  String acceptNumber({required Object n}) {
    return '$n overnemen';
  }

  @override
  String get quantity => 'Aantal';

  @override
  String stillMissing({required Object what}) {
    return 'Er ontbreekt nog: $what';
  }

  @override
  String storePieces({required Object amount}) {
    return '$amount inruimen';
  }

  @override
  String get opened => 'Geopend';

  @override
  String get addressSaved => 'Adres opgeslagen';

  @override
  String get loggedIn => 'Ingelogd';

  @override
  String loggedInAs({required Object name}) {
    return 'Ingelogd als $name';
  }

  @override
  String get userNotLoaded => 'Gebruiker niet geladen';

  @override
  String get historyHint => 'Wie wat wanneer heeft geboekt';

  @override
  String get users => 'Gebruikers';

  @override
  String get usersHint => 'Aanmaken, blokkeren, wachtwoord en rechten';

  @override
  String get settings => 'Instellingen';

  @override
  String get productsHint => 'Alles wat ooit is gescand, ook zonder voorraad';

  @override
  String get recipeNeedsEmpty => 'Voeding en allergieën invullen';

  @override
  String get maintenanceTasks => 'Onderhoudstaken';

  @override
  String get maintenanceHint =>
      'Bijvoorbeeld filters vervangen. Wat aan de beurt is, staat op “Start”.';

  @override
  String get server => 'Server';

  @override
  String get saveAddress => 'Adres opslaan';

  @override
  String get appearance => 'Weergave';

  @override
  String get themeSystem => 'Systeem';

  @override
  String get themeLight => 'Licht';

  @override
  String get themeDark => 'Donker';

  @override
  String get showOcr => 'Ruwe OCR-tekst tonen';

  @override
  String get showOcrHint =>
      'Toont wat er bij het scannen van de houdbaarheidsdatum wordt gelezen.';

  @override
  String get ocrLabHint =>
      'Het lezen van houdbaarheidsdatums uitproberen zonder iets te boeken.';

  @override
  String get logOutHint => 'U keert terug naar de inlogpagina.';

  @override
  String get logOutQuestion => 'Uitloggen?';

  @override
  String get logOut => 'Uitloggen';

  @override
  String get shoppingEmpty =>
      'Niets te kopen. Producten verschijnen hier zodra ze onder hun minimumvoorraad komen. De minimumvoorraad stelt u in onder “Opties → Producten”.';

  @override
  String get roleAdmin => 'Beheerder';

  @override
  String get roleUser => 'Gebruiker';

  @override
  String userCanLogIn({required Object name}) {
    return '$name kan nu inloggen';
  }

  @override
  String get thisIsYou =>
      'Dit bent u. Alleen een andere beheerder kan u blokkeren of uw rechten wijzigen.';

  @override
  String get newPassword => 'Nieuw wachtwoord';

  @override
  String get newPasswordLogsOut => 'Beëindigt de aanmelding op alle apparaten';

  @override
  String get newPasswordNextLogin => 'Geldt vanaf de volgende keer inloggen';

  @override
  String get revokeAdmin => 'Beheerdersrechten intrekken';

  @override
  String get revokeAdminHint => 'Kan nog steeds inruimen en gebruiken';

  @override
  String get makeAdmin => 'Beheerder maken';

  @override
  String get makeAdminHint => 'Mag dan ook gebruikers en producten beheren';

  @override
  String get block => 'Blokkeren';

  @override
  String get blockHint => 'Kan meteen niet meer inloggen';

  @override
  String get unblock => 'Deblokkeren';

  @override
  String get unblockHint => 'Kan weer inloggen';

  @override
  String get ownPasswordSaved =>
      'Nieuw wachtwoord opgeslagen. Log daarmee opnieuw in.';

  @override
  String passwordSaved({required Object name}) {
    return 'Nieuw wachtwoord voor $name opgeslagen';
  }

  @override
  String makeAdminQuestion({required Object name}) {
    return '$name beheerder maken?';
  }

  @override
  String get makeAdminWarning =>
      'Beheerders mogen alles, ook andere gebruikers blokkeren en hun wachtwoord wijzigen.';

  @override
  String get giveRights => 'Rechten geven';

  @override
  String blockQuestion({required Object name}) {
    return '$name blokkeren?';
  }

  @override
  String get blockWarning =>
      'De aanmelding eindigt op alle apparaten. Wat is geboekt, blijft bewaard, en deblokkeren kan altijd.';

  @override
  String get newUser => 'Nieuwe gebruiker';

  @override
  String userYou({required Object name}) {
    return '$name (u)';
  }

  @override
  String get saveAnyway => 'Toch opslaan';

  @override
  String unclearPassword({required Object message}) {
    return '$message\nOf het nieuwe wachtwoord al geldt, is niet duidelijk.';
  }

  @override
  String newPasswordFor({required Object name}) {
    return 'Nieuw wachtwoord voor $name';
  }

  @override
  String get ownPasswordHint =>
      'Daarna moet u opnieuw inloggen met het nieuwe wachtwoord, ook op deze telefoon. Wachtende boekingen blijven bewaard.';

  @override
  String passwordHint({required Object name}) {
    return 'Daarna moet $name op alle apparaten opnieuw inloggen.';
  }

  @override
  String get usernameRules =>
      'Minstens 3 tekens: letters zonder accenten, cijfers, punt, _ en -';

  @override
  String atLeast({required Object n}) {
    return 'Minstens $n tekens';
  }

  @override
  String atLeastSoFar({required Object count, required Object n}) {
    return 'Minstens $n tekens, nu $count';
  }

  @override
  String atMost({required Object n}) {
    return 'Hoogstens $n tekens';
  }

  @override
  String get adminHint => 'Mag ook gebruikers en producten beheren';

  @override
  String barcodeAt({required Object barcode, required Object position}) {
    return 'Barcode $position, $barcode';
  }

  @override
  String get cameraDenied =>
      'Zonder toegang tot de camera kunt u alleen met de hand invoeren.';

  @override
  String get openSettings => 'Instellingen openen';

  @override
  String get restartCamera => 'Camera opnieuw starten';

  @override
  String get tapBarcode => 'Tik een barcode aan of houd die in het midden';

  @override
  String get tapOrHold => 'Even stilhouden of een andere aantikken';

  @override
  String get zoom => 'Zoom';

  @override
  String get lightOff => 'Licht uit';

  @override
  String get lightOn => 'Licht aan';

  @override
  String get stockReloaded =>
      'De voorraad is opnieuw geladen. Controleer uw invoer nog eens.';

  @override
  String get unclearCorrection =>
      'Of de correctie is aangekomen, is niet duidelijk. “Opnieuw proberen” telt die niet dubbel.';

  @override
  String stockChange({
    required Object after,
    required Object before,
    required Object n,
  }) {
    return 'Van $before naar $after, dus $n';
  }

  @override
  String get correctStock => 'Voorraad corrigeren';

  @override
  String howMuchReally({required Object name}) {
    return 'Hoeveel $name is er echt?';
  }

  @override
  String sameButListed({required Object app, required Object listed}) {
    return 'Dit staat al zo in $app, maar onder “Voorraad” staat nog $listed.';
  }

  @override
  String sameStock({required Object app}) {
    return 'Dit staat al zo in $app.';
  }

  @override
  String get reason => 'Reden';

  @override
  String get tryAgain => 'Opnieuw proberen';

  @override
  String get whichMissingOne => 'Welke ontbreekt?';

  @override
  String whichMissing({required Object n}) {
    return 'Welke $n ontbreken?';
  }

  @override
  String chosenOf({required Object all, required Object n}) {
    return 'Gekozen: $n van $all';
  }

  @override
  String get discardChanges => 'Wijzigingen weggooien?';

  @override
  String get keepEditing => 'Verder bewerken';

  @override
  String get notProtected => 'Verbinding is niet beveiligd';

  @override
  String notProtectedText({required Object address}) {
    return '$address ligt niet in uw thuisnetwerk. Gebruikersnaam en wachtwoord gaan onversleuteld over internet, anderen kunnen ze meelezen.\n\nAls de server https ondersteunt, voer dan het adres in met “https://” ervoor.';
  }

  @override
  String get whichPackage => 'Uit welke verpakking?';

  @override
  String get firstToExpire => 'Die als eerste verloopt';

  @override
  String get standard => 'Standaard';

  @override
  String get waitingForServer => 'wacht nog op de server';

  @override
  String remembersForProduct({required Object app}) {
    return '$app onthoudt het getal voor dit product.';
  }

  @override
  String get howManyInPackage => 'Hoeveel stuks zitten er in één verpakking?';

  @override
  String get otherNumber => 'Ander getal';

  @override
  String get ok => 'OK';

  @override
  String get alreadyTakenQuestion => 'Al iets uitgehaald?';

  @override
  String get yesNothingLeft => 'Ja, er is niets meer';

  @override
  String get productOpened => 'Product geopend';

  @override
  String get howLongOpened =>
      'Hoeveel dagen is het product na openen houdbaar?';

  @override
  String get cannotKeepLonger =>
      'Door openen wordt een product niet langer houdbaar.';

  @override
  String newDate({required Object date}) {
    return 'Nieuw houdbaar tot: $date';
  }

  @override
  String get less => 'Minder';

  @override
  String get enterNumber => 'Getal invoeren';

  @override
  String get more => 'Meer';

  @override
  String sizeFromPublic({required Object amount}) {
    return '$amount, volgens Open Food Facts';
  }

  @override
  String get otherSize => 'Anders';

  @override
  String sizeSuggested({required Object n}) {
    return 'Volgens Open Food Facts zijn het er $n. Tik het juiste getal aan.';
  }

  @override
  String barcodeAlreadyHere({required Object barcode}) {
    return 'Dit product heeft de barcode $barcode al.';
  }

  @override
  String addBarcodeHint({required Object barcode}) {
    return 'De barcode $barcode hoort dan bij dit product.';
  }

  @override
  String barcodeAdded({required Object barcode, required Object size}) {
    return 'Barcode $barcode toegevoegd, $size.';
  }

  @override
  String sameProduct({required Object message}) {
    return '$message. Is dit hetzelfde product?';
  }

  @override
  String mergedHere({required Object amount, required Object product}) {
    return '“$product” hoort nu bij dit product. Op voorraad: $amount.';
  }

  @override
  String remembersForOneBarcode({
    required Object app,
    required Object barcode,
  }) {
    return '$app onthoudt het getal voor de barcode $barcode.';
  }

  @override
  String get removeBarcodeQuestion => 'Barcode verwijderen?';

  @override
  String removeBarcodeHint({required Object barcode}) {
    return 'Bij de volgende scan is $barcode weer onbekend. De voorraad verandert niet.';
  }

  @override
  String barcodeRemoved({required Object barcode}) {
    return 'Barcode $barcode verwijderd.';
  }

  @override
  String get noBarcodeYet => 'Nog geen';

  @override
  String get barcodes => 'Barcodes';

  @override
  String get furtherBarcodes => 'Extra';

  @override
  String get noBarcode => 'Dit product heeft geen barcode.';

  @override
  String get mergeWithOther => 'Samenvoegen met ander product';

  @override
  String changeBarcode({required Object barcode}) {
    return 'Barcode $barcode wijzigen';
  }

  @override
  String get changeSize => 'Aantal per verpakking wijzigen';

  @override
  String cameraNotOpening({required Object error}) {
    return 'De camera kan niet worden geopend: $error';
  }

  @override
  String photoNotReadable({required Object error}) {
    return 'De foto is niet leesbaar: $error';
  }

  @override
  String get searchingPicture => 'De server zoekt bij Open Food Facts…';

  @override
  String get noPublicPicture =>
      'Open Food Facts heeft geen afbeelding van dit product.';

  @override
  String get fetchingPicture =>
      'De server haalt de afbeelding op. Dat duurt tot 20 seconden.';

  @override
  String get pictureAccepted => 'Afbeelding overgenomen.';

  @override
  String get takeThisPicture => 'Deze afbeelding gebruiken?';

  @override
  String get pictureReplaced => 'De huidige afbeelding gaat dan verloren.';

  @override
  String get replace => 'Vervangen';

  @override
  String get cameraOpening => 'De camera wordt geopend…';

  @override
  String get photoUploading => 'De foto wordt geüpload…';

  @override
  String get photoSaved => 'Foto opgeslagen.';

  @override
  String get removePictureQuestion => 'Afbeelding verwijderen?';

  @override
  String get removePictureHint =>
      'De afbeelding wordt van de server verwijderd.';

  @override
  String get pictureRemoving => 'De afbeelding wordt verwijderd…';

  @override
  String get pictureRemoved => 'Afbeelding verwijderd.';

  @override
  String get uploadAgain => 'Foto opnieuw uploaden';

  @override
  String get removePicture => 'Afbeelding verwijderen';

  @override
  String get cropPicture => 'Afbeelding bijsnijden';

  @override
  String get crop => 'Bijsnijden';

  @override
  String get cropHint =>
      'Sleep de hoeken of randen tot alleen het product te zien is.';

  @override
  String get wholePicture => 'Hele afbeelding';

  @override
  String get cropFailed => 'De afbeelding kan niet worden bijgesneden.';

  @override
  String get fetchPicture => 'Afbeelding ophalen bij Open Food Facts';

  @override
  String get pictureLoading => 'Afbeelding wordt geladen…';

  @override
  String get pictureNotShown =>
      'De afbeelding kan nu niet worden getoond. U kunt die toch gebruiken, de server haalt die zelf op.';

  @override
  String get loadAgain => 'Opnieuw laden';

  @override
  String address({required Object app}) {
    return 'Adres van $app';
  }

  @override
  String get checking => 'Controleren…';

  @override
  String get checkConnection => 'Verbinding controleren';

  @override
  String get expiryDate => 'Houdbaarheidsdatum';

  @override
  String get sortBy => 'Sorteren op';

  @override
  String get reset => 'Herstellen';

  @override
  String get choosePeriod => 'Periode kiezen';

  @override
  String notCurrent({required Object error}) {
    return 'Niet actueel: $error';
  }

  @override
  String expiredDays({required Object n}) {
    return '$n dagen over de datum';
  }

  @override
  String get expiredYesterday => 'gisteren verlopen';

  @override
  String get expiresToday => 'verloopt vandaag';

  @override
  String get openWaiting =>
      'Tik op de startpagina op de wachtende boekingen om dit op te lossen.';

  @override
  String refusedCount({required num n}) {
    return '$n geweigerd, bekijk dit';
  }

  @override
  String get tapToView => 'Tik om te bekijken';

  @override
  String get sendingFailed =>
      'Er ging iets mis bij het verzenden. Het wordt opnieuw geprobeerd.';

  @override
  String offlineAsOf({required Object time}) {
    return 'Geen verbinding. Stand van $time.';
  }

  @override
  String get discardPictures => 'Afbeeldingen verwijderen?';

  @override
  String get discardPicturesHint =>
      'Alles blijft op voorraad, alleen de afbeeldingen worden niet meer verzonden.';

  @override
  String get continueWithoutPicture => 'Verder zonder afbeelding';

  @override
  String get sendPictureAgain => 'Afbeelding opnieuw verzenden';

  @override
  String picturesForAddress({required Object server}) {
    return 'Productafbeeldingen wachten op het adres $server. Ze worden pas verzonden als dat weer is ingesteld.';
  }

  @override
  String get discardPicturesButton => 'Afbeeldingen verwijderen';
}
