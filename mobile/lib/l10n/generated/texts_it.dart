// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'texts.dart';

// ignore_for_file: type=lint

/// The translations for Italian (`it`).
class TextsIt extends Texts {
  TextsIt([String locale = 'it']) : super(locale);

  @override
  String get languageName => 'Italiano';

  @override
  String get languageFlag => '🇮🇹';

  @override
  String get language => 'Lingua';

  @override
  String get languageOfPhone => 'Come il telefono';

  @override
  String date({
    required Object d,
    required Object dd,
    required String m,
    required Object mm,
    required Object yyyy,
  }) {
    return '$dd/$mm/$yyyy';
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
      other: '$n pezzi',
      one: '$n pezzo',
    );
    return '$_temp0';
  }

  @override
  String get piecesUnit => 'pezzi';

  @override
  String amountOf({required Object amount, required Object part}) {
    return '$part su $amount';
  }

  @override
  String inStockAmount({required Object amount}) {
    return '$amount tra le scorte';
  }

  @override
  String packages({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n confezioni',
      one: '$n confezione',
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
    return '$packages e $rest = $total';
  }

  @override
  String get left => 'a sinistra';

  @override
  String get right => 'a destra';

  @override
  String get top => 'in alto';

  @override
  String get bottom => 'in basso';

  @override
  String nthFromLeft({required Object n}) {
    return 'n. $n da sinistra';
  }

  @override
  String nthFromTop({required Object n}) {
    return 'n. $n dall’alto';
  }

  @override
  String mergeUnclear({
    required Object amount,
    required Object source,
    required Object target,
  }) {
    return '«$source» non esiste più. Non si può sapere se è stato unito a «$target». Lì le scorte sono ora $amount.';
  }

  @override
  String mergeFailed({required Object source, required Object target}) {
    return '«$source» non esiste più. Non è stato unito a «$target».';
  }

  @override
  String get all => 'Tutti';

  @override
  String get expired => 'Scaduti';

  @override
  String get urgent => 'Urgenti';

  @override
  String get soon => 'Presto';

  @override
  String get nothingExpiring => 'Nei prossimi 14 giorni non scade nulla.';

  @override
  String get nothingExpired => 'Non è scaduto nulla.';

  @override
  String get nothingUrgent => 'Oggi e nei prossimi 3 giorni non scade nulla.';

  @override
  String get nothingSoon => 'Tra 4 e 7 giorni non scade nulla.';

  @override
  String undoTakeOutBy({required Object amount, required Object title}) {
    return '$title: le scorte aumentano di $amount. Data di scadenza e posto restano quelli di prima.';
  }

  @override
  String undoTakeOutTo({
    required Object amount,
    required Object before,
    required Object title,
  }) {
    return '$title: le scorte passano da $before a $amount. Data di scadenza e posto restano quelli di prima.';
  }

  @override
  String putBackDone({required Object amount, required Object title}) {
    return '$title: rimesso a posto. Scorte: $amount';
  }

  @override
  String get assignBarcode => 'Associa codice a barre';

  @override
  String get assignBarcodeQuestion => 'Associare il codice a barre?';

  @override
  String get assign => 'Associa';

  @override
  String assignBarcodeTo({required Object barcode, required Object product}) {
    return 'Il codice a barre $barcode apparterrà quindi a «$product».';
  }

  @override
  String assignBarcodeToSize({
    required Object barcode,
    required Object product,
    required Object size,
  }) {
    return 'Il codice a barre $barcode apparterrà quindi a «$product», $size.';
  }

  @override
  String entriesStillWaiting({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n movimenti sono ancora in attesa',
      one: '$n movimento è ancora in attesa',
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
      other: 'saranno inviati',
      one: 'sarà inviato',
    );
    return 'Registrati da: $names. Dopo l’accesso $_temp0 con il nome «$name».\n\nSe non va bene, accedere prima con il nome giusto.';
  }

  @override
  String dateBy({required Object date, required Object who}) {
    return '$date da $who';
  }

  @override
  String taskDone({required Object name}) {
    return '«$name»: fatto.';
  }

  @override
  String taskDoneNext({required Object date, required Object name}) {
    return '«$name»: fatto. Prossima data: $date.';
  }

  @override
  String taskOpen({required Object name}) {
    return '«$name» è di nuovo da fare.';
  }

  @override
  String taskOpenDue({required Object date, required Object name}) {
    return '«$name» è di nuovo da fare, data prevista $date.';
  }

  @override
  String daysWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'giorni',
      one: 'giorno',
    );
    return '$_temp0';
  }

  @override
  String weeksWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'settimane',
      one: 'settimana',
    );
    return '$_temp0';
  }

  @override
  String monthsWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'mesi',
      one: 'mese',
    );
    return '$_temp0';
  }

  @override
  String yearsWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'anni',
      one: 'anno',
    );
    return '$_temp0';
  }

  @override
  String everyDays({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'ogni $n giorni',
      one: 'ogni giorno',
    );
    return '$_temp0';
  }

  @override
  String everyWeeks({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'ogni $n settimane',
      one: 'ogni settimana',
    );
    return '$_temp0';
  }

  @override
  String everyMonths({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'ogni $n mesi',
      one: 'ogni mese',
    );
    return '$_temp0';
  }

  @override
  String everyYears({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'ogni $n anni',
      one: 'ogni anno',
    );
    return '$_temp0';
  }

  @override
  String removedWithStock({required Object stock}) {
    return 'Rimosso, $stock';
  }

  @override
  String minimumIs({required Object n}) {
    return 'Scorta minima $n';
  }

  @override
  String idealIs({required Object n}) {
    return 'Scorta ideale $n';
  }

  @override
  String mergeLosesOne({required Object product, required Object what}) {
    return '$what di «$product»: questo valore va perso.';
  }

  @override
  String mergeLosesBoth({
    required Object ideal,
    required Object minimum,
    required Object product,
  }) {
    return '$minimum e $ideal di «$product»: questi valori vanno persi.';
  }

  @override
  String mergeStockLess({required Object after, required Object amount}) {
    return 'Lì è stato prelevato più di quanto riposto: $amount. Scorte dopo l’unione: $after.';
  }

  @override
  String mergeStockMore({
    required Object after,
    required Object amount,
    required num n,
  }) {
    return 'Scorte aggiunte: $amount. Scorte dopo l’unione: $after. Se lì una confezione da sei conta come 1, resta così. In seguito la quantità si può modificare con «Correggi».';
  }

  @override
  String storeTitle({required Object n, required Object title}) {
    return 'Riporre $n × $title';
  }

  @override
  String takeOutTitle({required Object n, required Object title}) {
    return 'Prelevare $n × $title';
  }

  @override
  String fromPackage({required Object package}) {
    return 'dalla confezione $package';
  }

  @override
  String packageNumber({required Object n}) {
    return 'n. $n';
  }

  @override
  String stillListed({required Object amount, required Object app}) {
    return 'In «Scorte» risultano ancora $amount. $app non sa quali confezioni mancano.';
  }

  @override
  String get stillListedFix => 'Si possono togliere con «Correggi».';

  @override
  String get packageNotAvailable =>
      'La confezione scelta non è più disponibile.';

  @override
  String get firstAgain => 'Ora vale di nuovo quella che scade per prima.';

  @override
  String openedHalf({required Object error, required Object title}) {
    return '1 × $title è stato prelevato, ma non ancora rimesso con la nuova data di scadenza: $error Si trova tra i movimenti in attesa.';
  }

  @override
  String get queuedLater => 'Salvato sul telefono, sarà inviato più tardi.';

  @override
  String get queuedBehindRefused =>
      'Salvato sul telefono, sarà inviato dopo il movimento rifiutato che lo precede.';

  @override
  String productKnown({required Object n}) {
    return 'Conosciuto, scorte attuali: $n';
  }

  @override
  String productRemoved({required Object n}) {
    return 'Rimosso, scorte attuali: $n';
  }

  @override
  String isAdminNow({required Object name}) {
    return '$name ora è amministratore';
  }

  @override
  String isUserNow({required Object name}) {
    return '$name ora è un utente normale';
  }

  @override
  String isUnblocked({required Object name}) {
    return '$name è sbloccato';
  }

  @override
  String isBlocked({required Object name}) {
    return '$name è bloccato';
  }

  @override
  String get blocked => 'bloccato';

  @override
  String get reasonCounted => 'Ricontato';

  @override
  String get reasonThrownAway => 'Buttato';

  @override
  String get reasonGivenAway => 'Regalato';

  @override
  String changeLess({required Object change}) {
    return '$change in meno.';
  }

  @override
  String changeMoreListed({required Object change, required Object listed}) {
    return '$change in più. In «Scorte» risultano ancora $listed.';
  }

  @override
  String changeMore({required Object change}) {
    return '$change in più, senza data di scadenza.';
  }

  @override
  String takenFromThis({required Object amount, required num n}) {
    return 'Quantità già prelevata in precedenza: $amount. Veniva da questa confezione?';
  }

  @override
  String takenFromThese({
    required Object amount,
    required num n,
    required Object quantity,
  }) {
    return 'Quantità già prelevata in precedenza: $amount. Veniva da questi $quantity?';
  }

  @override
  String takenMore({required Object amount}) {
    return 'Con «Sì» è già tutto consumato e mancano ancora $amount.';
  }

  @override
  String noThereAre({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'No, ce ne sono $n',
      one: 'No, ce n’è $n',
    );
    return '$_temp0';
  }

  @override
  String yesLeft({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Sì, ne restano $n',
      one: 'Sì, ne resta $n',
    );
    return '$_temp0';
  }

  @override
  String perPackage({required Object amount}) {
    return '$amount per confezione';
  }

  @override
  String barcodeSize({required Object barcode, required Object size}) {
    return 'Codice a barre $barcode: $size.';
  }

  @override
  String sizeNotSaved({
    required Object barcode,
    required Object error,
    required Object n,
  }) {
    return 'Solo la dimensione della confezione ($n) non è ancora salvata: $error\nSi può modificare sopra, nel codice a barre $barcode.';
  }

  @override
  String barcodesSame({required Object amount, required Object n}) {
    return '$n codici a barre con $amount ciascuno';
  }

  @override
  String barcodesDifferent({
    required Object first,
    required Object last,
    required Object n,
  }) {
    return '$n codici a barre con $first e $last';
  }

  @override
  String barcodeAndMore({required Object barcode, required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n altri',
      one: '$n altro',
    );
    return '$barcode e $_temp0';
  }

  @override
  String showProducts({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Mostra $n prodotti',
      one: 'Mostra $n prodotto',
    );
    return '$_temp0';
  }

  @override
  String nextDays({required Object n}) {
    return 'Prossimi $n giorni';
  }

  @override
  String lastDays({required Object n}) {
    return 'Ultimi $n giorni';
  }

  @override
  String olderThanDays({required Object n}) {
    return 'Più di $n giorni fa';
  }

  @override
  String get lastStored => 'Riposto per ultimo';

  @override
  String daysLeft({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'ancora $n giorni',
      one: 'ancora $n giorno',
    );
    return '$_temp0';
  }

  @override
  String entriesKept({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '$n movimenti sono ancora in attesa su questo telefono. Vengono conservati.',
      one:
          '$n movimento è ancora in attesa su questo telefono. Viene conservato.',
    );
    return '$_temp0';
  }

  @override
  String entriesNotSentHere({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n movimenti di questo prodotto non sono ancora arrivati',
      one: '$n movimento di questo prodotto non è ancora arrivato',
    );
    return '$_temp0 al server.';
  }

  @override
  String entriesNotSent({required num n, required Object product}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n movimenti di «$product» non sono ancora arrivati',
      one: '$n movimento di «$product» non è ancora arrivato',
    );
    return '$_temp0 al server.';
  }

  @override
  String sentWhenReachable({required num n}) {
    return 'Invio appena il server è raggiungibile';
  }

  @override
  String entriesElsewhere({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n movimenti',
      one: '$n movimento',
    );
    return '$_temp0 per un altro indirizzo del server';
  }

  @override
  String entriesWaiting({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n movimenti in attesa',
      one: '$n movimento in attesa',
    );
    return '$_temp0';
  }

  @override
  String get todayInText => 'oggi';

  @override
  String picturesWaiting({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '$n immagini di prodotti saranno salvate appena il server è raggiungibile.',
      one:
          '$n immagine di prodotto sarà salvata appena il server è raggiungibile.',
    );
    return '$_temp0';
  }

  @override
  String pictureMissing({required Object error, required Object product}) {
    return '«$product» è stato riposto, ma manca l’immagine: $error Si può aggiungere anche più tardi, in «Opzioni → Prodotti».';
  }

  @override
  String get vegetarian => 'Vegetariano';

  @override
  String get vegan => 'Vegano';

  @override
  String get glutenFree => 'Senza glutine';

  @override
  String get lactoseFree => 'Senza lattosio';

  @override
  String get nuts => 'Frutta a guscio';

  @override
  String get peanuts => 'Arachidi';

  @override
  String get milk => 'Latte';

  @override
  String get eggs => 'Uova';

  @override
  String get soy => 'Soia';

  @override
  String get fish => 'Pesce';

  @override
  String get crustaceans => 'Crostacei';

  @override
  String get molluscs => 'Molluschi';

  @override
  String get celery => 'Sedano';

  @override
  String get mustard => 'Senape';

  @override
  String get sesame => 'Sesamo';

  @override
  String get lupin => 'Lupini';

  @override
  String get sulphites => 'Solfiti';

  @override
  String get gluten => 'Glutine';

  @override
  String without({required Object what}) {
    return 'senza $what';
  }

  @override
  String get promptNeeds =>
      'Questo vale per ogni ricetta e viene prima di tutto il resto:';

  @override
  String promptDiet({required Object list}) {
    return 'Alimentazione: $list';
  }

  @override
  String promptAllergies({required Object list}) {
    return 'Allergie, non sono ammesse nemmeno tracce: $list';
  }

  @override
  String promptOther({required Object text}) {
    return 'Inoltre: $text';
  }

  @override
  String get promptSkip =>
      'Lascia da parte gli alimenti che ho in casa ma che non vanno bene, anche se scadono presto.';

  @override
  String get promptCheck =>
      'Indica i prodotti di cui devo controllare l’elenco degli ingredienti sulla confezione.';

  @override
  String get sessionExpired => 'La sessione è scaduta. Accedere di nuovo.';

  @override
  String savedLoginUnreadable({required Object error}) {
    return 'L’accesso salvato non è leggibile: $error';
  }

  @override
  String get start => 'Home';

  @override
  String get scan => 'Scansiona';

  @override
  String get stock => 'Scorte';

  @override
  String get options => 'Opzioni';

  @override
  String packagesNone({required Object amount}) {
    return '$amount, nessuna confezione intera';
  }

  @override
  String get noCamera => 'Nessuna fotocamera trovata';

  @override
  String get cameraError => 'Errore della fotocamera';

  @override
  String get cameraNotStarting => 'La fotocamera non si avvia.';

  @override
  String cameraErrorDetails({required Object error}) {
    return 'Errore della fotocamera: $error';
  }

  @override
  String get cameraStalled => 'La fotocamera non invia più immagini.';

  @override
  String get enterAddress => 'Inserire un indirizzo';

  @override
  String get invalidAddress => 'Indirizzo non valido, ad es. 192.168.1.10:8000';

  @override
  String get otherServerLogin =>
      'A questo indirizzo non è ancora stato effettuato l’accesso. Accedere di nuovo.';

  @override
  String get noLoginToken => 'Il server non ha inviato un token di accesso.';

  @override
  String get pleaseLogIn => 'Accedere di nuovo.';

  @override
  String get adminsOnly => 'Possono farlo solo gli amministratori.';

  @override
  String checkNoHttps({required Object message}) {
    return '$message\nSenza https altri su Internet potrebbero leggere la password.';
  }

  @override
  String get checkNoDatabase =>
      'Il server è attivo, ma non raggiunge il suo database.';

  @override
  String checkNotOurs({required Object app, required Object status}) {
    return 'A questo indirizzo non risponde nessun $app (HTTP $status).';
  }

  @override
  String get checkOk => 'Connesso. Server e database rispondono.';

  @override
  String get checkLoginValid => 'Connesso. L’accesso salvato è valido.';

  @override
  String get checkLoginExpired => 'Connesso, ma l’accesso salvato è scaduto.';

  @override
  String checkLoginUnknown({required Object status}) {
    return 'Connesso. Impossibile verificare l’accesso (HTTP $status).';
  }

  @override
  String unexpectedAnswer({required Object app}) {
    return 'Risposta inattesa. È davvero l’indirizzo di $app?';
  }

  @override
  String serverStillBusy({required Object seconds}) {
    return 'Dopo $seconds s il server non ha ancora finito.';
  }

  @override
  String serverNoAnswer({required Object seconds}) {
    return 'Il server non risponde (attesa di $seconds s).';
  }

  @override
  String get serverOffline =>
      'Server non raggiungibile. Controllare Wi-Fi o VPN.';

  @override
  String get tlsFailed =>
      'Connessione sicura non riuscita (controllare il certificato).';

  @override
  String get notAllowed => 'Manca l’autorizzazione necessaria.';

  @override
  String get notFound => 'Non trovato.';

  @override
  String tooManyAttempts({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n secondi',
      one: '$n secondo',
    );
    return 'Troppi tentativi. Riprovare tra $_temp0.';
  }

  @override
  String get tooManyAttemptsLater => 'Troppi tentativi. Riprovare più tardi.';

  @override
  String serverError({required Object status}) {
    return 'Errore del server (HTTP $status).';
  }

  @override
  String requestFailed({required Object status}) {
    return 'Richiesta non riuscita (HTTP $status).';
  }

  @override
  String get taskChanged =>
      'Nel frattempo l’attività è cambiata. Controllarla di nuovo.';

  @override
  String get photoUnreadable => 'La foto sul telefono non è leggibile.';

  @override
  String get serverChanged => 'L’indirizzo del server è stato modificato.';

  @override
  String get queueUnreadable =>
      'I movimenti in attesa sul telefono non sono leggibili.';

  @override
  String get queueNotSaved => 'Impossibile salvare il movimento sul telefono.';

  @override
  String get appError =>
      'Errore inatteso nell’app. Se continua, scartare il movimento e registrarlo di nuovo.';

  @override
  String get forChosenPackage => 'Per scegliere una confezione precisa';

  @override
  String get forSettling => 'Per compensare quanto già prelevato';

  @override
  String get entryWithoutProduct =>
      'A questo movimento manca il prodotto. Scartarlo e registrarlo di nuovo.';

  @override
  String get productMissing => 'Questo prodotto non esiste sul server.';

  @override
  String get productRemovedStore =>
      'Questo prodotto è stato rimosso. Un amministratore può ripristinarlo in «Opzioni → Prodotti», nel menu «Prodotti rimossi». Dopo si potrà riporre.';

  @override
  String get noPicture => 'Nessuna immagine.';

  @override
  String get noConnection => 'Nessuna connessione.';

  @override
  String get notAPicture => 'La risposta non è un’immagine.';

  @override
  String get forThis => 'Per questo';

  @override
  String get forReducing => 'Per ridurre le scorte';

  @override
  String imageTypeNotAllowed({required Object app}) {
    return '$app accetta solo JPEG, PNG e WebP.';
  }

  @override
  String get photoTooLarge => 'La foto supera i 10 MB.';

  @override
  String serverTooOld({
    required Object app,
    required Object version,
    required Object what,
  }) {
    return '$what il server deve avere $app $version o più recente.';
  }

  @override
  String get expiry => 'Scadenza';

  @override
  String get history => 'Cronologia';

  @override
  String get undoTakeOut => 'Annullare il prelievo?';

  @override
  String get putBack => 'Rimetti';

  @override
  String unclearBooking({required Object message}) {
    return '$message Non si può sapere se il movimento è arrivato. Un secondo tentativo non conta doppio.';
  }

  @override
  String get noEntries => 'Ancora nessun movimento.';

  @override
  String get noMatch => 'Nessun risultato.';

  @override
  String lastEntries({required Object n}) {
    return 'Sono visibili solo gli ultimi $n movimenti.';
  }

  @override
  String get undo => 'Annulla';

  @override
  String get stored => 'Riposto';

  @override
  String get used => 'Usato';

  @override
  String get corrected => 'Corretto';

  @override
  String get merged => 'Unito';

  @override
  String mergedWith({required Object product}) {
    return 'Unito a «$product»';
  }

  @override
  String get openedReason => 'aperto';

  @override
  String get takeOutUndone => 'Prelievo annullato';

  @override
  String get missingWrittenOff =>
      'quantità mancante azzerata quando si è riposto';

  @override
  String get takenBeforeStoring => 'già prelevato prima di riporre';

  @override
  String get settledWithNew =>
      'quantità mancante compensata con la nuova confezione';

  @override
  String settledToo({required Object reason}) {
    return '$reason, quantità mancante compensata';
  }

  @override
  String get takenBeforeMerging => 'già prelevato prima dell’unione';

  @override
  String get settledByMerging =>
      'quantità mancante compensata durante l’unione';

  @override
  String get takenAfterwards => 'già prelevato in seguito';

  @override
  String get settledWithPutBack =>
      'quantità mancante compensata con la confezione rimessa a posto';

  @override
  String bookedBy({
    required Object time,
    required Object what,
    required Object who,
  }) {
    return '$what da $who, $time';
  }

  @override
  String bestBeforeOn({required Object date}) {
    return 'Scadenza $date';
  }

  @override
  String reasonIs({required Object reason}) {
    return 'Motivo: $reason';
  }

  @override
  String get undone => 'Annullato';

  @override
  String get today => 'Oggi';

  @override
  String get yesterday => 'Ieri';

  @override
  String get promptCopied => 'Copiato. Ora incollarlo in un’IA a scelta.';

  @override
  String get maintenance => 'Manutenzione';

  @override
  String get foodTotal => 'Tutti gli alimenti';

  @override
  String get urgentDays => 'Urgenti (entro 3 giorni)';

  @override
  String get soonDays => 'Presto (da 4 a 7 giorni)';

  @override
  String get shoppingList => 'Lista della spesa';

  @override
  String tasksSoon({required Object n}) {
    return '$n nei prossimi 7 giorni';
  }

  @override
  String get storageLocations => 'Posti';

  @override
  String get notLoaded => 'Non caricato';

  @override
  String get recipeIdeas => 'Idee per ricette';

  @override
  String get copyStockForAi => 'Copia le scorte per l’IA';

  @override
  String usedOne({required Object amount, required Object title}) {
    return '$amount $title: usato';
  }

  @override
  String savedForLater({required Object message}) {
    return '$message. Salvato, sarà inviato più tardi.';
  }

  @override
  String get filterAndSort => 'Filtra e ordina';

  @override
  String get noLocation => 'Senza posto';

  @override
  String locations({required Object n}) {
    return '$n posti';
  }

  @override
  String filterExpiry({required Object rule}) {
    return 'Scadenza: $rule';
  }

  @override
  String filterStored({required Object rule}) {
    return 'Riposto: $rule';
  }

  @override
  String get removeFilter => 'Togli il filtro';

  @override
  String get nothingStored => 'Ancora nessuna scorta.';

  @override
  String get useOne => 'Usa 1';

  @override
  String storedOn({required Object date}) {
    return 'riposto il $date';
  }

  @override
  String get stillWaiting => 'ancora in attesa';

  @override
  String get search => 'Cerca';

  @override
  String get chooseProduct => 'Scegli il prodotto';

  @override
  String get newLocation => 'Nuovo posto';

  @override
  String get locationCreated => 'Posto creato';

  @override
  String get renameLocation => 'Rinomina il posto';

  @override
  String get locationRenamed => 'Posto rinominato';

  @override
  String removeLocationQuestion({required Object name}) {
    return 'Rimuovere il posto «$name»?';
  }

  @override
  String get removeLocationHint => 'I prodotti riposti lì vengono conservati.';

  @override
  String get remove => 'Rimuovi';

  @override
  String get locationRemoved => 'Posto rimosso';

  @override
  String get add => 'Aggiungi';

  @override
  String get noLocations => 'Ancora nessun posto.';

  @override
  String renameItem({required Object name}) {
    return 'Rinomina $name';
  }

  @override
  String removeItem({required Object name}) {
    return 'Rimuovi $name';
  }

  @override
  String unexpectedError({required Object error}) {
    return 'Errore inatteso: $error';
  }

  @override
  String get logInAnyway => 'Accedi comunque';

  @override
  String get changeAddress => 'Modifica l’indirizzo';

  @override
  String get unknownUser => 'sconosciuto';

  @override
  String get offlineOnlyOldAddress =>
      'A questo indirizzo non è stato effettuato l’accesso. Senza connessione si può continuare solo con quello precedente.';

  @override
  String version({required Object version}) {
    return 'Versione $version';
  }

  @override
  String get stillLoggedIn =>
      'L’accesso è ancora attivo. Appena il server è raggiungibile, si può continuare da qui. Riporre e prelevare funzionano anche senza connessione.';

  @override
  String get reconnect => 'Riconnetti';

  @override
  String get continueOffline => 'Continua senza connessione';

  @override
  String get logInAsOther => 'Accedi con un altro utente';

  @override
  String get username => 'Nome utente';

  @override
  String get enterUsername => 'Inserire un nome utente';

  @override
  String get password => 'Password';

  @override
  String get hidePassword => 'Nascondi la password';

  @override
  String get showPassword => 'Mostra la password';

  @override
  String get enterPassword => 'Inserire una password';

  @override
  String get logIn => 'Accedi';

  @override
  String get enterName => 'Inserire un nome';

  @override
  String upTo({required Object max, required Object min}) {
    return 'Da $min a $max';
  }

  @override
  String get chooseDate => 'Scegliere una data';

  @override
  String get nextDueDate => 'Prossima data';

  @override
  String get lastDoneOn => 'Ultima volta il';

  @override
  String removedMeanwhile({required Object name}) {
    return '«$name» è stato rimosso nel frattempo.';
  }

  @override
  String created({required Object name}) {
    return '«$name» creato.';
  }

  @override
  String savedItem({required Object name}) {
    return '«$name» salvato.';
  }

  @override
  String unclearSave({required Object message}) {
    return '$message\nNon si può sapere se è arrivato. Si può salvare di nuovo.';
  }

  @override
  String get newTask => 'Nuova attività';

  @override
  String get editTask => 'Modifica attività';

  @override
  String get name => 'Nome';

  @override
  String get taskExample => 'ad es. cambiare il filtro';

  @override
  String get noteOptional => 'Nota (facoltativa)';

  @override
  String get repeat => 'Ripeti';

  @override
  String get repeatHint =>
      'Dopo «Fatto» la prossima data viene impostata da sola.';

  @override
  String get onceHint => 'Attività unica, dopo «Fatto» è conclusa.';

  @override
  String get lastDoneHint => 'Facoltativo, serve solo a calcolare la data';

  @override
  String get removeDate => 'Togli la data';

  @override
  String get noDueDate => 'Nessuna, l’attività è fatta';

  @override
  String get pleaseChoose => 'Scegliere';

  @override
  String get calculateDueDate => 'Calcola la data dall’intervallo';

  @override
  String get create => 'Crea';

  @override
  String get save => 'Salva';

  @override
  String get every => 'Ogni';

  @override
  String get done => 'Fatto';

  @override
  String get due => 'Da fare';

  @override
  String get dueSoon => 'Prossimamente';

  @override
  String get dueLater => 'Più avanti';

  @override
  String get noTasks => 'Ancora nessuna attività.';

  @override
  String tasksHint({required Object app}) {
    return 'Qui c’è tutto ciò che va fatto regolarmente, ad esempio «cambiare il filtro dell’acqua, ogni 4 settimane». Dopo «Fatto» $app calcola la prossima data.';
  }

  @override
  String get tasksAdminsOnly => 'Solo gli amministratori possono crearne.';

  @override
  String get neverDone => 'mai';

  @override
  String get whenDone => 'Quando è stato fatto?';

  @override
  String takeBackQuestion({required Object date}) {
    return 'Annullare la voce del $date?';
  }

  @override
  String get takeBackHint =>
      'Dopo vale di nuovo la data prevista precedente. Se nel frattempo è stata modificata a mano, resta com’è.';

  @override
  String get takeBack => 'Annulla la voce';

  @override
  String removeTaskQuestion({required Object name}) {
    return 'Rimuovere l’attività «$name»?';
  }

  @override
  String get removeTaskHint =>
      'Non comparirà più in «Manutenzione». La sua cronologia resta sul server.';

  @override
  String removed({required Object name}) {
    return '«$name» rimosso.';
  }

  @override
  String isBack({required Object name}) {
    return '«$name» è di nuovo disponibile.';
  }

  @override
  String stillRemoved({required Object message, required Object name}) {
    return '«$name» è ancora rimosso. $message';
  }

  @override
  String get task => 'Attività';

  @override
  String get taskGone => 'Questa attività non esiste più.';

  @override
  String get doneState => 'fatto';

  @override
  String get note => 'Nota';

  @override
  String get once => 'una sola volta';

  @override
  String get lastDone => 'Ultima volta';

  @override
  String get doneOtherDay => 'Fatto in un altro giorno';

  @override
  String get edit => 'Modifica';

  @override
  String get entries => 'Cronologia';

  @override
  String get notOffline => 'Non visibile senza connessione.';

  @override
  String get noEntry => 'Ancora nessuna voce.';

  @override
  String lastTaskEntries({required Object n}) {
    return 'Sono visibili solo le ultime $n voci.';
  }

  @override
  String recordedAt({required Object time}) {
    return 'Inserito: $time';
  }

  @override
  String dueSinceDays({required Object n}) {
    return 'da fare da $n giorni';
  }

  @override
  String get dueSinceYesterday => 'da fare da ieri';

  @override
  String get dueToday => 'da fare oggi';

  @override
  String get tomorrow => 'domani';

  @override
  String inDays({required Object n}) {
    return 'tra $n giorni';
  }

  @override
  String get doneToday => 'Fatto oggi';

  @override
  String get tryOnlineAgain =>
      'Riprovare con una connessione, non conta doppio.';

  @override
  String get unclearTask =>
      'Non si può sapere se è arrivato. Un secondo tentativo non conta doppio.';

  @override
  String get merge => 'Unisci';

  @override
  String mergeWhich({required Object product}) {
    return 'Quale prodotto appartiene a «$product» e va unito a questo?';
  }

  @override
  String get mergeAfterwards => 'Solo dopo si potrà unire.';

  @override
  String get unclearMerge =>
      'Non si può sapere se ha funzionato. Un secondo tentativo non conta nulla due volte.';

  @override
  String get mergeQuestion => 'Farne un solo prodotto?';

  @override
  String get cannotUndo => 'Non si può annullare.';

  @override
  String get stays => 'Resta';

  @override
  String get goes => 'Scompare';

  @override
  String differentUnits({
    required Object source,
    required Object sourceUnit,
    required Object target,
    required Object targetUnit,
  }) {
    return 'Attenzione, unità diverse: «$source» conta in $sourceUnit, «$target» in $targetUnit. I numeri vengono comunque semplicemente sommati.';
  }

  @override
  String get mergeRest =>
      'Vengono trasferiti anche la cronologia e i codici a barre.';

  @override
  String get cancel => 'Annulla';

  @override
  String get leaveIt => 'Indietro';

  @override
  String mergeSize({required Object amount, required Object barcode}) {
    return 'Lì il codice a barre $barcode ha $amount per confezione. Se non è giusto, toccare il numero corretto.';
  }

  @override
  String remembersForBarcode({required Object app}) {
    return '$app ricorda il numero per questo codice a barre.';
  }

  @override
  String barcodeSizeAfter({required Object barcode, required Object size}) {
    return 'Codice a barre $barcode: poi $size';
  }

  @override
  String get change => 'Modifica';

  @override
  String get mergeStockSame => 'Le scorte non cambiano.';

  @override
  String get ocrLab => 'Laboratorio OCR';

  @override
  String get holdDateInFrame => 'Inquadrare la data di scadenza nel riquadro';

  @override
  String get confirmedDate => 'Data confermata';

  @override
  String get readText => 'Testo letto';

  @override
  String get discardEntryQuestion => 'Scartare il movimento?';

  @override
  String discardEntry({required Object entry}) {
    return '«$entry» non sarà più inviato.';
  }

  @override
  String get discardTaken =>
      'Sul server il pezzo è già stato prelevato e non sarà rimesso con la nuova data di scadenza.';

  @override
  String get discardMaybeSent =>
      'Se il server l’ha già ricevuto, lì resta registrato.';

  @override
  String get keep => 'Mantieni';

  @override
  String get discard => 'Scarta';

  @override
  String openedTitle({required Object title}) {
    return '$title: aperto';
  }

  @override
  String markedTitle({required Object title}) {
    return '$title: spuntato';
  }

  @override
  String unmarkedTitle({required Object title}) {
    return '$title: di nuovo da comprare';
  }

  @override
  String get noDate => 'senza data di scadenza';

  @override
  String bestBefore({required Object date}) {
    return 'scadenza $date';
  }

  @override
  String alreadyTaken({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'di cui $n già prelevati',
      one: 'di cui $n già prelevato',
    );
    return '$_temp0';
  }

  @override
  String get withOwnPhoto => 'con foto propria';

  @override
  String get withPublicPicture => 'con immagine di Open Food Facts';

  @override
  String bookedAt({required Object time}) {
    return 'registrato: $time';
  }

  @override
  String get waitingEntries => 'Movimenti in attesa';

  @override
  String get allSent => 'Tutto inviato, non c’è più nulla in attesa.';

  @override
  String waitingForAddress({required Object server}) {
    return 'In attesa dell’indirizzo $server. L’invio avviene solo quando sarà di nuovo impostato.';
  }

  @override
  String get sending => 'Sincronizzazione…';

  @override
  String get sendNow => 'Invia ora';

  @override
  String refused({required Object error}) {
    return 'Rifiutato: $error';
  }

  @override
  String willRetry({required Object error}) {
    return 'Nuovo tentativo in arrivo: $error';
  }

  @override
  String get waitsForRefused => 'Attende il movimento rifiutato che lo precede';

  @override
  String get takenNotPutBack => 'Prelevato, non ancora rimesso';

  @override
  String get sendAgain => 'Invia di nuovo';

  @override
  String get products => 'Prodotti';

  @override
  String get removedProducts => 'Prodotti rimossi';

  @override
  String get noProducts => 'Ancora nessun prodotto.';

  @override
  String tooMuchListed({required Object amount}) {
    return 'In «Scorte» risulta una quantità in più: $amount. Correggere.';
  }

  @override
  String locationsNotLoaded({required Object message}) {
    return 'Posti non caricati: $message';
  }

  @override
  String get stockWrongUntilThen =>
      'Fino ad allora le scorte indicate qui non sono esatte.';

  @override
  String correctedChanged({required Object amount}) {
    return 'Scorte corrette. Nel frattempo è stato registrato altro, ora sono $amount.';
  }

  @override
  String correctedPackages({required Object amount}) {
    return 'Le confezioni mancanti sono state tolte. Scorte rimaste: $amount.';
  }

  @override
  String correctedTo({required Object amount, required Object before}) {
    return 'Scorte corrette: da $before a $amount.';
  }

  @override
  String stockNotUpdated({required Object error}) {
    return 'Scorte non aggiornate: $error';
  }

  @override
  String removeQuestion({required Object name}) {
    return 'Rimuovere «$name»?';
  }

  @override
  String removeStillStored({required Object amount, required num n}) {
    return 'Attenzione, ancora tra le scorte: $amount. Questa quantità resta in «Scorte» finché non viene consumata.';
  }

  @override
  String get removeProductHint =>
      'Il prodotto scompare dall’elenco dei prodotti. Si ritrova nel menu in alto a destra di quell’elenco, in «Prodotti rimossi», e da lì si può ripristinare.';

  @override
  String get productsAdminsOnly =>
      'Solo gli amministratori possono modificare i prodotti.';

  @override
  String get barcodeUnknownThere =>
      'Open Food Facts non conosce questo codice a barre.';

  @override
  String get brand => 'Marca';

  @override
  String get category => 'Categoria';

  @override
  String get piecesPerPackage => 'Pezzi per confezione';

  @override
  String get dataUpToDate => 'I dati corrispondono già a Open Food Facts.';

  @override
  String get acceptedNotSaved =>
      'Accettato. Per conservare le modifiche toccare anche «Salva».';

  @override
  String get packageSizeHint =>
      'Quantità proposta quando si ripone, ad es. 10 per le uova.';

  @override
  String get editProduct => 'Modifica prodotto';

  @override
  String get removeProduct => 'Rimuovi prodotto';

  @override
  String currentStock({required Object stock}) {
    return 'Attualmente $stock';
  }

  @override
  String get correct => 'Correggi';

  @override
  String get nameHint =>
      'Senza la marca, che viene mostrata ovunque prima del nome.';

  @override
  String get barcode => 'Codice a barre';

  @override
  String get updateData => 'Aggiorna i dati';

  @override
  String get saveBarcodeFirst =>
      'Il codice a barre è stato modificato. Prima salvare, poi aggiornare.';

  @override
  String get usualLocation => 'Posto abituale';

  @override
  String get usualLocationHint => 'Proposto quando si ripone';

  @override
  String get none => 'Nessuno';

  @override
  String get mainBarcode => 'Codice a barre principale';

  @override
  String get minimumStock => 'Scorta minima';

  @override
  String get minimumOff =>
      'Disattivata: il prodotto non va mai sulla lista della spesa.';

  @override
  String minimumOn({required Object n}) {
    return 'Se ce ne sono meno di $n, va sulla lista della spesa.';
  }

  @override
  String get idealStock => 'Scorta ideale';

  @override
  String idealHint({required Object n}) {
    return 'Si ricompra fino ad averne di nuovo $n.';
  }

  @override
  String get publicData => 'Dati di Open Food Facts';

  @override
  String get beforeEmpty => 'Finora vuoto';

  @override
  String before({required Object old}) {
    return 'Finora: $old';
  }

  @override
  String get accept => 'Accetta';

  @override
  String get barcodeTooShort => 'Il codice a barre è troppo corto.';

  @override
  String get addBarcode => 'Aggiungi codice a barre';

  @override
  String get holdBarcode => 'Inquadrare il codice a barre';

  @override
  String get orByHand => 'Oppure inserirlo a mano';

  @override
  String severalWhich({required Object n}) {
    return '$n codici a barre nell’immagine. Qual è quello giusto?';
  }

  @override
  String get scanAgain => 'Nuova scansione';

  @override
  String get recipeSuggestions => 'Suggerimenti di ricette';

  @override
  String get recipeNeedsHint =>
      'Ciò che si sceglie qui compare nel testo che si copia su «Home», in «Idee per ricette».';

  @override
  String get diet => 'Alimentazione';

  @override
  String get allergies => 'Allergie, da non usare';

  @override
  String get anythingElse => 'Manca qualcosa?';

  @override
  String get addYourself => 'Aggiungi a mano';

  @override
  String get otherNeedsExample => 'ad es. niente coriandolo, poco zucchero';

  @override
  String get aiWarning =>
      'Un’IA può sbagliare. In caso di allergia controllare sempre l’elenco degli ingredienti sulla confezione.';

  @override
  String isBackShort({required Object name}) {
    return '$name è di nuovo disponibile';
  }

  @override
  String get noRemovedProducts => 'Nessun prodotto rimosso.';

  @override
  String get restore => 'Ripristina';

  @override
  String sentMeanwhile({required Object what}) {
    return '$what. Inviato nel frattempo.';
  }

  @override
  String get allWaitingSent =>
      'Tutti i movimenti in attesa sono stati inviati.';

  @override
  String confirmedStock({required Object n, required Object what}) {
    return '$what, scorte attuali: $n';
  }

  @override
  String get unknownProduct => 'Prodotto sconosciuto';

  @override
  String get nameNotAvailable => 'Nome non disponibile';

  @override
  String get eanTooShort => 'L’EAN è troppo corto.';

  @override
  String get linkToProduct => 'Appartiene a un prodotto esistente';

  @override
  String get cameraNoImage =>
      'La fotocamera non ha fornito un’immagine. Riprovare.';

  @override
  String photoNotRead({required Object error}) {
    return 'Impossibile analizzare la foto: $error';
  }

  @override
  String photoFailed({required Object error}) {
    return 'La foto non è riuscita: $error';
  }

  @override
  String get bestBeforeDate => 'Data di scadenza';

  @override
  String get missingRestore => 'ripristino del prodotto';

  @override
  String get missingName => 'nome del prodotto';

  @override
  String get missingDate => 'data di scadenza';

  @override
  String get missingSize => 'pezzi per confezione';

  @override
  String get missingLocations => 'posti dal server';

  @override
  String get missingLocation => 'posto';

  @override
  String inputKept({required Object message}) {
    return '$message I dati inseriti ci sono ancora.';
  }

  @override
  String get locationGone =>
      'Il posto scelto non esiste più. Controllare e riporre di nuovo.';

  @override
  String storedDone({required Object n, required Object title}) {
    return '$n × $title: riposto';
  }

  @override
  String takenOutDone({required Object n, required Object title}) {
    return '$n × $title: prelevato';
  }

  @override
  String openedDone({required Object date, required Object title}) {
    return '$title: aperto, da consumare entro il $date';
  }

  @override
  String get toStart => 'Vai alla home';

  @override
  String get startOver => 'Ricomincia';

  @override
  String get store => 'Riponi';

  @override
  String get takeOut => 'Preleva';

  @override
  String removedFromList({required Object name}) {
    return '«$name» è stato rimosso dall’elenco dei prodotti.';
  }

  @override
  String get removedCannotStore =>
      'Si potrà riporre solo dopo che un amministratore l’avrà ripristinato.';

  @override
  String get removedCanTakeOut => 'Ciò che resta si può prelevare.';

  @override
  String severalBarcodes({required Object n}) {
    return '$n codici a barre nell’immagine';
  }

  @override
  String get whichItem => 'Quale articolo?';

  @override
  String get searchingName => 'Ricerca del nome…';

  @override
  String get holdDate =>
      'Inquadrare la data di scadenza al centro del riquadro';

  @override
  String get dateNearEdge => 'Spostare la data più al centro';

  @override
  String get dateSideways => 'Girare la confezione o il telefono';

  @override
  String get dateHoldStill => 'Tenere fermo';

  @override
  String get noDateYet =>
      'Ancora nessuna data riconosciuta. Accendere la luce, cambiare la distanza o scegliere la data a mano.';

  @override
  String get takeDatePhoto => 'Leggi dalla foto';

  @override
  String get byHand => 'A mano';

  @override
  String get phoneCamera => 'App fotocamera';

  @override
  String get withoutDate => 'Senza data di scadenza';

  @override
  String get foundDate => 'Data riconosciuta';

  @override
  String get monthOnly =>
      'Sono stati letti solo mese e anno, quindi vale l’ultimo giorno. Sulla confezione c’è anche un giorno? Allora rifare la foto.';

  @override
  String yearAdded({required Object year}) {
    return 'Non è stato letto alcun anno, quindi è stato aggiunto $year. Sulla confezione c’è un anno? Allora rifare la foto.';
  }

  @override
  String get maybeMade =>
      'È forse la data di produzione? Allora fotografare la data di scadenza.';

  @override
  String get noDateFound => 'Nessuna data riconosciuta.';

  @override
  String get retake => 'Rifai la foto';

  @override
  String get eanByHand => 'Inserisci l’EAN a mano';

  @override
  String get searchEan => 'Cerca l’EAN';

  @override
  String get searchAgain => 'Cerca di nuovo il prodotto';

  @override
  String get product => 'Prodotto';

  @override
  String get productSuggested =>
      'Nuovo. Proposta di Open Food Facts, da controllare';

  @override
  String get productNew => 'Nuovo prodotto, inserire un nome';

  @override
  String get productOffline =>
      'Inserire marca e nome. Se il server conosce già il codice a barre, vale il prodotto esistente.';

  @override
  String get productOfflineCheck =>
      'Da controllare. Se il server conosce già il codice a barre, vale il prodotto esistente.';

  @override
  String get publicSearching =>
      'Nessuna connessione al server. L’app cerca su Open Food Facts…';

  @override
  String get publicFound =>
      'Nessuna connessione al server. La proposta arriva direttamente da Open Food Facts.';

  @override
  String get publicUnknown =>
      'Nessuna connessione al server. Open Food Facts non conosce questo codice a barre.';

  @override
  String get publicUnreachable =>
      'Né il server né Open Food Facts sono raggiungibili. Controllare Wi-Fi, VPN o dati mobili.';

  @override
  String get retakeDate => 'Rileggi la data di scadenza';

  @override
  String get storageLocation => 'Posto';

  @override
  String get noneAvailable => 'Nessuno disponibile';

  @override
  String get reloadLocations => 'Ricarica i posti';

  @override
  String get addLocation => 'Aggiungi posto';

  @override
  String get productPicture => 'Immagine del prodotto';

  @override
  String get ownPhoto => 'Foto propria';

  @override
  String get publicPicture => 'Immagine di Open Food Facts';

  @override
  String get takePhoto => 'Scatta una foto';

  @override
  String get noPictureChoice => 'Nessuna immagine';

  @override
  String get offlineTakeOutOnly =>
      'Senza connessione si possono prelevare solo gli articoli noti al telefono.';

  @override
  String get notInStock => 'Questo prodotto al momento non è tra le scorte.';

  @override
  String get nextProduct => 'Prossimo prodotto';

  @override
  String get takeFirst => 'Da prelevare per primo';

  @override
  String get takeFromThis => 'Preleva da questa confezione';

  @override
  String get chooseOtherPackage => 'Scegli un’altra confezione';

  @override
  String get packageLess => '− confezione';

  @override
  String get packageMore => '+ confezione';

  @override
  String piecesPerPackageIs({required Object n}) {
    return 'Pezzi per confezione: $n';
  }

  @override
  String rememberedSize({required Object size}) {
    return 'Ricordato finora: $size.';
  }

  @override
  String sizeInName({required Object amount}) {
    return 'Nel nome c’è scritto $amount. È il contenuto di una confezione?';
  }

  @override
  String acceptNumber({required Object n}) {
    return 'Usa $n';
  }

  @override
  String get quantity => 'Quantità';

  @override
  String stillMissing({required Object what}) {
    return 'Manca ancora: $what';
  }

  @override
  String storePieces({required Object amount}) {
    return 'Riponi $amount';
  }

  @override
  String get opened => 'Aperto';

  @override
  String get addressSaved => 'Indirizzo salvato';

  @override
  String get loggedIn => 'Accesso effettuato';

  @override
  String loggedInAs({required Object name}) {
    return 'Accesso effettuato come $name';
  }

  @override
  String get userNotLoaded => 'Utente non caricato';

  @override
  String get historyHint => 'Chi ha registrato cosa e quando';

  @override
  String get users => 'Utenti';

  @override
  String get usersHint => 'Creare, bloccare, password e diritti';

  @override
  String get settings => 'Impostazioni';

  @override
  String get productsHint =>
      'Tutto ciò che è stato scansionato, anche senza scorte';

  @override
  String get recipeNeedsEmpty => 'Indicare alimentazione e allergie';

  @override
  String get maintenanceTasks => 'Attività di manutenzione';

  @override
  String get maintenanceHint =>
      'Ad esempio cambiare i filtri. Ciò che è da fare compare su «Home».';

  @override
  String get server => 'Server';

  @override
  String get saveAddress => 'Salva l’indirizzo';

  @override
  String get appearance => 'Aspetto';

  @override
  String get themeSystem => 'Sistema';

  @override
  String get themeLight => 'Chiaro';

  @override
  String get themeDark => 'Scuro';

  @override
  String get showOcr => 'Mostra il testo OCR grezzo';

  @override
  String get showOcrHint =>
      'Mostra ciò che viene letto durante la scansione della data di scadenza.';

  @override
  String get ocrLabHint =>
      'Provare la lettura delle date di scadenza senza registrare nulla.';

  @override
  String get logOutHint => 'Si torna alla pagina di accesso.';

  @override
  String get logOutQuestion => 'Uscire?';

  @override
  String get logOut => 'Esci';

  @override
  String get shoppingEmpty =>
      'Niente da comprare. I prodotti compaiono qui appena scendono sotto la scorta minima. La scorta minima si imposta in «Opzioni → Prodotti».';

  @override
  String get roleAdmin => 'Amministratore';

  @override
  String get roleUser => 'Utente';

  @override
  String userCanLogIn({required Object name}) {
    return '$name ora può accedere';
  }

  @override
  String get thisIsYou =>
      'È il proprio utente. Solo un altro amministratore può bloccarlo o modificarne i diritti.';

  @override
  String get newPassword => 'Nuova password';

  @override
  String get newPasswordLogsOut => 'Termina l’accesso su tutti i dispositivi';

  @override
  String get newPasswordNextLogin => 'Vale dal prossimo accesso';

  @override
  String get revokeAdmin => 'Togli i diritti di amministratore';

  @override
  String get revokeAdminHint => 'Può ancora riporre e usare';

  @override
  String get makeAdmin => 'Rendi amministratore';

  @override
  String get makeAdminHint => 'Potrà gestire anche utenti e prodotti';

  @override
  String get block => 'Blocca';

  @override
  String get blockHint => 'Perde subito l’accesso';

  @override
  String get unblock => 'Sblocca';

  @override
  String get unblockHint => 'Può accedere di nuovo';

  @override
  String get ownPasswordSaved =>
      'Nuova password salvata. Usarla per accedere di nuovo.';

  @override
  String passwordSaved({required Object name}) {
    return 'Nuova password salvata per $name';
  }

  @override
  String makeAdminQuestion({required Object name}) {
    return 'Rendere $name amministratore?';
  }

  @override
  String get makeAdminWarning =>
      'Gli amministratori possono fare tutto, anche bloccare altri utenti e cambiarne la password.';

  @override
  String get giveRights => 'Dai i diritti';

  @override
  String blockQuestion({required Object name}) {
    return 'Bloccare $name?';
  }

  @override
  String get blockWarning =>
      'L’accesso termina su tutti i dispositivi. Ciò che è stato registrato resta e si può sbloccare in qualsiasi momento.';

  @override
  String get newUser => 'Nuovo utente';

  @override
  String userYou({required Object name}) {
    return '$name (io)';
  }

  @override
  String get saveAnyway => 'Salva comunque';

  @override
  String unclearPassword({required Object message}) {
    return '$message\nNon si può sapere se la nuova password è già valida.';
  }

  @override
  String newPasswordFor({required Object name}) {
    return 'Nuova password per $name';
  }

  @override
  String get ownPasswordHint =>
      'Dopo bisogna accedere di nuovo con la nuova password, anche su questo telefono. I movimenti in attesa vengono conservati.';

  @override
  String passwordHint({required Object name}) {
    return 'Dopo $name dovrà accedere di nuovo su tutti i dispositivi.';
  }

  @override
  String get usernameRules =>
      'Almeno 3 caratteri: lettere senza accenti, cifre, punto, _ e -';

  @override
  String atLeast({required Object n}) {
    return 'Almeno $n caratteri';
  }

  @override
  String atLeastSoFar({required Object count, required Object n}) {
    return 'Almeno $n caratteri, finora $count';
  }

  @override
  String atMost({required Object n}) {
    return 'Al massimo $n caratteri';
  }

  @override
  String get adminHint => 'Può gestire anche utenti e prodotti';

  @override
  String barcodeAt({required Object barcode, required Object position}) {
    return 'Codice a barre $position, $barcode';
  }

  @override
  String get cameraDenied =>
      'Senza l’accesso alla fotocamera si può solo inserire a mano.';

  @override
  String get openSettings => 'Apri le impostazioni';

  @override
  String get restartCamera => 'Riavvia la fotocamera';

  @override
  String get tapBarcode => 'Toccare un codice a barre o tenerlo al centro';

  @override
  String get tapOrHold => 'Attendere un attimo o toccarne un altro';

  @override
  String get zoom => 'Zoom';

  @override
  String get lightOff => 'Spegni la luce';

  @override
  String get lightOn => 'Accendi la luce';

  @override
  String get stockReloaded =>
      'Le scorte sono state ricaricate. Controllare di nuovo i dati inseriti.';

  @override
  String get unclearCorrection =>
      'Non si può sapere se la correzione è arrivata. «Riprova» non la conta due volte.';

  @override
  String stockChange({
    required Object after,
    required Object before,
    required Object n,
  }) {
    return 'Da $before a $after, cioè $n';
  }

  @override
  String get correctStock => 'Correggi le scorte';

  @override
  String howMuchReally({required Object name}) {
    return 'Quanto $name c’è davvero?';
  }

  @override
  String sameButListed({required Object app, required Object listed}) {
    return 'È la quantità già presente in $app, ma in «Scorte» risultano ancora $listed.';
  }

  @override
  String sameStock({required Object app}) {
    return 'È la quantità già presente in $app.';
  }

  @override
  String get reason => 'Motivo';

  @override
  String get tryAgain => 'Riprova';

  @override
  String get whichMissingOne => 'Quale manca?';

  @override
  String whichMissing({required Object n}) {
    return 'Quali mancano ($n)?';
  }

  @override
  String chosenOf({required Object all, required Object n}) {
    return 'Selezionati: $n su $all';
  }

  @override
  String get discardChanges => 'Scartare le modifiche?';

  @override
  String get keepEditing => 'Continua a modificare';

  @override
  String get notProtected => 'La connessione non è protetta';

  @override
  String notProtectedText({required Object address}) {
    return '$address non è nella rete di casa. Nome utente e password passano su Internet senza cifratura, altri potrebbero leggerli.\n\nSe il server supporta https, inserire l’indirizzo con «https://» all’inizio.';
  }

  @override
  String get whichPackage => 'Da quale confezione?';

  @override
  String get firstToExpire => 'Quella che scade per prima';

  @override
  String get standard => 'Predefinita';

  @override
  String get waitingForServer => 'in attesa del server';

  @override
  String remembersForProduct({required Object app}) {
    return '$app ricorda il numero per questo prodotto.';
  }

  @override
  String get howManyInPackage => 'Quanti pezzi ci sono in una confezione?';

  @override
  String get otherNumber => 'Altro numero';

  @override
  String get ok => 'OK';

  @override
  String get alreadyTakenQuestion => 'Già prelevato qualcosa?';

  @override
  String get yesNothingLeft => 'Sì, non resta nulla';

  @override
  String get productOpened => 'Prodotto aperto';

  @override
  String get howLongOpened =>
      'Per quanti giorni si conserva il prodotto dopo l’apertura?';

  @override
  String get cannotKeepLonger => 'Aprire un prodotto non ne allunga la durata.';

  @override
  String newDate({required Object date}) {
    return 'Nuova data di scadenza: $date';
  }

  @override
  String get less => 'Meno';

  @override
  String get enterNumber => 'Inserisci un numero';

  @override
  String get more => 'Più';

  @override
  String sizeFromPublic({required Object amount}) {
    return '$amount, secondo Open Food Facts';
  }

  @override
  String get otherSize => 'Altro';

  @override
  String sizeSuggested({required Object n}) {
    return 'Secondo Open Food Facts: $n. Toccare il numero giusto.';
  }

  @override
  String barcodeAlreadyHere({required Object barcode}) {
    return 'Questo prodotto ha già il codice a barre $barcode.';
  }

  @override
  String addBarcodeHint({required Object barcode}) {
    return 'Il codice a barre $barcode apparterrà quindi a questo prodotto.';
  }

  @override
  String barcodeAdded({required Object barcode, required Object size}) {
    return 'Codice a barre $barcode aggiunto, $size.';
  }

  @override
  String sameProduct({required Object message}) {
    return '$message. È lo stesso prodotto?';
  }

  @override
  String mergedHere({required Object amount, required Object product}) {
    return '«$product» ora fa parte di questo prodotto. Scorte: $amount.';
  }

  @override
  String remembersForOneBarcode({
    required Object app,
    required Object barcode,
  }) {
    return '$app ricorda il numero per il codice a barre $barcode.';
  }

  @override
  String get removeBarcodeQuestion => 'Rimuovere il codice a barre?';

  @override
  String removeBarcodeHint({required Object barcode}) {
    return 'Alla prossima scansione $barcode sarà di nuovo sconosciuto. Le scorte non cambiano.';
  }

  @override
  String barcodeRemoved({required Object barcode}) {
    return 'Codice a barre $barcode rimosso.';
  }

  @override
  String get noBarcodeYet => 'Ancora nessuno';

  @override
  String get barcodes => 'Codici a barre';

  @override
  String get furtherBarcodes => 'Aggiuntivi';

  @override
  String get noBarcode => 'Questo prodotto non ha un codice a barre.';

  @override
  String get mergeWithOther => 'Unisci a un altro prodotto';

  @override
  String changeBarcode({required Object barcode}) {
    return 'Modifica il codice a barre $barcode';
  }

  @override
  String get changeSize => 'Modifica la dimensione della confezione';

  @override
  String cameraNotOpening({required Object error}) {
    return 'Impossibile aprire la fotocamera: $error';
  }

  @override
  String photoNotReadable({required Object error}) {
    return 'La foto non è leggibile: $error';
  }

  @override
  String get searchingPicture => 'Il server cerca su Open Food Facts…';

  @override
  String get noPublicPicture =>
      'Open Food Facts non ha un’immagine di questo prodotto.';

  @override
  String get fetchingPicture =>
      'Il server scarica l’immagine. Ci vogliono fino a 20 secondi.';

  @override
  String get pictureAccepted => 'Immagine salvata.';

  @override
  String get takeThisPicture => 'Usare questa immagine?';

  @override
  String get pictureReplaced => 'L’immagine attuale andrà persa.';

  @override
  String get replace => 'Sostituisci';

  @override
  String get cameraOpening => 'Apertura della fotocamera…';

  @override
  String get photoUploading => 'Caricamento della foto…';

  @override
  String get photoSaved => 'Foto salvata.';

  @override
  String get removePictureQuestion => 'Rimuovere l’immagine?';

  @override
  String get removePictureHint => 'L’immagine sarà eliminata dal server.';

  @override
  String get pictureRemoving => 'Rimozione dell’immagine…';

  @override
  String get pictureRemoved => 'Immagine rimossa.';

  @override
  String get uploadAgain => 'Carica di nuovo la foto';

  @override
  String get removePicture => 'Rimuovi l’immagine';

  @override
  String get cropPicture => 'Ritaglia l’immagine';

  @override
  String get crop => 'Ritaglia';

  @override
  String get cropHint =>
      'Trascinare gli angoli o i bordi finché si vede solo il prodotto.';

  @override
  String get wholePicture => 'Immagine intera';

  @override
  String get cropFailed => 'Impossibile ritagliare l’immagine.';

  @override
  String get fetchPicture => 'Prendi l’immagine da Open Food Facts';

  @override
  String get pictureLoading => 'Caricamento dell’immagine…';

  @override
  String get pictureNotShown =>
      'Al momento l’immagine non si può mostrare. Si può usare comunque, il server la scarica da solo.';

  @override
  String get loadAgain => 'Carica di nuovo';

  @override
  String address({required Object app}) {
    return 'Indirizzo di $app';
  }

  @override
  String get checking => 'Verifica…';

  @override
  String get checkConnection => 'Verifica la connessione';

  @override
  String get expiryDate => 'Data di scadenza';

  @override
  String get sortBy => 'Ordina per';

  @override
  String get reset => 'Reimposta';

  @override
  String get choosePeriod => 'Scegli il periodo';

  @override
  String notCurrent({required Object error}) {
    return 'Non aggiornato: $error';
  }

  @override
  String expiredDays({required Object n}) {
    return 'scaduto da $n giorni';
  }

  @override
  String get expiredYesterday => 'scaduto ieri';

  @override
  String get expiresToday => 'scade oggi';

  @override
  String get openWaiting =>
      'Toccare i movimenti in attesa nella home per risolvere.';

  @override
  String refusedCount({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n movimenti rifiutati, da controllare',
      one: '$n movimento rifiutato, da controllare',
    );
    return '$_temp0';
  }

  @override
  String get tapToView => 'Toccare per vedere';

  @override
  String get sendingFailed =>
      'Errore durante l’invio. Seguirà un nuovo tentativo.';

  @override
  String offlineAsOf({required Object time}) {
    return 'Nessuna connessione. Dati: $time.';
  }

  @override
  String get discardPictures => 'Scartare le immagini?';

  @override
  String get discardPicturesHint =>
      'Le scorte restano, solo le immagini non saranno più inviate.';

  @override
  String get continueWithoutPicture => 'Continua senza immagine';

  @override
  String get sendPictureAgain => 'Invia di nuovo l’immagine';

  @override
  String picturesForAddress({required Object server}) {
    return 'Alcune immagini di prodotti attendono l’indirizzo $server. Saranno inviate solo quando sarà di nuovo impostato.';
  }

  @override
  String get discardPicturesButton => 'Scarta le immagini';
}
