// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'texts.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class TextsFr extends Texts {
  TextsFr([String locale = 'fr']) : super(locale);

  @override
  String get languageName => 'Français';

  @override
  String get languageFlag => '🇫🇷';

  @override
  String get language => 'Langue';

  @override
  String get languageOfPhone => 'Comme le téléphone';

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
      other: '$n pièces',
      one: '$n pièce',
    );
    return '$_temp0';
  }

  @override
  String get piecesUnit => 'pièces';

  @override
  String amountOf({required Object amount, required Object part}) {
    return '$part sur $amount';
  }

  @override
  String inStockAmount({required Object amount}) {
    return '$amount en stock';
  }

  @override
  String packages({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n paquets',
      one: '$n paquet',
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
    return '$packages et $rest = $total';
  }

  @override
  String get left => 'à gauche';

  @override
  String get right => 'à droite';

  @override
  String get top => 'en haut';

  @override
  String get bottom => 'en bas';

  @override
  String nthFromLeft({required Object n}) {
    return 'nº $n en partant de la gauche';
  }

  @override
  String nthFromTop({required Object n}) {
    return 'nº $n en partant du haut';
  }

  @override
  String mergeUnclear({
    required Object amount,
    required Object source,
    required Object target,
  }) {
    return '« $source » n’existe plus. Impossible de savoir s’il a été fusionné dans « $target ». Ce produit compte maintenant $amount en stock.';
  }

  @override
  String mergeFailed({required Object source, required Object target}) {
    return '« $source » n’existe plus. Il n’a pas été fusionné dans « $target ».';
  }

  @override
  String get all => 'Tous';

  @override
  String get expired => 'Périmés';

  @override
  String get urgent => 'Urgents';

  @override
  String get soon => 'Bientôt';

  @override
  String get nothingExpiring => 'Rien ne périme dans les 14 prochains jours.';

  @override
  String get nothingExpired => 'Rien n’est périmé.';

  @override
  String get nothingUrgent =>
      'Rien ne périme aujourd’hui ni dans les 3 prochains jours.';

  @override
  String get nothingSoon => 'Rien ne périme dans 4 à 7 jours.';

  @override
  String undoTakeOutBy({required Object amount, required Object title}) {
    return '$title : le stock augmente de $amount. La date de péremption et l’emplacement restent les mêmes.';
  }

  @override
  String undoTakeOutTo({
    required Object amount,
    required Object before,
    required Object title,
  }) {
    return '$title : le stock passe de $before à $amount. La date de péremption et l’emplacement restent les mêmes.';
  }

  @override
  String putBackDone({required Object amount, required Object title}) {
    return '$title : remis en place. Stock : $amount';
  }

  @override
  String get assignBarcode => 'Associer le code-barres';

  @override
  String get assignBarcodeQuestion => 'Associer le code-barres ?';

  @override
  String get assign => 'Associer';

  @override
  String assignBarcodeTo({required Object barcode, required Object product}) {
    return 'Le code-barres $barcode appartiendra alors à « $product ».';
  }

  @override
  String assignBarcodeToSize({
    required Object barcode,
    required Object product,
    required Object size,
  }) {
    return 'Le code-barres $barcode appartiendra alors à « $product », $size.';
  }

  @override
  String entriesStillWaiting({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n opérations sont encore en attente',
      one: '$n opération est encore en attente',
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
      other: 'elles seront envoyées',
      one: 'elle sera envoyée',
    );
    return 'Saisi par : $names. Après la connexion, $_temp0 sous le nom « $name ».\n\nSi vous ne le souhaitez pas, connectez-vous d’abord avec le bon nom.';
  }

  @override
  String dateBy({required Object date, required Object who}) {
    return '$date par $who';
  }

  @override
  String taskDone({required Object name}) {
    return '« $name » est fait.';
  }

  @override
  String taskDoneNext({required Object date, required Object name}) {
    return '« $name » est fait. Prochaine date : $date.';
  }

  @override
  String taskOpen({required Object name}) {
    return '« $name » est de nouveau à faire.';
  }

  @override
  String taskOpenDue({required Object date, required Object name}) {
    return '« $name » est de nouveau à faire, date prévue : $date.';
  }

  @override
  String daysWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'jours',
      one: 'jour',
    );
    return '$_temp0';
  }

  @override
  String weeksWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'semaines',
      one: 'semaine',
    );
    return '$_temp0';
  }

  @override
  String monthsWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'mois',
      one: 'mois',
    );
    return '$_temp0';
  }

  @override
  String yearsWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'ans',
      one: 'an',
    );
    return '$_temp0';
  }

  @override
  String everyDays({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'tous les $n jours',
      one: 'chaque jour',
    );
    return '$_temp0';
  }

  @override
  String everyWeeks({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'toutes les $n semaines',
      one: 'chaque semaine',
    );
    return '$_temp0';
  }

  @override
  String everyMonths({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'tous les $n mois',
      one: 'chaque mois',
    );
    return '$_temp0';
  }

  @override
  String everyYears({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'tous les $n ans',
      one: 'chaque année',
    );
    return '$_temp0';
  }

  @override
  String removedWithStock({required Object stock}) {
    return 'Supprimé, $stock';
  }

  @override
  String minimumIs({required Object n}) {
    return 'Stock minimum $n';
  }

  @override
  String idealIs({required Object n}) {
    return 'Stock idéal $n';
  }

  @override
  String mergeLosesOne({required Object product, required Object what}) {
    return '$what de « $product » : cette valeur disparaît.';
  }

  @override
  String mergeLosesBoth({
    required Object ideal,
    required Object minimum,
    required Object product,
  }) {
    return '$minimum et $ideal de « $product » : ces valeurs disparaissent.';
  }

  @override
  String mergeStockLess({required Object after, required Object amount}) {
    return 'Les sorties y dépassent les entrées de $amount. Stock ensuite : $after.';
  }

  @override
  String mergeStockMore({
    required Object after,
    required Object amount,
    required num n,
  }) {
    return 'Stock ajouté : $amount. Stock ensuite : $after. Si un pack de six y compte pour 1, cela reste ainsi. Vous pourrez ensuite modifier la quantité avec « Corriger ».';
  }

  @override
  String storeTitle({required Object n, required Object title}) {
    return 'Ranger $n × $title';
  }

  @override
  String takeOutTitle({required Object n, required Object title}) {
    return 'Sortir $n × $title';
  }

  @override
  String fromPackage({required Object package}) {
    return 'du paquet $package';
  }

  @override
  String packageNumber({required Object n}) {
    return 'nº $n';
  }

  @override
  String stillListed({required Object amount, required Object app}) {
    return '« Stock » affiche encore $amount. $app ne sait pas quels paquets manquent.';
  }

  @override
  String get stillListedFix => 'Vous pouvez les retirer avec « Corriger ».';

  @override
  String get packageNotAvailable => 'Le paquet choisi n’est plus disponible.';

  @override
  String get firstAgain => 'Le premier à périmer est de nouveau utilisé.';

  @override
  String openedHalf({required Object error, required Object title}) {
    return '1 × $title est sorti, mais pas encore remis avec la nouvelle date de péremption : $error Vous le trouverez dans les opérations en attente.';
  }

  @override
  String get queuedLater => 'Enregistré sur le téléphone, envoi plus tard.';

  @override
  String get queuedBehindRefused =>
      'Enregistré sur le téléphone, envoi après l’opération refusée qui précède.';

  @override
  String productKnown({required Object n}) {
    return 'Connu, actuellement $n en stock';
  }

  @override
  String productRemoved({required Object n}) {
    return 'Supprimé, actuellement $n en stock';
  }

  @override
  String isAdminNow({required Object name}) {
    return '$name est maintenant administrateur';
  }

  @override
  String isUserNow({required Object name}) {
    return '$name est maintenant un utilisateur normal';
  }

  @override
  String isUnblocked({required Object name}) {
    return '$name est débloqué';
  }

  @override
  String isBlocked({required Object name}) {
    return '$name est bloqué';
  }

  @override
  String get blocked => 'bloqué';

  @override
  String get reasonCounted => 'Recompté';

  @override
  String get reasonThrownAway => 'Jeté';

  @override
  String get reasonGivenAway => 'Donné';

  @override
  String changeLess({required Object change}) {
    return '$change de moins.';
  }

  @override
  String changeMoreListed({required Object change, required Object listed}) {
    return '$change de plus. « Stock » affiche encore $listed.';
  }

  @override
  String changeMore({required Object change}) {
    return '$change de plus, sans date de péremption.';
  }

  @override
  String takenFromThis({required Object amount, required num n}) {
    return 'Quantité déjà sortie auparavant : $amount. Venait-elle de ce paquet ?';
  }

  @override
  String takenFromThese({
    required Object amount,
    required num n,
    required Object quantity,
  }) {
    return 'Quantité déjà sortie auparavant : $amount. Venait-elle de ces $quantity ?';
  }

  @override
  String takenMore({required Object amount}) {
    return 'Avec « Oui », tout est déjà utilisé et il manque encore $amount.';
  }

  @override
  String noThereAre({required num n}) {
    return 'Non, il y en a $n';
  }

  @override
  String yesLeft({required num n}) {
    return 'Oui, il en reste $n';
  }

  @override
  String perPackage({required Object amount}) {
    return '$amount par paquet';
  }

  @override
  String barcodeSize({required Object barcode, required Object size}) {
    return 'Code-barres $barcode : $size.';
  }

  @override
  String sizeNotSaved({
    required Object barcode,
    required Object error,
    required Object n,
  }) {
    return 'Seule la taille du paquet ($n) n’est pas encore enregistrée : $error\nVous pouvez la modifier plus haut, au code-barres $barcode.';
  }

  @override
  String barcodesSame({required Object amount, required Object n}) {
    return '$n codes-barres avec $amount chacun';
  }

  @override
  String barcodesDifferent({
    required Object first,
    required Object last,
    required Object n,
  }) {
    return '$n codes-barres avec $first et $last';
  }

  @override
  String barcodeAndMore({required Object barcode, required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n autres',
      one: '$n autre',
    );
    return '$barcode et $_temp0';
  }

  @override
  String showProducts({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Afficher $n produits',
      one: 'Afficher $n produit',
    );
    return '$_temp0';
  }

  @override
  String nextDays({required Object n}) {
    return '$n prochains jours';
  }

  @override
  String lastDays({required Object n}) {
    return '$n derniers jours';
  }

  @override
  String olderThanDays({required Object n}) {
    return 'Il y a plus de $n jours';
  }

  @override
  String get lastStored => 'Dernier rangement';

  @override
  String daysLeft({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'encore $n jours',
      one: 'encore $n jour',
    );
    return '$_temp0';
  }

  @override
  String entriesKept({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '$n opérations sont encore en attente sur ce téléphone. Elles sont conservées.',
      one:
          '$n opération est encore en attente sur ce téléphone. Elle est conservée.',
    );
    return '$_temp0';
  }

  @override
  String entriesNotSentHere({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n opérations pour ce produit ne sont pas encore arrivées',
      one: '$n opération pour ce produit n’est pas encore arrivée',
    );
    return '$_temp0 au serveur.';
  }

  @override
  String entriesNotSent({required num n, required Object product}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n opérations pour « $product » ne sont pas encore arrivées',
      one: '$n opération pour « $product » n’est pas encore arrivée',
    );
    return '$_temp0 au serveur.';
  }

  @override
  String sentWhenReachable({required num n}) {
    return 'Envoi dès que le serveur est joignable';
  }

  @override
  String entriesElsewhere({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n opérations',
      one: '$n opération',
    );
    return '$_temp0 pour une autre adresse de serveur';
  }

  @override
  String entriesWaiting({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n opérations en attente',
      one: '$n opération en attente',
    );
    return '$_temp0';
  }

  @override
  String get todayInText => 'aujourd’hui';

  @override
  String picturesWaiting({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '$n images de produits seront enregistrées dès que le serveur sera joignable.',
      one:
          '$n image de produit sera enregistrée dès que le serveur sera joignable.',
    );
    return '$_temp0';
  }

  @override
  String pictureMissing({required Object error, required Object product}) {
    return '« $product » est rangé, mais l’image manque : $error Vous pouvez aussi l’ajouter plus tard, sous « Options → Produits ».';
  }

  @override
  String get vegetarian => 'Végétarien';

  @override
  String get vegan => 'Végan';

  @override
  String get glutenFree => 'Sans gluten';

  @override
  String get lactoseFree => 'Sans lactose';

  @override
  String get nuts => 'Fruits à coque';

  @override
  String get peanuts => 'Arachides';

  @override
  String get milk => 'Lait';

  @override
  String get eggs => 'Œufs';

  @override
  String get soy => 'Soja';

  @override
  String get fish => 'Poisson';

  @override
  String get crustaceans => 'Crustacés';

  @override
  String get molluscs => 'Mollusques';

  @override
  String get celery => 'Céleri';

  @override
  String get mustard => 'Moutarde';

  @override
  String get sesame => 'Sésame';

  @override
  String get lupin => 'Lupin';

  @override
  String get sulphites => 'Sulfites';

  @override
  String get gluten => 'Gluten';

  @override
  String without({required Object what}) {
    return 'sans $what';
  }

  @override
  String get promptNeeds =>
      'Ceci vaut pour chaque recette et passe avant tout le reste :';

  @override
  String promptDiet({required Object list}) {
    return 'Alimentation : $list';
  }

  @override
  String promptAllergies({required Object list}) {
    return 'Allergies, même les traces sont interdites : $list';
  }

  @override
  String promptOther({required Object text}) {
    return 'En plus : $text';
  }

  @override
  String get promptSkip =>
      'Laisse de côté les aliments de mon stock qui ne conviennent pas, même s’ils périment bientôt.';

  @override
  String get promptCheck =>
      'Cite les produits dont je dois vérifier la liste des ingrédients sur le paquet.';

  @override
  String get sessionExpired =>
      'Votre session a expiré. Veuillez vous reconnecter.';

  @override
  String savedLoginUnreadable({required Object error}) {
    return 'La connexion enregistrée est illisible : $error';
  }

  @override
  String get start => 'Accueil';

  @override
  String get scan => 'Scanner';

  @override
  String get stock => 'Stock';

  @override
  String get options => 'Options';

  @override
  String packagesNone({required Object amount}) {
    return '$amount, pas de paquet entier';
  }

  @override
  String get noCamera => 'Aucun appareil photo trouvé';

  @override
  String get cameraError => 'Erreur de l’appareil photo';

  @override
  String get cameraNotStarting => 'L’appareil photo ne démarre pas.';

  @override
  String cameraErrorDetails({required Object error}) {
    return 'Erreur de l’appareil photo : $error';
  }

  @override
  String get cameraStalled => 'L’appareil photo n’envoie plus d’images.';

  @override
  String get enterAddress => 'Veuillez saisir une adresse';

  @override
  String get invalidAddress => 'Adresse non valide, p. ex. 192.168.1.10:8000';

  @override
  String get otherServerLogin =>
      'Vous n’êtes pas encore connecté à cette adresse. Veuillez vous reconnecter.';

  @override
  String get noLoginToken => 'Le serveur n’a pas envoyé de jeton de connexion.';

  @override
  String get pleaseLogIn => 'Veuillez vous reconnecter.';

  @override
  String get adminsOnly => 'Seuls les administrateurs peuvent le faire.';

  @override
  String checkNoHttps({required Object message}) {
    return '$message\nSans https, d’autres personnes sur Internet pourraient lire le mot de passe.';
  }

  @override
  String get checkNoDatabase =>
      'Le serveur fonctionne, mais n’atteint pas sa base de données.';

  @override
  String checkNotOurs({required Object app, required Object status}) {
    return 'Aucun serveur $app ne répond à cette adresse (HTTP $status).';
  }

  @override
  String get checkOk => 'Connecté. Le serveur et la base de données répondent.';

  @override
  String get checkLoginValid =>
      'Connecté. La connexion enregistrée est valide.';

  @override
  String get checkLoginExpired =>
      'Connecté, mais la connexion enregistrée a expiré.';

  @override
  String checkLoginUnknown({required Object status}) {
    return 'Connecté. Impossible de vérifier la connexion enregistrée (HTTP $status).';
  }

  @override
  String unexpectedAnswer({required Object app}) {
    return 'Réponse inattendue. Est-ce bien l’adresse de $app ?';
  }

  @override
  String serverStillBusy({required Object seconds}) {
    return 'Le serveur n’a pas encore terminé après $seconds s.';
  }

  @override
  String serverNoAnswer({required Object seconds}) {
    return 'Le serveur ne répond pas ($seconds s d’attente).';
  }

  @override
  String get serverOffline =>
      'Serveur injoignable. Vérifiez le Wi-Fi ou le VPN.';

  @override
  String get tlsFailed =>
      'Échec de la connexion sécurisée (vérifiez le certificat).';

  @override
  String get notAllowed => 'Vous n’avez pas l’autorisation nécessaire.';

  @override
  String get notFound => 'Introuvable.';

  @override
  String tooManyAttempts({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n secondes',
      one: '$n seconde',
    );
    return 'Trop de tentatives. Veuillez réessayer dans $_temp0.';
  }

  @override
  String get tooManyAttemptsLater =>
      'Trop de tentatives. Veuillez réessayer plus tard.';

  @override
  String serverError({required Object status}) {
    return 'Erreur du serveur (HTTP $status).';
  }

  @override
  String requestFailed({required Object status}) {
    return 'Échec de la demande (HTTP $status).';
  }

  @override
  String get taskChanged =>
      'La tâche a changé entre-temps. Veuillez la vérifier à nouveau.';

  @override
  String get photoUnreadable => 'La photo est illisible sur le téléphone.';

  @override
  String get serverChanged => 'L’adresse du serveur a été modifiée.';

  @override
  String get queueUnreadable =>
      'Les opérations en attente sur le téléphone sont illisibles.';

  @override
  String get queueNotSaved =>
      'L’opération n’a pas pu être enregistrée sur le téléphone.';

  @override
  String get appError =>
      'Erreur inattendue dans l’application. Si cela persiste, abandonnez l’opération et saisissez-la à nouveau.';

  @override
  String get forChosenPackage => 'Pour choisir un paquet précis';

  @override
  String get forSettling => 'Pour compenser ce qui a déjà été sorti';

  @override
  String get entryWithoutProduct =>
      'Il manque le produit de cette opération. Veuillez l’abandonner et la saisir à nouveau.';

  @override
  String get productMissing => 'Ce produit n’existe pas sur le serveur.';

  @override
  String get productRemovedStore =>
      'Ce produit a été supprimé. Un administrateur peut le restaurer sous « Options → Produits », dans le menu « Produits supprimés ». Vous pourrez ensuite le ranger.';

  @override
  String get noPicture => 'Aucune image.';

  @override
  String get noConnection => 'Pas de connexion.';

  @override
  String get notAPicture => 'La réponse n’est pas une image.';

  @override
  String get forThis => 'Pour cela';

  @override
  String get forReducing => 'Pour réduire le stock';

  @override
  String imageTypeNotAllowed({required Object app}) {
    return '$app accepte seulement JPEG, PNG et WebP.';
  }

  @override
  String get photoTooLarge => 'La photo dépasse 10 Mo.';

  @override
  String serverTooOld({
    required Object app,
    required Object version,
    required Object what,
  }) {
    return '$what, le serveur a besoin de $app $version ou plus récent.';
  }

  @override
  String get expiry => 'Péremption';

  @override
  String get history => 'Historique';

  @override
  String get undoTakeOut => 'Annuler la sortie ?';

  @override
  String get putBack => 'Remettre';

  @override
  String unclearBooking({required Object message}) {
    return '$message Impossible de savoir si l’opération est arrivée. Un deuxième essai ne compte pas double.';
  }

  @override
  String get noEntries => 'Aucune opération pour le moment.';

  @override
  String get noMatch => 'Aucun résultat.';

  @override
  String lastEntries({required Object n}) {
    return 'Seules les $n dernières opérations sont affichées.';
  }

  @override
  String get undo => 'Annuler';

  @override
  String get stored => 'Rangé';

  @override
  String get used => 'Utilisé';

  @override
  String get corrected => 'Corrigé';

  @override
  String get merged => 'Fusionné';

  @override
  String mergedWith({required Object product}) {
    return 'Fusionné avec « $product »';
  }

  @override
  String get openedReason => 'ouvert';

  @override
  String get takeOutUndone => 'Sortie annulée';

  @override
  String get missingWrittenOff => 'quantité manquante soldée lors du rangement';

  @override
  String get takenBeforeStoring => 'déjà sorti avant le rangement';

  @override
  String get settledWithNew =>
      'quantité manquante compensée avec le nouveau paquet';

  @override
  String settledToo({required Object reason}) {
    return '$reason, quantité manquante compensée';
  }

  @override
  String get takenBeforeMerging => 'déjà sorti avant la fusion';

  @override
  String get settledByMerging =>
      'quantité manquante compensée lors de la fusion';

  @override
  String get takenAfterwards => 'déjà sorti ensuite';

  @override
  String get settledWithPutBack =>
      'quantité manquante compensée avec le paquet remis';

  @override
  String bookedBy({
    required Object time,
    required Object what,
    required Object who,
  }) {
    return '$what par $who, $time';
  }

  @override
  String bestBeforeOn({required Object date}) {
    return 'Péremption le $date';
  }

  @override
  String reasonIs({required Object reason}) {
    return 'Motif : $reason';
  }

  @override
  String get undone => 'Annulé';

  @override
  String get today => 'Aujourd’hui';

  @override
  String get yesterday => 'Hier';

  @override
  String get promptCopied =>
      'Copié. Collez-le maintenant dans l’IA de votre choix.';

  @override
  String get maintenance => 'Entretien';

  @override
  String get foodTotal => 'Tous les aliments';

  @override
  String get urgentDays => 'Urgents (3 jours au plus)';

  @override
  String get soonDays => 'Bientôt (4 à 7 jours)';

  @override
  String get shoppingList => 'Liste de courses';

  @override
  String tasksSoon({required Object n}) {
    return '$n dans les 7 prochains jours';
  }

  @override
  String get storageLocations => 'Emplacements';

  @override
  String get notLoaded => 'Non chargé';

  @override
  String get recipeIdeas => 'Idées de recettes';

  @override
  String get copyStockForAi => 'Copier le stock pour l’IA';

  @override
  String usedOne({required Object amount, required Object title}) {
    return '$amount $title : utilisé';
  }

  @override
  String savedForLater({required Object message}) {
    return '$message. Enregistré, envoi plus tard.';
  }

  @override
  String get filterAndSort => 'Filtrer et trier';

  @override
  String get noLocation => 'Sans emplacement';

  @override
  String locations({required Object n}) {
    return '$n emplacements';
  }

  @override
  String filterExpiry({required Object rule}) {
    return 'Péremption : $rule';
  }

  @override
  String filterStored({required Object rule}) {
    return 'Rangé : $rule';
  }

  @override
  String get removeFilter => 'Retirer le filtre';

  @override
  String get nothingStored => 'Rien en stock pour le moment.';

  @override
  String get useOne => 'Utiliser 1';

  @override
  String storedOn({required Object date}) {
    return 'rangé le $date';
  }

  @override
  String get stillWaiting => 'encore en attente';

  @override
  String get search => 'Rechercher';

  @override
  String get chooseProduct => 'Choisir un produit';

  @override
  String get newLocation => 'Nouvel emplacement';

  @override
  String get locationCreated => 'Emplacement créé';

  @override
  String get renameLocation => 'Renommer l’emplacement';

  @override
  String get locationRenamed => 'Emplacement renommé';

  @override
  String removeLocationQuestion({required Object name}) {
    return 'Supprimer l’emplacement « $name » ?';
  }

  @override
  String get removeLocationHint =>
      'Les produits qui y sont rangés sont conservés.';

  @override
  String get remove => 'Supprimer';

  @override
  String get locationRemoved => 'Emplacement supprimé';

  @override
  String get add => 'Ajouter';

  @override
  String get noLocations => 'Aucun emplacement pour le moment.';

  @override
  String renameItem({required Object name}) {
    return 'Renommer $name';
  }

  @override
  String removeItem({required Object name}) {
    return 'Supprimer $name';
  }

  @override
  String unexpectedError({required Object error}) {
    return 'Erreur inattendue : $error';
  }

  @override
  String get logInAnyway => 'Se connecter quand même';

  @override
  String get changeAddress => 'Modifier l’adresse';

  @override
  String get unknownUser => 'inconnu';

  @override
  String get offlineOnlyOldAddress =>
      'Vous n’êtes pas connecté à cette adresse. Hors connexion, vous pouvez seulement continuer avec l’adresse précédente.';

  @override
  String version({required Object version}) {
    return 'Version $version';
  }

  @override
  String get stillLoggedIn =>
      'Vous êtes encore connecté. Vous pourrez continuer ici dès que le serveur sera joignable. Ranger et sortir fonctionnent aussi hors connexion.';

  @override
  String get reconnect => 'Reconnecter';

  @override
  String get continueOffline => 'Continuer hors connexion';

  @override
  String get logInAsOther => 'Changer d’utilisateur';

  @override
  String get username => 'Nom d’utilisateur';

  @override
  String get enterUsername => 'Veuillez saisir un nom d’utilisateur';

  @override
  String get password => 'Mot de passe';

  @override
  String get hidePassword => 'Masquer le mot de passe';

  @override
  String get showPassword => 'Afficher le mot de passe';

  @override
  String get enterPassword => 'Veuillez saisir un mot de passe';

  @override
  String get logIn => 'Se connecter';

  @override
  String get enterName => 'Veuillez saisir un nom';

  @override
  String upTo({required Object max, required Object min}) {
    return '$min à $max';
  }

  @override
  String get chooseDate => 'Veuillez choisir une date';

  @override
  String get nextDueDate => 'Prochaine date';

  @override
  String get lastDoneOn => 'Fait la dernière fois le';

  @override
  String removedMeanwhile({required Object name}) {
    return '« $name » a été supprimé entre-temps.';
  }

  @override
  String created({required Object name}) {
    return '« $name » créé.';
  }

  @override
  String savedItem({required Object name}) {
    return '« $name » enregistré.';
  }

  @override
  String unclearSave({required Object message}) {
    return '$message\nImpossible de savoir si c’est arrivé. Vous pouvez enregistrer à nouveau.';
  }

  @override
  String get newTask => 'Nouvelle tâche';

  @override
  String get editTask => 'Modifier la tâche';

  @override
  String get name => 'Nom';

  @override
  String get taskExample => 'p. ex. changer le filtre à eau';

  @override
  String get noteOptional => 'Remarque (facultatif)';

  @override
  String get repeat => 'Répéter';

  @override
  String get repeatHint =>
      'Après « Fait », la prochaine date est calculée automatiquement.';

  @override
  String get onceHint => 'Tâche unique, terminée après « Fait ».';

  @override
  String get lastDoneHint => 'Facultatif, sert seulement à calculer la date';

  @override
  String get removeDate => 'Effacer la date';

  @override
  String get noDueDate => 'Aucune, la tâche est faite';

  @override
  String get pleaseChoose => 'Veuillez choisir';

  @override
  String get calculateDueDate => 'Calculer la date à partir de l’intervalle';

  @override
  String get create => 'Créer';

  @override
  String get save => 'Enregistrer';

  @override
  String get every => 'Tous les';

  @override
  String get done => 'Fait';

  @override
  String get due => 'À faire';

  @override
  String get dueSoon => 'Bientôt';

  @override
  String get dueLater => 'Plus tard';

  @override
  String get noTasks => 'Aucune tâche pour le moment.';

  @override
  String tasksHint({required Object app}) {
    return 'Ici figure ce qui revient régulièrement, par exemple « changer le filtre à eau, toutes les 4 semaines ». Après « Fait », $app calcule la prochaine date.';
  }

  @override
  String get tasksAdminsOnly => 'Seuls les administrateurs peuvent en créer.';

  @override
  String get neverDone => 'jamais';

  @override
  String get whenDone => 'Quand est-ce que cela a été fait ?';

  @override
  String takeBackQuestion({required Object date}) {
    return 'Annuler l’entrée du $date ?';
  }

  @override
  String get takeBackHint =>
      'La date prévue précédente s’applique alors de nouveau. Si elle a été modifiée à la main depuis, elle reste telle quelle.';

  @override
  String get takeBack => 'Annuler l’entrée';

  @override
  String removeTaskQuestion({required Object name}) {
    return 'Supprimer la tâche « $name » ?';
  }

  @override
  String get removeTaskHint =>
      'Elle n’apparaîtra plus sous « Entretien ». Son historique est conservé sur le serveur.';

  @override
  String removed({required Object name}) {
    return '« $name » supprimé.';
  }

  @override
  String isBack({required Object name}) {
    return '« $name » est de retour.';
  }

  @override
  String stillRemoved({required Object message, required Object name}) {
    return '« $name » est toujours supprimé. $message';
  }

  @override
  String get task => 'Tâche';

  @override
  String get taskGone => 'Cette tâche n’existe plus.';

  @override
  String get doneState => 'fait';

  @override
  String get note => 'Remarque';

  @override
  String get once => 'une seule fois';

  @override
  String get lastDone => 'Dernière fois';

  @override
  String get doneOtherDay => 'Fait un autre jour';

  @override
  String get edit => 'Modifier';

  @override
  String get entries => 'Historique';

  @override
  String get notOffline => 'Non disponible hors connexion.';

  @override
  String get noEntry => 'Aucune entrée pour le moment.';

  @override
  String lastTaskEntries({required Object n}) {
    return 'Seules les $n dernières entrées sont affichées.';
  }

  @override
  String recordedAt({required Object time}) {
    return 'Saisi : $time';
  }

  @override
  String dueSinceDays({required Object n}) {
    return 'à faire depuis $n jours';
  }

  @override
  String get dueSinceYesterday => 'à faire depuis hier';

  @override
  String get dueToday => 'à faire aujourd’hui';

  @override
  String get tomorrow => 'demain';

  @override
  String inDays({required Object n}) {
    return 'dans $n jours';
  }

  @override
  String get doneToday => 'Fait aujourd’hui';

  @override
  String get tryOnlineAgain =>
      'Veuillez réessayer avec une connexion, cela ne compte pas double.';

  @override
  String get unclearTask =>
      'Impossible de savoir si c’est arrivé. Un deuxième essai ne compte pas double.';

  @override
  String get merge => 'Fusionner';

  @override
  String mergeWhich({required Object product}) {
    return 'Quel produit appartient à « $product » et doit y être intégré ?';
  }

  @override
  String get mergeAfterwards => 'La fusion est possible seulement après.';

  @override
  String get unclearMerge =>
      'Impossible de savoir si cela a fonctionné. Un deuxième essai ne compte rien en double.';

  @override
  String get mergeQuestion => 'En faire un seul produit ?';

  @override
  String get cannotUndo => 'Cette action est irréversible.';

  @override
  String get stays => 'Reste';

  @override
  String get goes => 'Disparaît';

  @override
  String differentUnits({
    required Object source,
    required Object sourceUnit,
    required Object target,
    required Object targetUnit,
  }) {
    return 'Attention, unités différentes : « $source » compte en $sourceUnit, « $target » en $targetUnit. Les nombres sont quand même simplement additionnés.';
  }

  @override
  String get mergeRest => 'L’historique et les codes-barres sont aussi repris.';

  @override
  String get cancel => 'Annuler';

  @override
  String get leaveIt => 'Retour';

  @override
  String mergeSize({required Object amount, required Object barcode}) {
    return 'Le code-barres $barcode y figure avec $amount par paquet. Si c’est faux, touchez le bon nombre.';
  }

  @override
  String remembersForBarcode({required Object app}) {
    return '$app retient ce nombre pour ce code-barres.';
  }

  @override
  String barcodeSizeAfter({required Object barcode, required Object size}) {
    return 'Code-barres $barcode : ensuite $size';
  }

  @override
  String get change => 'Modifier';

  @override
  String get mergeStockSame => 'Le stock ne change pas.';

  @override
  String get ocrLab => 'Laboratoire OCR';

  @override
  String get holdDateInFrame => 'Placez la date de péremption dans le cadre';

  @override
  String get confirmedDate => 'Date confirmée';

  @override
  String get readText => 'Texte lu';

  @override
  String get discardEntryQuestion => 'Abandonner l’opération ?';

  @override
  String discardEntry({required Object entry}) {
    return '« $entry » ne sera plus envoyé.';
  }

  @override
  String get discardTaken =>
      'Le produit est déjà sorti sur le serveur et ne sera alors pas remis avec la nouvelle date de péremption.';

  @override
  String get discardMaybeSent =>
      'Si le serveur l’a déjà reçue, elle y reste enregistrée.';

  @override
  String get keep => 'Conserver';

  @override
  String get discard => 'Abandonner';

  @override
  String openedTitle({required Object title}) {
    return '$title : ouvert';
  }

  @override
  String markedTitle({required Object title}) {
    return '$title : coché';
  }

  @override
  String unmarkedTitle({required Object title}) {
    return '$title : de nouveau à acheter';
  }

  @override
  String get noDate => 'sans date de péremption';

  @override
  String bestBefore({required Object date}) {
    return 'péremption le $date';
  }

  @override
  String alreadyTaken({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'dont $n déjà sortis',
      one: 'dont $n déjà sorti',
    );
    return '$_temp0';
  }

  @override
  String get withOwnPhoto => 'avec votre photo';

  @override
  String get withPublicPicture => 'avec l’image d’Open Food Facts';

  @override
  String bookedAt({required Object time}) {
    return 'saisi : $time';
  }

  @override
  String get waitingEntries => 'Opérations en attente';

  @override
  String get allSent => 'Tout est envoyé, plus rien en attente.';

  @override
  String waitingForAddress({required Object server}) {
    return 'En attente de l’adresse $server. L’envoi se fera seulement quand elle sera de nouveau réglée.';
  }

  @override
  String get sending => 'Synchronisation…';

  @override
  String get sendNow => 'Envoyer maintenant';

  @override
  String refused({required Object error}) {
    return 'Refusé : $error';
  }

  @override
  String willRetry({required Object error}) {
    return 'Nouvel essai à venir : $error';
  }

  @override
  String get waitsForRefused => 'Attend l’opération refusée qui précède';

  @override
  String get takenNotPutBack => 'Sorti, pas encore remis';

  @override
  String get sendAgain => 'Renvoyer';

  @override
  String get products => 'Produits';

  @override
  String get removedProducts => 'Produits supprimés';

  @override
  String get noProducts => 'Aucun produit pour le moment.';

  @override
  String tooMuchListed({required Object amount}) {
    return '« Stock » affiche $amount de trop. Veuillez corriger.';
  }

  @override
  String locationsNotLoaded({required Object message}) {
    return 'Emplacements non chargés : $message';
  }

  @override
  String get stockWrongUntilThen =>
      'D’ici là, le stock affiché ici n’est pas exact.';

  @override
  String correctedChanged({required Object amount}) {
    return 'Stock corrigé. Une autre opération a eu lieu entre-temps, stock actuel : $amount.';
  }

  @override
  String correctedPackages({required Object amount}) {
    return 'Les paquets manquants sont retirés. Stock restant : $amount.';
  }

  @override
  String correctedTo({required Object amount, required Object before}) {
    return 'Stock corrigé : de $before à $amount.';
  }

  @override
  String stockNotUpdated({required Object error}) {
    return 'Stock non actualisé : $error';
  }

  @override
  String removeQuestion({required Object name}) {
    return 'Supprimer « $name » ?';
  }

  @override
  String removeStillStored({required Object amount, required num n}) {
    return 'Attention, encore en stock : $amount. Cette quantité reste sous « Stock » jusqu’à ce qu’elle soit utilisée.';
  }

  @override
  String get removeProductHint =>
      'Le produit disparaît de la liste des produits. Vous le retrouverez dans le menu en haut à droite de cette liste, sous « Produits supprimés », et pourrez le restaurer.';

  @override
  String get productsAdminsOnly =>
      'Seuls les administrateurs peuvent modifier les produits.';

  @override
  String get barcodeUnknownThere =>
      'Open Food Facts ne connaît pas ce code-barres.';

  @override
  String get brand => 'Marque';

  @override
  String get category => 'Catégorie';

  @override
  String get piecesPerPackage => 'Pièces par paquet';

  @override
  String get dataUpToDate =>
      'Les données correspondent déjà à Open Food Facts.';

  @override
  String get acceptedNotSaved =>
      'Accepté. Touchez encore « Enregistrer » pour conserver les modifications.';

  @override
  String get packageSizeHint =>
      'Quantité proposée lors du rangement, p. ex. 10 pour des œufs.';

  @override
  String get editProduct => 'Modifier le produit';

  @override
  String get removeProduct => 'Supprimer le produit';

  @override
  String currentStock({required Object stock}) {
    return 'Actuellement $stock';
  }

  @override
  String get correct => 'Corriger';

  @override
  String get nameHint =>
      'Sans la marque. Elle s’affiche partout devant le nom.';

  @override
  String get barcode => 'Code-barres';

  @override
  String get updateData => 'Actualiser les données';

  @override
  String get saveBarcodeFirst =>
      'Le code-barres a été modifié. Veuillez d’abord enregistrer, puis actualiser.';

  @override
  String get usualLocation => 'Emplacement habituel';

  @override
  String get usualLocationHint => 'Proposé lors du rangement';

  @override
  String get none => 'Aucun';

  @override
  String get mainBarcode => 'Code-barres principal';

  @override
  String get minimumStock => 'Stock minimum';

  @override
  String get minimumOff =>
      'Désactivé : le produit n’est jamais mis sur la liste de courses.';

  @override
  String minimumOn({required Object n}) {
    return 'S’il y en a moins de $n, il est mis sur la liste de courses.';
  }

  @override
  String get idealStock => 'Stock idéal';

  @override
  String idealHint({required Object n}) {
    return 'On rachète jusqu’à en avoir de nouveau $n.';
  }

  @override
  String get publicData => 'Données d’Open Food Facts';

  @override
  String get beforeEmpty => 'Vide jusqu’ici';

  @override
  String before({required Object old}) {
    return 'Jusqu’ici : $old';
  }

  @override
  String get accept => 'Accepter';

  @override
  String get barcodeTooShort => 'Le code-barres est trop court.';

  @override
  String get addBarcode => 'Ajouter un code-barres';

  @override
  String get holdBarcode => 'Visez le code-barres';

  @override
  String get orByHand => 'Ou saisissez-le à la main';

  @override
  String severalWhich({required Object n}) {
    return '$n codes-barres dans l’image. Lequel est le bon ?';
  }

  @override
  String get scanAgain => 'Scanner à nouveau';

  @override
  String get recipeSuggestions => 'Suggestions de recettes';

  @override
  String get recipeNeedsHint =>
      'Vos choix figurent dans le texte que vous copiez sur « Accueil », sous « Idées de recettes ».';

  @override
  String get diet => 'Alimentation';

  @override
  String get allergies => 'Allergies, à ne pas utiliser';

  @override
  String get anythingElse => 'Il manque quelque chose ?';

  @override
  String get addYourself => 'Ajouter vous-même';

  @override
  String get otherNeedsExample => 'p. ex. pas de coriandre, peu de sucre';

  @override
  String get aiWarning =>
      'Une IA peut se tromper. En cas d’allergie, vérifiez toujours la liste des ingrédients sur le paquet.';

  @override
  String isBackShort({required Object name}) {
    return '$name est de retour';
  }

  @override
  String get noRemovedProducts => 'Aucun produit supprimé.';

  @override
  String get restore => 'Restaurer';

  @override
  String sentMeanwhile({required Object what}) {
    return '$what. Envoyé entre-temps.';
  }

  @override
  String get allWaitingSent =>
      'Toutes les opérations en attente sont envoyées.';

  @override
  String confirmedStock({required Object n, required Object what}) {
    return '$what, maintenant $n en stock';
  }

  @override
  String get unknownProduct => 'Produit inconnu';

  @override
  String get nameNotAvailable => 'Nom non disponible';

  @override
  String get eanTooShort => 'L’EAN est trop court.';

  @override
  String get linkToProduct => 'Appartient à un produit existant';

  @override
  String get cameraNoImage =>
      'L’appareil photo n’a pas fourni d’image. Veuillez réessayer.';

  @override
  String photoNotRead({required Object error}) {
    return 'La photo n’a pas pu être analysée : $error';
  }

  @override
  String photoFailed({required Object error}) {
    return 'La photo n’a pas fonctionné : $error';
  }

  @override
  String get bestBeforeDate => 'Date de péremption';

  @override
  String get missingRestore => 'restauration du produit';

  @override
  String get missingName => 'nom du produit';

  @override
  String get missingDate => 'date de péremption';

  @override
  String get missingSize => 'pièces par paquet';

  @override
  String get missingLocations => 'emplacements du serveur';

  @override
  String get missingLocation => 'emplacement';

  @override
  String inputKept({required Object message}) {
    return '$message Votre saisie est toujours là.';
  }

  @override
  String get locationGone =>
      'L’emplacement choisi n’existe plus. Veuillez vérifier et ranger à nouveau.';

  @override
  String storedDone({required Object n, required Object title}) {
    return '$n × $title : rangé';
  }

  @override
  String takenOutDone({required Object n, required Object title}) {
    return '$n × $title : sorti';
  }

  @override
  String openedDone({required Object date, required Object title}) {
    return '$title : ouvert, à consommer avant le $date';
  }

  @override
  String get toStart => 'Vers l’accueil';

  @override
  String get startOver => 'Recommencer';

  @override
  String get store => 'Ranger';

  @override
  String get takeOut => 'Sortir';

  @override
  String removedFromList({required Object name}) {
    return '« $name » a été supprimé de la liste des produits.';
  }

  @override
  String get removedCannotStore =>
      'Vous pourrez le ranger seulement quand un administrateur l’aura restauré.';

  @override
  String get removedCanTakeOut => 'Vous pouvez sortir ce qui reste.';

  @override
  String severalBarcodes({required Object n}) {
    return '$n codes-barres dans l’image';
  }

  @override
  String get whichItem => 'Quel article voulez-vous ?';

  @override
  String get searchingName => 'Recherche du nom…';

  @override
  String get holdDate => 'Placez la date de péremption au milieu du cadre';

  @override
  String get dateNearEdge => 'Rapprochez la date du milieu';

  @override
  String get dateSideways => 'Tournez le paquet ou le téléphone';

  @override
  String get dateHoldStill => 'Ne bougez plus';

  @override
  String get noDateYet =>
      'Aucune date reconnue pour le moment. Allumez la lumière, changez la distance ou choisissez la date à la main.';

  @override
  String get takeDatePhoto => 'Lire sur photo';

  @override
  String get byHand => 'À la main';

  @override
  String get phoneCamera => 'Appareil photo';

  @override
  String get withoutDate => 'Sans date de péremption';

  @override
  String get foundDate => 'Date reconnue';

  @override
  String get monthOnly =>
      'Seuls le mois et l’année ont été lus, c’est donc le dernier jour qui compte. Le paquet indique aussi un jour ? Alors reprenez la photo.';

  @override
  String yearAdded({required Object year}) {
    return 'Aucune année n’a été lue, $year a donc été ajouté. Le paquet indique une année ? Alors reprenez la photo.';
  }

  @override
  String get maybeMade =>
      'Est-ce peut-être la date de fabrication ? Alors photographiez la date de péremption.';

  @override
  String get noDateFound => 'Aucune date reconnue.';

  @override
  String get retake => 'Reprendre la photo';

  @override
  String get eanByHand => 'Saisir l’EAN à la main';

  @override
  String get searchEan => 'Rechercher l’EAN';

  @override
  String get searchAgain => 'Rechercher à nouveau le produit';

  @override
  String get product => 'Produit';

  @override
  String get productSuggested =>
      'Nouveau. Proposition d’Open Food Facts, à vérifier';

  @override
  String get productNew => 'Nouveau produit, veuillez saisir un nom';

  @override
  String get productOffline =>
      'Veuillez saisir la marque et le nom. Si le serveur connaît déjà le code-barres, le produit existant est utilisé.';

  @override
  String get productOfflineCheck =>
      'À vérifier. Si le serveur connaît déjà le code-barres, le produit existant est utilisé.';

  @override
  String get publicSearching =>
      'Pas de connexion au serveur. L’application cherche sur Open Food Facts…';

  @override
  String get publicFound =>
      'Pas de connexion au serveur. La proposition vient directement d’Open Food Facts.';

  @override
  String get publicUnknown =>
      'Pas de connexion au serveur. Open Food Facts ne connaît pas ce code-barres.';

  @override
  String get publicUnreachable =>
      'Ni le serveur ni Open Food Facts ne sont joignables. Vérifiez le Wi-Fi, le VPN ou les données mobiles.';

  @override
  String get retakeDate => 'Reprendre la date de péremption';

  @override
  String get storageLocation => 'Emplacement';

  @override
  String get noneAvailable => 'Aucun disponible';

  @override
  String get reloadLocations => 'Recharger les emplacements';

  @override
  String get addLocation => 'Ajouter un emplacement';

  @override
  String get productPicture => 'Image du produit';

  @override
  String get ownPhoto => 'Votre photo';

  @override
  String get publicPicture => 'Image d’Open Food Facts';

  @override
  String get takePhoto => 'Prendre une photo';

  @override
  String get noPictureChoice => 'Aucune image';

  @override
  String get offlineTakeOutOnly =>
      'Hors connexion, vous pouvez seulement sortir les articles connus du téléphone.';

  @override
  String get notInStock => 'Ce produit n’est pas en stock actuellement.';

  @override
  String get nextProduct => 'Produit suivant';

  @override
  String get takeFirst => 'À sortir en premier';

  @override
  String get takeFromThis => 'Sortir de ce paquet';

  @override
  String get chooseOtherPackage => 'Choisir un autre paquet';

  @override
  String get packageLess => '− paquet';

  @override
  String get packageMore => '+ paquet';

  @override
  String piecesPerPackageIs({required Object n}) {
    return 'Pièces par paquet : $n';
  }

  @override
  String rememberedSize({required Object size}) {
    return 'Retenu jusqu’ici : $size.';
  }

  @override
  String sizeInName({required Object amount}) {
    return 'Le nom indique $amount. Est-ce le contenu d’un paquet ?';
  }

  @override
  String acceptNumber({required Object n}) {
    return 'Accepter $n';
  }

  @override
  String get quantity => 'Quantité';

  @override
  String stillMissing({required Object what}) {
    return 'Il manque encore : $what';
  }

  @override
  String storePieces({required Object amount}) {
    return 'Ranger $amount';
  }

  @override
  String get opened => 'Ouvert';

  @override
  String get addressSaved => 'Adresse enregistrée';

  @override
  String get loggedIn => 'Connecté';

  @override
  String loggedInAs({required Object name}) {
    return 'Connecté en tant que $name';
  }

  @override
  String get userNotLoaded => 'Utilisateur non chargé';

  @override
  String get historyHint => 'Qui a saisi quoi et quand';

  @override
  String get users => 'Utilisateurs';

  @override
  String get usersHint => 'Créer, bloquer, mot de passe et droits';

  @override
  String get settings => 'Réglages';

  @override
  String get productsHint => 'Tout ce qui a déjà été scanné, même sans stock';

  @override
  String get recipeNeedsEmpty => 'Indiquer l’alimentation et les allergies';

  @override
  String get maintenanceTasks => 'Tâches d’entretien';

  @override
  String get maintenanceHint =>
      'Par exemple changer des filtres. Ce qui est à faire figure sur « Accueil ».';

  @override
  String get server => 'Serveur';

  @override
  String get saveAddress => 'Enregistrer l’adresse';

  @override
  String get appearance => 'Apparence';

  @override
  String get themeSystem => 'Système';

  @override
  String get themeLight => 'Clair';

  @override
  String get themeDark => 'Sombre';

  @override
  String get showOcr => 'Afficher le texte OCR brut';

  @override
  String get showOcrHint =>
      'Affiche ce qui est lu lors du scan de la date de péremption.';

  @override
  String get ocrLabHint =>
      'Essayer la lecture des dates de péremption sans rien enregistrer.';

  @override
  String get logOutHint => 'Vous revenez à la page de connexion.';

  @override
  String get logOutQuestion => 'Se déconnecter ?';

  @override
  String get logOut => 'Se déconnecter';

  @override
  String get shoppingEmpty =>
      'Rien à acheter. Les produits apparaissent ici dès qu’ils passent sous leur stock minimum. Vous réglez le stock minimum sous « Options → Produits ».';

  @override
  String get roleAdmin => 'Administrateur';

  @override
  String get roleUser => 'Utilisateur';

  @override
  String userCanLogIn({required Object name}) {
    return '$name peut maintenant se connecter';
  }

  @override
  String get thisIsYou =>
      'C’est vous. Seul un autre administrateur peut vous bloquer ou modifier vos droits.';

  @override
  String get newPassword => 'Nouveau mot de passe';

  @override
  String get newPasswordLogsOut =>
      'Met fin à la connexion sur tous les appareils';

  @override
  String get newPasswordNextLogin => 'Valable dès la prochaine connexion';

  @override
  String get revokeAdmin => 'Retirer les droits d’administrateur';

  @override
  String get revokeAdminHint => 'Peut toujours ranger et utiliser';

  @override
  String get makeAdmin => 'Nommer administrateur';

  @override
  String get makeAdminHint =>
      'Pourra aussi gérer les utilisateurs et les produits';

  @override
  String get block => 'Bloquer';

  @override
  String get blockHint => 'Perd l’accès immédiatement';

  @override
  String get unblock => 'Débloquer';

  @override
  String get unblockHint => 'Pourra de nouveau se connecter';

  @override
  String get ownPasswordSaved =>
      'Nouveau mot de passe enregistré. Veuillez l’utiliser pour vous reconnecter.';

  @override
  String passwordSaved({required Object name}) {
    return 'Nouveau mot de passe enregistré pour $name';
  }

  @override
  String makeAdminQuestion({required Object name}) {
    return 'Nommer $name administrateur ?';
  }

  @override
  String get makeAdminWarning =>
      'Les administrateurs peuvent tout faire, y compris bloquer d’autres utilisateurs et changer leur mot de passe.';

  @override
  String get giveRights => 'Donner les droits';

  @override
  String blockQuestion({required Object name}) {
    return 'Bloquer $name ?';
  }

  @override
  String get blockWarning =>
      'La connexion prend fin sur tous les appareils. Ce qui a été saisi est conservé et vous pouvez débloquer à tout moment.';

  @override
  String get newUser => 'Nouvel utilisateur';

  @override
  String userYou({required Object name}) {
    return '$name (vous)';
  }

  @override
  String get saveAnyway => 'Enregistrer quand même';

  @override
  String unclearPassword({required Object message}) {
    return '$message\nImpossible de savoir si le nouveau mot de passe est déjà valable.';
  }

  @override
  String newPasswordFor({required Object name}) {
    return 'Nouveau mot de passe pour $name';
  }

  @override
  String get ownPasswordHint =>
      'Vous devrez ensuite vous reconnecter avec le nouveau mot de passe, sur ce téléphone aussi. Les opérations en attente sont conservées.';

  @override
  String passwordHint({required Object name}) {
    return '$name devra ensuite se reconnecter sur tous les appareils.';
  }

  @override
  String get usernameRules =>
      'Au moins 3 caractères : lettres sans accents, chiffres, point, _ et -';

  @override
  String atLeast({required Object n}) {
    return 'Au moins $n caractères';
  }

  @override
  String atLeastSoFar({required Object count, required Object n}) {
    return 'Au moins $n caractères, $count jusqu’ici';
  }

  @override
  String atMost({required Object n}) {
    return 'Au plus $n caractères';
  }

  @override
  String get adminHint => 'Peut aussi gérer les utilisateurs et les produits';

  @override
  String barcodeAt({required Object barcode, required Object position}) {
    return 'Code-barres $position, $barcode';
  }

  @override
  String get cameraDenied =>
      'Sans accès à l’appareil photo, seule la saisie à la main est possible.';

  @override
  String get openSettings => 'Ouvrir les réglages';

  @override
  String get restartCamera => 'Redémarrer l’appareil photo';

  @override
  String get tapBarcode => 'Touchez un code-barres ou placez-le au milieu';

  @override
  String get tapOrHold => 'Attendez un instant ou touchez-en un autre';

  @override
  String get zoom => 'Zoom';

  @override
  String get lightOff => 'Éteindre la lumière';

  @override
  String get lightOn => 'Allumer la lumière';

  @override
  String get stockReloaded =>
      'Le stock a été rechargé. Veuillez vérifier à nouveau votre saisie.';

  @override
  String get unclearCorrection =>
      'Impossible de savoir si la correction est arrivée. « Réessayer » ne la compte pas en double.';

  @override
  String stockChange({
    required Object after,
    required Object before,
    required Object n,
  }) {
    return 'De $before à $after, soit $n';
  }

  @override
  String get correctStock => 'Corriger le stock';

  @override
  String howMuchReally({required Object name}) {
    return 'Combien de $name y a-t-il vraiment ?';
  }

  @override
  String sameButListed({required Object app, required Object listed}) {
    return 'C’est déjà la quantité dans $app, mais « Stock » affiche encore $listed.';
  }

  @override
  String sameStock({required Object app}) {
    return 'C’est déjà la quantité dans $app.';
  }

  @override
  String get reason => 'Motif';

  @override
  String get tryAgain => 'Réessayer';

  @override
  String get whichMissingOne => 'Lequel manque ?';

  @override
  String whichMissing({required Object n}) {
    return 'Lesquels manquent ($n) ?';
  }

  @override
  String chosenOf({required Object all, required Object n}) {
    return 'Sélectionné : $n sur $all';
  }

  @override
  String get discardChanges => 'Abandonner les modifications ?';

  @override
  String get keepEditing => 'Continuer à modifier';

  @override
  String get notProtected => 'La connexion n’est pas protégée';

  @override
  String notProtectedText({required Object address}) {
    return '$address n’est pas dans votre réseau domestique. Le nom d’utilisateur et le mot de passe passent par Internet sans chiffrement, d’autres personnes pourraient les lire.\n\nSi le serveur accepte https, saisissez l’adresse avec « https:// » au début.';
  }

  @override
  String get whichPackage => 'De quel paquet ?';

  @override
  String get firstToExpire => 'Le premier à périmer';

  @override
  String get standard => 'Par défaut';

  @override
  String get waitingForServer => 'attend encore le serveur';

  @override
  String remembersForProduct({required Object app}) {
    return '$app retient ce nombre pour ce produit.';
  }

  @override
  String get howManyInPackage => 'Combien de pièces y a-t-il dans un paquet ?';

  @override
  String get otherNumber => 'Autre nombre';

  @override
  String get ok => 'OK';

  @override
  String get alreadyTakenQuestion => 'Quelque chose est déjà sorti ?';

  @override
  String get yesNothingLeft => 'Oui, il ne reste rien';

  @override
  String get productOpened => 'Produit ouvert';

  @override
  String get howLongOpened =>
      'Combien de jours le produit se conserve-t-il après ouverture ?';

  @override
  String get cannotKeepLonger =>
      'Ouvrir un produit ne prolonge pas sa conservation.';

  @override
  String newDate({required Object date}) {
    return 'Nouvelle date de péremption : $date';
  }

  @override
  String get less => 'Moins';

  @override
  String get enterNumber => 'Saisir un nombre';

  @override
  String get more => 'Plus';

  @override
  String sizeFromPublic({required Object amount}) {
    return '$amount, selon Open Food Facts';
  }

  @override
  String get otherSize => 'Autre';

  @override
  String sizeSuggested({required Object n}) {
    return 'Selon Open Food Facts : $n. Veuillez toucher le bon nombre.';
  }

  @override
  String barcodeAlreadyHere({required Object barcode}) {
    return 'Ce produit a déjà le code-barres $barcode.';
  }

  @override
  String addBarcodeHint({required Object barcode}) {
    return 'Le code-barres $barcode appartiendra alors à ce produit.';
  }

  @override
  String barcodeAdded({required Object barcode, required Object size}) {
    return 'Code-barres $barcode ajouté, $size.';
  }

  @override
  String sameProduct({required Object message}) {
    return '$message. Est-ce le même produit ?';
  }

  @override
  String mergedHere({required Object amount, required Object product}) {
    return '« $product » fait maintenant partie de ce produit. En stock : $amount.';
  }

  @override
  String remembersForOneBarcode({
    required Object app,
    required Object barcode,
  }) {
    return '$app retient ce nombre pour le code-barres $barcode.';
  }

  @override
  String get removeBarcodeQuestion => 'Supprimer le code-barres ?';

  @override
  String removeBarcodeHint({required Object barcode}) {
    return 'Au prochain scan, $barcode sera de nouveau inconnu. Le stock ne change pas.';
  }

  @override
  String barcodeRemoved({required Object barcode}) {
    return 'Code-barres $barcode supprimé.';
  }

  @override
  String get noBarcodeYet => 'Aucun pour le moment';

  @override
  String get barcodes => 'Codes-barres';

  @override
  String get furtherBarcodes => 'Supplémentaires';

  @override
  String get noBarcode => 'Ce produit n’a pas de code-barres.';

  @override
  String get mergeWithOther => 'Fusionner avec un autre produit';

  @override
  String changeBarcode({required Object barcode}) {
    return 'Modifier le code-barres $barcode';
  }

  @override
  String get changeSize => 'Modifier la taille du paquet';

  @override
  String cameraNotOpening({required Object error}) {
    return 'Impossible d’ouvrir l’appareil photo : $error';
  }

  @override
  String photoNotReadable({required Object error}) {
    return 'La photo est illisible : $error';
  }

  @override
  String get searchingPicture => 'Le serveur cherche sur Open Food Facts…';

  @override
  String get noPublicPicture =>
      'Open Food Facts n’a pas d’image de ce produit.';

  @override
  String get fetchingPicture =>
      'Le serveur récupère l’image. Cela prend jusqu’à 20 secondes.';

  @override
  String get pictureAccepted => 'Image enregistrée.';

  @override
  String get takeThisPicture => 'Utiliser cette image ?';

  @override
  String get pictureReplaced => 'L’image actuelle sera perdue.';

  @override
  String get replace => 'Remplacer';

  @override
  String get cameraOpening => 'Ouverture de l’appareil photo…';

  @override
  String get photoUploading => 'Envoi de la photo…';

  @override
  String get photoSaved => 'Photo enregistrée.';

  @override
  String get removePictureQuestion => 'Supprimer l’image ?';

  @override
  String get removePictureHint => 'L’image sera supprimée du serveur.';

  @override
  String get pictureRemoving => 'Suppression de l’image…';

  @override
  String get pictureRemoved => 'Image supprimée.';

  @override
  String get uploadAgain => 'Renvoyer la photo';

  @override
  String get removePicture => 'Supprimer l’image';

  @override
  String get cropPicture => 'Recadrer l’image';

  @override
  String get crop => 'Recadrer';

  @override
  String get cropHint =>
      'Faites glisser les coins ou les bords jusqu’à ne voir que le produit.';

  @override
  String get wholePicture => 'Image entière';

  @override
  String get cropFailed => 'Impossible de recadrer l’image.';

  @override
  String get fetchPicture => 'Chercher l’image sur Open Food Facts';

  @override
  String get pictureLoading => 'Chargement de l’image…';

  @override
  String get pictureNotShown =>
      'L’image ne peut pas être affichée pour le moment. Vous pouvez quand même l’utiliser, le serveur la récupère lui-même.';

  @override
  String get loadAgain => 'Charger à nouveau';

  @override
  String address({required Object app}) {
    return 'Adresse de $app';
  }

  @override
  String get checking => 'Vérification…';

  @override
  String get checkConnection => 'Vérifier la connexion';

  @override
  String get expiryDate => 'Date de péremption';

  @override
  String get sortBy => 'Trier par';

  @override
  String get reset => 'Réinitialiser';

  @override
  String get choosePeriod => 'Choisir une période';

  @override
  String notCurrent({required Object error}) {
    return 'Pas à jour : $error';
  }

  @override
  String expiredDays({required Object n}) {
    return 'périmé depuis $n jours';
  }

  @override
  String get expiredYesterday => 'périmé depuis hier';

  @override
  String get expiresToday => 'périme aujourd’hui';

  @override
  String get openWaiting =>
      'Touchez les opérations en attente sur la page d’accueil pour régler cela.';

  @override
  String refusedCount({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n opérations refusées, à vérifier',
      one: '$n opération refusée, à vérifier',
    );
    return '$_temp0';
  }

  @override
  String get tapToView => 'Touchez pour voir';

  @override
  String get sendingFailed =>
      'Une erreur s’est produite lors de l’envoi. Un nouvel essai suivra.';

  @override
  String offlineAsOf({required Object time}) {
    return 'Pas de connexion. Données : $time.';
  }

  @override
  String get discardPictures => 'Abandonner les images ?';

  @override
  String get discardPicturesHint =>
      'Tout reste en stock, seules les images ne seront plus envoyées.';

  @override
  String get continueWithoutPicture => 'Continuer sans image';

  @override
  String get sendPictureAgain => 'Renvoyer l’image';

  @override
  String picturesForAddress({required Object server}) {
    return 'Des images de produits attendent l’adresse $server. Elles seront envoyées seulement quand elle sera de nouveau réglée.';
  }

  @override
  String get discardPicturesButton => 'Abandonner les images';
}
