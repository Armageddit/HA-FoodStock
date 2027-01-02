// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'texts.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class TextsEn extends Texts {
  TextsEn([String locale = 'en']) : super(locale);

  @override
  String get languageName => 'English';

  @override
  String get languageFlag => '🇬🇧';

  @override
  String get language => 'Language';

  @override
  String get languageOfPhone => 'Same as phone';

  @override
  String date({
    required Object d,
    required Object dd,
    required String m,
    required Object mm,
    required Object yyyy,
  }) {
    String _temp0 = intl.Intl.selectLogic(m, {
      '1': 'Jan',
      '2': 'Feb',
      '3': 'Mar',
      '4': 'Apr',
      '5': 'May',
      '6': 'Jun',
      '7': 'Jul',
      '8': 'Aug',
      '9': 'Sep',
      '10': 'Oct',
      '11': 'Nov',
      'other': 'Dec',
    });
    return '$d $_temp0 $yyyy';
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
      other: '$n pcs',
      one: '$n pc',
    );
    return '$_temp0';
  }

  @override
  String get piecesUnit => 'pieces';

  @override
  String amountOf({required Object amount, required Object part}) {
    return '$part of $amount';
  }

  @override
  String inStockAmount({required Object amount}) {
    return '$amount in stock';
  }

  @override
  String packages({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n packages',
      one: '$n package',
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
    return '$packages and $rest = $total';
  }

  @override
  String get left => 'left';

  @override
  String get right => 'right';

  @override
  String get top => 'top';

  @override
  String get bottom => 'bottom';

  @override
  String nthFromLeft({required Object n}) {
    return 'no. $n from the left';
  }

  @override
  String nthFromTop({required Object n}) {
    return 'no. $n from the top';
  }

  @override
  String mergeUnclear({
    required Object amount,
    required Object source,
    required Object target,
  }) {
    return '“$source” no longer exists. It is not clear whether it was merged into “$target”. There are now $amount in stock there.';
  }

  @override
  String mergeFailed({required Object source, required Object target}) {
    return '“$source” no longer exists. It was not merged into “$target”.';
  }

  @override
  String get all => 'All';

  @override
  String get expired => 'Expired';

  @override
  String get urgent => 'Urgent';

  @override
  String get soon => 'Soon';

  @override
  String get nothingExpiring => 'Nothing expires in the next 14 days.';

  @override
  String get nothingExpired => 'Nothing has expired.';

  @override
  String get nothingUrgent => 'Nothing expires today or in the next 3 days.';

  @override
  String get nothingSoon => 'Nothing expires in 4 to 7 days.';

  @override
  String undoTakeOutBy({required Object amount, required Object title}) {
    return '$title: the stock goes up by $amount. Best before date and storage location stay as they were.';
  }

  @override
  String undoTakeOutTo({
    required Object amount,
    required Object before,
    required Object title,
  }) {
    return '$title: the stock goes up from $before to $amount. Best before date and storage location stay as they were.';
  }

  @override
  String putBackDone({required Object amount, required Object title}) {
    return '$title put back. Stock: $amount';
  }

  @override
  String get assignBarcode => 'Assign barcode';

  @override
  String get assignBarcodeQuestion => 'Assign barcode?';

  @override
  String get assign => 'Assign';

  @override
  String assignBarcodeTo({required Object barcode, required Object product}) {
    return 'The barcode $barcode will then belong to “$product”.';
  }

  @override
  String assignBarcodeToSize({
    required Object barcode,
    required Object product,
    required Object size,
  }) {
    return 'The barcode $barcode will then belong to “$product”, $size.';
  }

  @override
  String entriesStillWaiting({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n entries are still waiting',
      one: '$n entry is still waiting',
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
      other: 'they',
      one: 'it',
    );
    return 'Made by: $names. After logging in, $_temp0 will be sent under the name “$name”.\n\nIf you do not want this, log in with the right name first.';
  }

  @override
  String dateBy({required Object date, required Object who}) {
    return '$date by $who';
  }

  @override
  String taskDone({required Object name}) {
    return '“$name” is done.';
  }

  @override
  String taskDoneNext({required Object date, required Object name}) {
    return '“$name” is done. Next time on $date.';
  }

  @override
  String taskOpen({required Object name}) {
    return '“$name” is open again.';
  }

  @override
  String taskOpenDue({required Object date, required Object name}) {
    return '“$name” is open again, due on $date.';
  }

  @override
  String daysWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'days',
      one: 'day',
    );
    return '$_temp0';
  }

  @override
  String weeksWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'weeks',
      one: 'week',
    );
    return '$_temp0';
  }

  @override
  String monthsWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'months',
      one: 'month',
    );
    return '$_temp0';
  }

  @override
  String yearsWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'years',
      one: 'year',
    );
    return '$_temp0';
  }

  @override
  String everyDays({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'every $n days',
      one: 'every day',
    );
    return '$_temp0';
  }

  @override
  String everyWeeks({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'every $n weeks',
      one: 'every week',
    );
    return '$_temp0';
  }

  @override
  String everyMonths({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'every $n months',
      one: 'every month',
    );
    return '$_temp0';
  }

  @override
  String everyYears({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'every $n years',
      one: 'every year',
    );
    return '$_temp0';
  }

  @override
  String removedWithStock({required Object stock}) {
    return 'Removed, $stock';
  }

  @override
  String minimumIs({required Object n}) {
    return 'Minimum stock $n';
  }

  @override
  String idealIs({required Object n}) {
    return 'Ideal stock $n';
  }

  @override
  String mergeLosesOne({required Object product, required Object what}) {
    return '$what of “$product” is dropped.';
  }

  @override
  String mergeLosesBoth({
    required Object ideal,
    required Object minimum,
    required Object product,
  }) {
    return '$minimum and $ideal of “$product” are dropped.';
  }

  @override
  String mergeStockLess({required Object after, required Object amount}) {
    return '$amount more taken out than stored there, the stock will then be $after.';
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
      other: '$amount are added',
      one: '$amount is added',
    );
    return '$_temp0, the stock will then be $after. If a six-pack counts as 1 there, it stays that way. You can change the quantity afterwards with “Correct”.';
  }

  @override
  String storeTitle({required Object n, required Object title}) {
    return 'Store $n × $title';
  }

  @override
  String takeOutTitle({required Object n, required Object title}) {
    return 'Take out $n × $title';
  }

  @override
  String fromPackage({required Object package}) {
    return 'from the package $package';
  }

  @override
  String packageNumber({required Object n}) {
    return 'no. $n';
  }

  @override
  String stillListed({required Object amount, required Object app}) {
    return '“Stock” still lists $amount. $app does not know which of these packages are missing.';
  }

  @override
  String get stillListedFix => 'You can remove them with “Correct”.';

  @override
  String get packageNotAvailable =>
      'The chosen package is no longer available.';

  @override
  String get firstAgain => 'The one that expires first is used again.';

  @override
  String openedHalf({required Object error, required Object title}) {
    return '1 × $title was taken out, but not put back with the new best before date yet: $error You can find it in the waiting entries.';
  }

  @override
  String get queuedLater => 'Saved on the phone, will be sent later.';

  @override
  String get queuedBehindRefused =>
      'Saved on the phone, will be sent after the refused entry before it.';

  @override
  String productKnown({required Object n}) {
    return 'Known, currently $n in stock';
  }

  @override
  String productRemoved({required Object n}) {
    return 'Removed, currently $n in stock';
  }

  @override
  String isAdminNow({required Object name}) {
    return '$name is now an administrator';
  }

  @override
  String isUserNow({required Object name}) {
    return '$name is now a normal user';
  }

  @override
  String isUnblocked({required Object name}) {
    return '$name is unblocked';
  }

  @override
  String isBlocked({required Object name}) {
    return '$name is blocked';
  }

  @override
  String get blocked => 'blocked';

  @override
  String get reasonCounted => 'Counted again';

  @override
  String get reasonThrownAway => 'Thrown away';

  @override
  String get reasonGivenAway => 'Given away';

  @override
  String changeLess({required Object change}) {
    return '$change less.';
  }

  @override
  String changeMoreListed({required Object change, required Object listed}) {
    return '$change more. “Stock” still lists $listed.';
  }

  @override
  String changeMore({required Object change}) {
    return '$change more, without a best before date.';
  }

  @override
  String takenFromThis({required Object amount, required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$amount were already taken out earlier. Were they',
      one: '$amount was already taken out earlier. Was it',
    );
    return '$_temp0 from this package?';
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
      other: '$amount were already taken out earlier. Were they',
      one: '$amount was already taken out earlier. Was it',
    );
    return '$_temp0 from these $quantity?';
  }

  @override
  String takenMore({required Object amount}) {
    return 'With “Yes”, all of this is already used up and $amount are still missing.';
  }

  @override
  String noThereAre({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'No, there are $n',
      one: 'No, there is $n',
    );
    return '$_temp0';
  }

  @override
  String yesLeft({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Yes, then there are $n left',
      one: 'Yes, then there is $n left',
    );
    return '$_temp0';
  }

  @override
  String perPackage({required Object amount}) {
    return '$amount per package';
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
    return 'Only the package size $n has not been saved yet: $error\nYou can change it above at the barcode $barcode.';
  }

  @override
  String barcodesSame({required Object amount, required Object n}) {
    return '$n barcodes with $amount each';
  }

  @override
  String barcodesDifferent({
    required Object first,
    required Object last,
    required Object n,
  }) {
    return '$n barcodes with $first and $last';
  }

  @override
  String barcodeAndMore({required Object barcode, required num n}) {
    return '$barcode and $n more';
  }

  @override
  String showProducts({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Show $n products',
      one: 'Show $n product',
    );
    return '$_temp0';
  }

  @override
  String nextDays({required Object n}) {
    return 'Next $n days';
  }

  @override
  String lastDays({required Object n}) {
    return 'Last $n days';
  }

  @override
  String olderThanDays({required Object n}) {
    return 'More than $n days ago';
  }

  @override
  String get lastStored => 'Stored last';

  @override
  String daysLeft({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n days left',
      one: '$n day left',
    );
    return '$_temp0';
  }

  @override
  String entriesKept({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n entries are still waiting on this phone. They are kept.',
      one: '$n entry is still waiting on this phone. It is kept.',
    );
    return '$_temp0';
  }

  @override
  String entriesNotSentHere({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n entries for this product have',
      one: '$n entry for this product has',
    );
    return '$_temp0 not reached the server yet.';
  }

  @override
  String entriesNotSent({required num n, required Object product}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n entries for “$product” have',
      one: '$n entry for “$product” has',
    );
    return '$_temp0 not reached the server yet.';
  }

  @override
  String sentWhenReachable({required num n}) {
    return 'Will be sent as soon as the server is reachable';
  }

  @override
  String entriesElsewhere({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n entries',
      one: '$n entry',
    );
    return '$_temp0 for another server address';
  }

  @override
  String entriesWaiting({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n entries waiting',
      one: '$n entry waiting',
    );
    return '$_temp0';
  }

  @override
  String get todayInText => 'today';

  @override
  String picturesWaiting({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '$n product images will be saved as soon as the server is reachable.',
      one: '$n product image will be saved as soon as the server is reachable.',
    );
    return '$_temp0';
  }

  @override
  String pictureMissing({required Object error, required Object product}) {
    return '“$product” is stored, but the image is missing: $error You can also add it later under “Options → Products”.';
  }

  @override
  String get vegetarian => 'Vegetarian';

  @override
  String get vegan => 'Vegan';

  @override
  String get glutenFree => 'Gluten-free';

  @override
  String get lactoseFree => 'Lactose-free';

  @override
  String get nuts => 'Nuts';

  @override
  String get peanuts => 'Peanuts';

  @override
  String get milk => 'Milk';

  @override
  String get eggs => 'Eggs';

  @override
  String get soy => 'Soy';

  @override
  String get fish => 'Fish';

  @override
  String get crustaceans => 'Crustaceans';

  @override
  String get molluscs => 'Molluscs';

  @override
  String get celery => 'Celery';

  @override
  String get mustard => 'Mustard';

  @override
  String get sesame => 'Sesame';

  @override
  String get lupin => 'Lupin';

  @override
  String get sulphites => 'Sulphites';

  @override
  String get gluten => 'Gluten';

  @override
  String without({required Object what}) {
    return 'no $what';
  }

  @override
  String get promptNeeds =>
      'This applies to every recipe and takes priority over everything else:';

  @override
  String promptDiet({required Object list}) {
    return 'Diet: $list';
  }

  @override
  String promptAllergies({required Object list}) {
    return 'Allergies, not even traces are allowed: $list';
  }

  @override
  String promptOther({required Object text}) {
    return 'Also: $text';
  }

  @override
  String get promptSkip =>
      'Leave out food from my stock that does not fit, even if it expires soon.';

  @override
  String get promptCheck =>
      'Name the products for which I have to check the list of ingredients on the package.';

  @override
  String get sessionExpired => 'Your login has expired. Please log in again.';

  @override
  String savedLoginUnreadable({required Object error}) {
    return 'The saved login cannot be read: $error';
  }

  @override
  String get start => 'Home';

  @override
  String get scan => 'Scan';

  @override
  String get stock => 'Stock';

  @override
  String get options => 'Options';

  @override
  String packagesNone({required Object amount}) {
    return '$amount, not a full package';
  }

  @override
  String get noCamera => 'No camera found';

  @override
  String get cameraError => 'Camera error';

  @override
  String get cameraNotStarting => 'The camera does not start.';

  @override
  String cameraErrorDetails({required Object error}) {
    return 'Camera error: $error';
  }

  @override
  String get cameraStalled => 'The camera has stopped sending images.';

  @override
  String get enterAddress => 'Please enter an address';

  @override
  String get invalidAddress => 'Invalid address, e.g. 192.168.1.10:8000';

  @override
  String get otherServerLogin =>
      'You are not logged in at this address yet. Please log in again.';

  @override
  String get noLoginToken => 'The server did not send a login token.';

  @override
  String get pleaseLogIn => 'Please log in again.';

  @override
  String get adminsOnly => 'Only administrators can do this.';

  @override
  String checkNoHttps({required Object message}) {
    return '$message\nWithout https, others on the internet could read the password.';
  }

  @override
  String get checkNoDatabase =>
      'The server is running but cannot reach its database.';

  @override
  String checkNotOurs({required Object app, required Object status}) {
    return 'There is no $app at this address (HTTP $status).';
  }

  @override
  String get checkOk => 'Connected. Server and database are responding.';

  @override
  String get checkLoginValid => 'Connected. The saved login is valid.';

  @override
  String get checkLoginExpired => 'Connected, but the saved login has expired.';

  @override
  String checkLoginUnknown({required Object status}) {
    return 'Connected. The login could not be checked (HTTP $status).';
  }

  @override
  String unexpectedAnswer({required Object app}) {
    return 'Unexpected answer. Is this the $app address?';
  }

  @override
  String serverStillBusy({required Object seconds}) {
    return 'The server is not finished after $seconds s.';
  }

  @override
  String serverNoAnswer({required Object seconds}) {
    return 'The server is not responding (waited $seconds s).';
  }

  @override
  String get serverOffline => 'Server not reachable. Check Wi-Fi or VPN.';

  @override
  String get tlsFailed => 'Secure connection failed (check the certificate).';

  @override
  String get notAllowed => 'You do not have permission for this.';

  @override
  String get notFound => 'Not found.';

  @override
  String tooManyAttempts({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n seconds',
      one: '$n second',
    );
    return 'Too many attempts. Please try again in $_temp0.';
  }

  @override
  String get tooManyAttemptsLater =>
      'Too many attempts. Please try again later.';

  @override
  String serverError({required Object status}) {
    return 'Server error (HTTP $status).';
  }

  @override
  String requestFailed({required Object status}) {
    return 'Request failed (HTTP $status).';
  }

  @override
  String get taskChanged =>
      'The task has changed in the meantime. Please look at it again.';

  @override
  String get photoUnreadable => 'The photo on the phone cannot be read.';

  @override
  String get serverChanged => 'The server address was changed.';

  @override
  String get queueUnreadable =>
      'The waiting entries on the phone cannot be read.';

  @override
  String get queueNotSaved => 'The entry could not be saved on the phone.';

  @override
  String get appError =>
      'Unexpected error in the app. If this does not go away, discard the entry and make it again.';

  @override
  String get forChosenPackage => 'To use a specific package';

  @override
  String get forSettling => 'To settle what was already taken out';

  @override
  String get entryWithoutProduct =>
      'The product for this entry is missing. Please discard it and make it again.';

  @override
  String get productMissing => 'The product does not exist on the server.';

  @override
  String get productRemovedStore =>
      'This product was removed. An administrator can restore it under “Options → Products” in the menu “Removed products”. After that it can be stored.';

  @override
  String get noPicture => 'No image.';

  @override
  String get noConnection => 'No connection.';

  @override
  String get notAPicture => 'The answer is not an image.';

  @override
  String get forThis => 'For this';

  @override
  String get forReducing => 'To reduce the stock';

  @override
  String imageTypeNotAllowed({required Object app}) {
    return '$app only accepts JPEG, PNG and WebP.';
  }

  @override
  String get photoTooLarge => 'The photo is larger than 10 MB.';

  @override
  String serverTooOld({
    required Object app,
    required Object version,
    required Object what,
  }) {
    return '$what, the server needs $app $version or newer.';
  }

  @override
  String get expiry => 'Expiry';

  @override
  String get history => 'History of changes';

  @override
  String get undoTakeOut => 'Undo taking out?';

  @override
  String get putBack => 'Put back';

  @override
  String unclearBooking({required Object message}) {
    return '$message It is not clear whether it arrived. A second attempt will not count twice.';
  }

  @override
  String get noEntries => 'No entries yet.';

  @override
  String get noMatch => 'No match.';

  @override
  String lastEntries({required Object n}) {
    return 'Only the last $n entries are shown here.';
  }

  @override
  String get undo => 'Undo';

  @override
  String get stored => 'Stored';

  @override
  String get used => 'Used';

  @override
  String get corrected => 'Corrected';

  @override
  String get merged => 'Merged';

  @override
  String mergedWith({required Object product}) {
    return 'Merged with “$product”';
  }

  @override
  String get openedReason => 'opened';

  @override
  String get takeOutUndone => 'Taking out was undone';

  @override
  String get missingWrittenOff => 'shortage written off when storing';

  @override
  String get takenBeforeStoring => 'already taken out before storing';

  @override
  String get settledWithNew => 'shortage settled with the new package';

  @override
  String settledToo({required Object reason}) {
    return '$reason, shortage settled';
  }

  @override
  String get takenBeforeMerging => 'already taken out before merging';

  @override
  String get settledByMerging => 'shortage settled when merging';

  @override
  String get takenAfterwards => 'already taken out afterwards';

  @override
  String get settledWithPutBack =>
      'shortage settled with the package that was put back';

  @override
  String bookedBy({
    required Object time,
    required Object what,
    required Object who,
  }) {
    return '$what by $who, $time';
  }

  @override
  String bestBeforeOn({required Object date}) {
    return 'Best before $date';
  }

  @override
  String reasonIs({required Object reason}) {
    return 'Reason: $reason';
  }

  @override
  String get undone => 'Undone';

  @override
  String get today => 'Today';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get promptCopied => 'Copied. Now paste it into an AI of your choice.';

  @override
  String get maintenance => 'Maintenance';

  @override
  String get foodTotal => 'All food';

  @override
  String get urgentDays => 'Urgent (up to 3 days)';

  @override
  String get soonDays => 'Soon (4 to 7 days)';

  @override
  String get shoppingList => 'Shopping list';

  @override
  String tasksSoon({required Object n}) {
    return '$n in the next 7 days';
  }

  @override
  String get storageLocations => 'Storage locations';

  @override
  String get notLoaded => 'Not loaded';

  @override
  String get recipeIdeas => 'Recipe ideas';

  @override
  String get copyStockForAi => 'Copy stock for AI';

  @override
  String usedOne({required Object amount, required Object title}) {
    return 'Used $amount $title';
  }

  @override
  String savedForLater({required Object message}) {
    return '$message. Saved, will be sent later.';
  }

  @override
  String get filterAndSort => 'Filter and sort';

  @override
  String get noLocation => 'No storage location';

  @override
  String locations({required Object n}) {
    return '$n storage locations';
  }

  @override
  String filterExpiry({required Object rule}) {
    return 'Best before date: $rule';
  }

  @override
  String filterStored({required Object rule}) {
    return 'Stored: $rule';
  }

  @override
  String get removeFilter => 'Remove filter';

  @override
  String get nothingStored => 'Nothing in stock yet.';

  @override
  String get useOne => 'Use 1';

  @override
  String storedOn({required Object date}) {
    return 'stored on $date';
  }

  @override
  String get stillWaiting => 'still waiting';

  @override
  String get search => 'Search';

  @override
  String get chooseProduct => 'Choose product';

  @override
  String get newLocation => 'New storage location';

  @override
  String get locationCreated => 'Storage location created';

  @override
  String get renameLocation => 'Rename storage location';

  @override
  String get locationRenamed => 'Storage location renamed';

  @override
  String removeLocationQuestion({required Object name}) {
    return 'Remove storage location “$name”?';
  }

  @override
  String get removeLocationHint => 'Products stored there are kept.';

  @override
  String get remove => 'Remove';

  @override
  String get locationRemoved => 'Storage location removed';

  @override
  String get add => 'Add';

  @override
  String get noLocations => 'No storage locations yet.';

  @override
  String renameItem({required Object name}) {
    return 'Rename $name';
  }

  @override
  String removeItem({required Object name}) {
    return 'Remove $name';
  }

  @override
  String unexpectedError({required Object error}) {
    return 'Unexpected error: $error';
  }

  @override
  String get logInAnyway => 'Log in anyway';

  @override
  String get changeAddress => 'Change address';

  @override
  String get unknownUser => 'unknown';

  @override
  String get offlineOnlyOldAddress =>
      'You are not logged in at this address. Without a connection you can only continue with the previous one.';

  @override
  String version({required Object version}) {
    return 'Version $version';
  }

  @override
  String get stillLoggedIn =>
      'You are still logged in. As soon as the server is reachable, you can go on here. Storing and taking out also work without a connection.';

  @override
  String get reconnect => 'Reconnect';

  @override
  String get continueOffline => 'Continue without connection';

  @override
  String get logInAsOther => 'Log in as another user';

  @override
  String get username => 'Username';

  @override
  String get enterUsername => 'Please enter a username';

  @override
  String get password => 'Password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get showPassword => 'Show password';

  @override
  String get enterPassword => 'Please enter a password';

  @override
  String get logIn => 'Log in';

  @override
  String get enterName => 'Please enter a name';

  @override
  String upTo({required Object max, required Object min}) {
    return '$min to $max';
  }

  @override
  String get chooseDate => 'Please choose a date';

  @override
  String get nextDueDate => 'Next due date';

  @override
  String get lastDoneOn => 'Last done on';

  @override
  String removedMeanwhile({required Object name}) {
    return '“$name” was removed in the meantime.';
  }

  @override
  String created({required Object name}) {
    return '“$name” created.';
  }

  @override
  String savedItem({required Object name}) {
    return '“$name” saved.';
  }

  @override
  String unclearSave({required Object message}) {
    return '$message\nIt is not clear whether it arrived. You can save again.';
  }

  @override
  String get newTask => 'New task';

  @override
  String get editTask => 'Edit task';

  @override
  String get name => 'Name';

  @override
  String get taskExample => 'e.g. change water filter';

  @override
  String get noteOptional => 'Note (optional)';

  @override
  String get repeat => 'Repeat';

  @override
  String get repeatHint =>
      'After “Done”, the next due date is set automatically.';

  @override
  String get onceHint => 'One-time task, after “Done” it is finished.';

  @override
  String get lastDoneHint => 'Optional, only used to calculate the due date';

  @override
  String get removeDate => 'Remove date';

  @override
  String get noDueDate => 'None, the task is done';

  @override
  String get pleaseChoose => 'Please choose';

  @override
  String get calculateDueDate => 'Calculate the date from the interval';

  @override
  String get create => 'Create';

  @override
  String get save => 'Save';

  @override
  String get every => 'Every';

  @override
  String get done => 'Done';

  @override
  String get due => 'Due';

  @override
  String get dueSoon => 'Coming up';

  @override
  String get dueLater => 'Later';

  @override
  String get noTasks => 'No tasks yet.';

  @override
  String tasksHint({required Object app}) {
    return 'This is the place for everything that has to be done regularly, for example “change water filter, every 4 weeks”. After “Done”, $app calculates the next due date.';
  }

  @override
  String get tasksAdminsOnly => 'Only administrators can create them.';

  @override
  String get neverDone => 'never';

  @override
  String get whenDone => 'When was it done?';

  @override
  String takeBackQuestion({required Object date}) {
    return 'Undo the entry of $date?';
  }

  @override
  String get takeBackHint =>
      'After that, the previous due date applies again. If the due date has been changed by hand since then, it stays as it is.';

  @override
  String get takeBack => 'Undo entry';

  @override
  String removeTaskQuestion({required Object name}) {
    return 'Remove the task “$name”?';
  }

  @override
  String get removeTaskHint =>
      'It will no longer be listed under “Maintenance”. Its history is kept on the server.';

  @override
  String removed({required Object name}) {
    return '“$name” removed.';
  }

  @override
  String isBack({required Object name}) {
    return '“$name” is back.';
  }

  @override
  String stillRemoved({required Object message, required Object name}) {
    return '“$name” is still removed. $message';
  }

  @override
  String get task => 'Task';

  @override
  String get taskGone => 'This task no longer exists.';

  @override
  String get doneState => 'done';

  @override
  String get note => 'Note';

  @override
  String get once => 'once';

  @override
  String get lastDone => 'Last done';

  @override
  String get doneOtherDay => 'Done on another day';

  @override
  String get edit => 'Edit';

  @override
  String get entries => 'History';

  @override
  String get notOffline => 'Not available without a connection.';

  @override
  String get noEntry => 'No entry yet.';

  @override
  String lastTaskEntries({required Object n}) {
    return 'Only the last $n entries are shown here.';
  }

  @override
  String recordedAt({required Object time}) {
    return 'Entered $time';
  }

  @override
  String dueSinceDays({required Object n}) {
    return 'due for $n days';
  }

  @override
  String get dueSinceYesterday => 'due since yesterday';

  @override
  String get dueToday => 'due today';

  @override
  String get tomorrow => 'tomorrow';

  @override
  String inDays({required Object n}) {
    return 'in $n days';
  }

  @override
  String get doneToday => 'Done today';

  @override
  String get tryOnlineAgain =>
      'Please try again with a connection, it will not count twice.';

  @override
  String get unclearTask =>
      'It is not clear whether it arrived. A second attempt will not count twice.';

  @override
  String get merge => 'Merge';

  @override
  String mergeWhich({required Object product}) {
    return 'Which product belongs to “$product” and should be merged into it?';
  }

  @override
  String get mergeAfterwards => 'It can only be merged after that.';

  @override
  String get unclearMerge =>
      'It is not clear whether it worked. A second attempt will not count anything twice.';

  @override
  String get mergeQuestion => 'Make one product of these?';

  @override
  String get cannotUndo => 'This cannot be undone.';

  @override
  String get stays => 'Stays';

  @override
  String get goes => 'Goes away';

  @override
  String differentUnits({
    required Object source,
    required Object sourceUnit,
    required Object target,
    required Object targetUnit,
  }) {
    return 'Attention, different units: “$source” is counted in $sourceUnit, “$target” in $targetUnit. The numbers will simply be added anyway.';
  }

  @override
  String get mergeRest => 'The history and the barcodes are moved as well.';

  @override
  String get cancel => 'Cancel';

  @override
  String get leaveIt => 'Cancel';

  @override
  String mergeSize({required Object amount, required Object barcode}) {
    return 'The barcode $barcode is set to $amount per package there. If this is wrong, tap the right number.';
  }

  @override
  String remembersForBarcode({required Object app}) {
    return '$app remembers the number for this barcode.';
  }

  @override
  String barcodeSizeAfter({required Object barcode, required Object size}) {
    return 'Barcode $barcode: $size afterwards';
  }

  @override
  String get change => 'Change';

  @override
  String get mergeStockSame => 'The stock does not change.';

  @override
  String get ocrLab => 'OCR test lab';

  @override
  String get holdDateInFrame => 'Hold the best before date in the frame';

  @override
  String get confirmedDate => 'Confirmed date';

  @override
  String get readText => 'Text that was read';

  @override
  String get discardEntryQuestion => 'Discard entry?';

  @override
  String discardEntry({required Object entry}) {
    return '“$entry” will not be sent any more.';
  }

  @override
  String get discardTaken =>
      'It was already taken out on the server and will then not be put back with the new best before date.';

  @override
  String get discardMaybeSent =>
      'If the server has already received it, it stays booked there.';

  @override
  String get keep => 'Keep';

  @override
  String get discard => 'Discard';

  @override
  String openedTitle({required Object title}) {
    return '$title opened';
  }

  @override
  String markedTitle({required Object title}) {
    return '$title ticked off';
  }

  @override
  String unmarkedTitle({required Object title}) {
    return '$title open again';
  }

  @override
  String get noDate => 'no best before date';

  @override
  String bestBefore({required Object date}) {
    return 'best before $date';
  }

  @override
  String alreadyTaken({required num n}) {
    return '$n of them already taken out';
  }

  @override
  String get withOwnPhoto => 'with your own photo';

  @override
  String get withPublicPicture => 'with image from Open Food Facts';

  @override
  String bookedAt({required Object time}) {
    return 'made $time';
  }

  @override
  String get waitingEntries => 'Waiting entries';

  @override
  String get allSent => 'Everything has been sent, nothing is waiting.';

  @override
  String waitingForAddress({required Object server}) {
    return 'Waiting for the address $server. It will only be sent when this address is set again.';
  }

  @override
  String get sending => 'Synchronising …';

  @override
  String get sendNow => 'Send now';

  @override
  String refused({required Object error}) {
    return 'Refused: $error';
  }

  @override
  String willRetry({required Object error}) {
    return 'Will be tried again: $error';
  }

  @override
  String get waitsForRefused => 'Waiting for the refused entry before it';

  @override
  String get takenNotPutBack => 'Taken out, not put back yet';

  @override
  String get sendAgain => 'Send again';

  @override
  String get products => 'Products';

  @override
  String get removedProducts => 'Removed products';

  @override
  String get noProducts => 'No products yet.';

  @override
  String tooMuchListed({required Object amount}) {
    return '“Stock” lists $amount too many. Please correct this.';
  }

  @override
  String locationsNotLoaded({required Object message}) {
    return 'Storage locations not loaded: $message';
  }

  @override
  String get stockWrongUntilThen =>
      'Until then, the stock shown here is not correct.';

  @override
  String correctedChanged({required Object amount}) {
    return 'Stock corrected. Something else was booked in the meantime, it is now $amount.';
  }

  @override
  String correctedPackages({required Object amount}) {
    return 'The missing packages have been removed. $amount left.';
  }

  @override
  String correctedTo({required Object amount, required Object before}) {
    return 'Stock corrected: from $before to $amount.';
  }

  @override
  String stockNotUpdated({required Object error}) {
    return 'Stock not updated: $error';
  }

  @override
  String removeQuestion({required Object name}) {
    return 'Remove “$name”?';
  }

  @override
  String removeStillStored({required Object amount, required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '$amount are still in stock. They stay under “Stock” until they are used up.',
      one:
          '$amount is still in stock. It stays under “Stock” until it is used up.',
    );
    return 'Attention: $_temp0';
  }

  @override
  String get removeProductHint =>
      'The product disappears from the list of products. You can find it in the menu at the top right of that list under “Removed products” and restore it there.';

  @override
  String get productsAdminsOnly => 'Only administrators can change products.';

  @override
  String get barcodeUnknownThere =>
      'Open Food Facts does not know this barcode.';

  @override
  String get brand => 'Brand';

  @override
  String get category => 'Category';

  @override
  String get piecesPerPackage => 'Pieces per package';

  @override
  String get dataUpToDate => 'The data already matches Open Food Facts.';

  @override
  String get acceptedNotSaved => 'Accepted. Tap “Save” to keep the changes.';

  @override
  String get packageSizeHint =>
      'This quantity is suggested when storing, e.g. 10 for eggs.';

  @override
  String get editProduct => 'Edit product';

  @override
  String get removeProduct => 'Remove product';

  @override
  String currentStock({required Object stock}) {
    return 'Currently $stock';
  }

  @override
  String get correct => 'Correct';

  @override
  String get nameHint =>
      'Without the brand. It is shown before the name everywhere.';

  @override
  String get barcode => 'Barcode';

  @override
  String get updateData => 'Update data';

  @override
  String get saveBarcodeFirst =>
      'The barcode has been changed. Please save first, then update.';

  @override
  String get usualLocation => 'Usual storage location';

  @override
  String get usualLocationHint => 'Suggested when storing';

  @override
  String get none => 'None';

  @override
  String get mainBarcode => 'Main barcode';

  @override
  String get minimumStock => 'Minimum stock';

  @override
  String get minimumOff =>
      'Off: this product is never put on the shopping list.';

  @override
  String minimumOn({required Object n}) {
    return 'If there are fewer than $n, it is put on the shopping list.';
  }

  @override
  String get idealStock => 'Ideal stock';

  @override
  String idealHint({required Object n}) {
    return 'Buy more until there are $n again.';
  }

  @override
  String get publicData => 'Data from Open Food Facts';

  @override
  String get beforeEmpty => 'Empty so far';

  @override
  String before({required Object old}) {
    return 'So far: $old';
  }

  @override
  String get accept => 'Accept';

  @override
  String get barcodeTooShort => 'The barcode is too short.';

  @override
  String get addBarcode => 'Add barcode';

  @override
  String get holdBarcode => 'Point the camera at the barcode';

  @override
  String get orByHand => 'Or enter it by hand';

  @override
  String severalWhich({required Object n}) {
    return '$n barcodes in the picture. Which one belongs to it?';
  }

  @override
  String get scanAgain => 'Scan again';

  @override
  String get recipeSuggestions => 'Recipe suggestions';

  @override
  String get recipeNeedsHint =>
      'What you select here is added to the text that you copy on “Home” under “Recipe ideas”.';

  @override
  String get diet => 'Diet';

  @override
  String get allergies => 'Allergies, do not use';

  @override
  String get anythingElse => 'Anything missing?';

  @override
  String get addYourself => 'Add your own';

  @override
  String get otherNeedsExample => 'e.g. no coriander, little sugar';

  @override
  String get aiWarning =>
      'An AI can be wrong. If you have an allergy, always check the list of ingredients on the package.';

  @override
  String isBackShort({required Object name}) {
    return '$name is back';
  }

  @override
  String get noRemovedProducts => 'No removed products.';

  @override
  String get restore => 'Restore';

  @override
  String sentMeanwhile({required Object what}) {
    return '$what. Sent in the meantime.';
  }

  @override
  String get allWaitingSent => 'All waiting entries have been sent.';

  @override
  String confirmedStock({required Object n, required Object what}) {
    return '$what, now $n in stock';
  }

  @override
  String get unknownProduct => 'Unknown product';

  @override
  String get nameNotAvailable => 'Name not available';

  @override
  String get eanTooShort => 'The EAN is too short.';

  @override
  String get linkToProduct => 'Belongs to an existing product';

  @override
  String get cameraNoImage =>
      'The camera did not deliver an image. Please try again.';

  @override
  String photoNotRead({required Object error}) {
    return 'The photo could not be evaluated: $error';
  }

  @override
  String photoFailed({required Object error}) {
    return 'The photo did not work: $error';
  }

  @override
  String get bestBeforeDate => 'Best before date';

  @override
  String get missingRestore => 'restoring the product';

  @override
  String get missingName => 'product name';

  @override
  String get missingDate => 'best before date';

  @override
  String get missingSize => 'pieces per package';

  @override
  String get missingLocations => 'storage locations from the server';

  @override
  String get missingLocation => 'storage location';

  @override
  String inputKept({required Object message}) {
    return '$message Your input is still there.';
  }

  @override
  String get locationGone =>
      'The chosen storage location no longer exists. Please check and store again.';

  @override
  String storedDone({required Object n, required Object title}) {
    return '$n × $title stored';
  }

  @override
  String takenOutDone({required Object n, required Object title}) {
    return '$n × $title taken out';
  }

  @override
  String openedDone({required Object date, required Object title}) {
    return '$title opened, keeps until $date';
  }

  @override
  String get toStart => 'To the home page';

  @override
  String get startOver => 'Start over';

  @override
  String get store => 'Store';

  @override
  String get takeOut => 'Take out';

  @override
  String removedFromList({required Object name}) {
    return '“$name” was removed from the list of products.';
  }

  @override
  String get removedCannotStore =>
      'It can only be stored after an administrator has restored it.';

  @override
  String get removedCanTakeOut => 'You can take out what is left.';

  @override
  String severalBarcodes({required Object n}) {
    return '$n barcodes in the picture';
  }

  @override
  String get whichItem => 'Which item do you mean?';

  @override
  String get searchingName => 'Looking for the name …';

  @override
  String get holdDate => 'Hold the best before date in the middle of the frame';

  @override
  String get dateNearEdge => 'Move the date closer to the middle';

  @override
  String get dateSideways => 'Turn the package or the phone';

  @override
  String get dateHoldStill => 'Hold still';

  @override
  String get noDateYet =>
      'No date found yet. Turn on the light, change the distance or choose the date by hand.';

  @override
  String get takeDatePhoto => 'Read from photo';

  @override
  String get byHand => 'By hand';

  @override
  String get phoneCamera => 'Phone camera';

  @override
  String get withoutDate => 'No best before date';

  @override
  String get foundDate => 'Date found';

  @override
  String get monthOnly =>
      'Only month and year were read, so the last day is used. Is there also a day on the package? Then please take the picture again.';

  @override
  String yearAdded({required Object year}) {
    return 'No year was read, so $year was added. Is there a year on the package? Then please take the picture again.';
  }

  @override
  String get maybeMade =>
      'Could this be the production date? Then please take a picture of the best before date.';

  @override
  String get noDateFound => 'No date found.';

  @override
  String get retake => 'Take again';

  @override
  String get eanByHand => 'Enter EAN by hand';

  @override
  String get searchEan => 'Search for EAN';

  @override
  String get searchAgain => 'Search for product again';

  @override
  String get product => 'Product';

  @override
  String get productSuggested =>
      'New. Suggestion from Open Food Facts, please check';

  @override
  String get productNew => 'New product, please enter a name';

  @override
  String get productOffline =>
      'Please enter brand and name. If the server already knows the barcode, the existing product is used.';

  @override
  String get productOfflineCheck =>
      'Please check. If the server already knows the barcode, the existing product is used.';

  @override
  String get publicSearching =>
      'No connection to the server. The app is searching Open Food Facts …';

  @override
  String get publicFound =>
      'No connection to the server. The suggestion comes straight from Open Food Facts.';

  @override
  String get publicUnknown =>
      'No connection to the server. Open Food Facts does not know this barcode.';

  @override
  String get publicUnreachable =>
      'Neither the server nor Open Food Facts can be reached. Check Wi-Fi, VPN or mobile data.';

  @override
  String get retakeDate => 'Take the best before date again';

  @override
  String get storageLocation => 'Storage location';

  @override
  String get noneAvailable => 'None available';

  @override
  String get reloadLocations => 'Load storage locations again';

  @override
  String get addLocation => 'Add storage location';

  @override
  String get productPicture => 'Product image';

  @override
  String get ownPhoto => 'Your own photo';

  @override
  String get publicPicture => 'Image from Open Food Facts';

  @override
  String get takePhoto => 'Take photo';

  @override
  String get noPictureChoice => 'No image';

  @override
  String get offlineTakeOutOnly =>
      'Without a connection, only items that are known on the phone can be taken out.';

  @override
  String get notInStock => 'This product is not in stock at the moment.';

  @override
  String get nextProduct => 'Next product';

  @override
  String get takeFirst => 'Take out first';

  @override
  String get takeFromThis => 'Take from this package';

  @override
  String get chooseOtherPackage => 'Choose another package';

  @override
  String get packageLess => '− package';

  @override
  String get packageMore => '+ package';

  @override
  String piecesPerPackageIs({required Object n}) {
    return 'Pieces per package: $n';
  }

  @override
  String rememberedSize({required Object size}) {
    return 'Remembered so far: $size.';
  }

  @override
  String sizeInName({required Object amount}) {
    return 'The name says $amount. Is that the content of one package?';
  }

  @override
  String acceptNumber({required Object n}) {
    return 'Accept $n';
  }

  @override
  String get quantity => 'Quantity';

  @override
  String stillMissing({required Object what}) {
    return 'Still missing: $what';
  }

  @override
  String storePieces({required Object amount}) {
    return 'Store $amount';
  }

  @override
  String get opened => 'Opened';

  @override
  String get addressSaved => 'Address saved';

  @override
  String get loggedIn => 'Logged in';

  @override
  String loggedInAs({required Object name}) {
    return 'Logged in as $name';
  }

  @override
  String get userNotLoaded => 'User not loaded';

  @override
  String get historyHint => 'Who changed what and when';

  @override
  String get users => 'Users';

  @override
  String get usersHint => 'Create, block, password and rights';

  @override
  String get settings => 'Settings';

  @override
  String get productsHint =>
      'Everything that has ever been scanned, even without stock';

  @override
  String get recipeNeedsEmpty => 'Enter diet and allergies';

  @override
  String get maintenanceTasks => 'Maintenance tasks';

  @override
  String get maintenanceHint =>
      'For example changing filters. What is due is shown on “Home”.';

  @override
  String get server => 'Server';

  @override
  String get saveAddress => 'Save address';

  @override
  String get appearance => 'Appearance';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get showOcr => 'Show raw OCR text';

  @override
  String get showOcrHint =>
      'Shows what is read when scanning the best before date.';

  @override
  String get ocrLabHint =>
      'Try out reading best before dates without storing anything.';

  @override
  String get logOutHint => 'You will return to the login page.';

  @override
  String get logOutQuestion => 'Log out?';

  @override
  String get logOut => 'Log out';

  @override
  String get shoppingEmpty =>
      'Nothing to buy. Products appear here as soon as they fall below their minimum stock. You can set the minimum stock under “Options → Products”.';

  @override
  String get roleAdmin => 'Administrator';

  @override
  String get roleUser => 'User';

  @override
  String userCanLogIn({required Object name}) {
    return '$name can log in now';
  }

  @override
  String get thisIsYou =>
      'This is you. Only another administrator can block you or change your rights.';

  @override
  String get newPassword => 'New password';

  @override
  String get newPasswordLogsOut => 'Ends the login on all devices';

  @override
  String get newPasswordNextLogin => 'Applies from the next login';

  @override
  String get revokeAdmin => 'Remove administrator rights';

  @override
  String get revokeAdminHint => 'Can still store and use products';

  @override
  String get makeAdmin => 'Make administrator';

  @override
  String get makeAdminHint => 'Can then also manage users and products';

  @override
  String get block => 'Block';

  @override
  String get blockHint => 'Loses access immediately';

  @override
  String get unblock => 'Unblock';

  @override
  String get unblockHint => 'Can log in again';

  @override
  String get ownPasswordSaved =>
      'New password saved. Please log in again with it.';

  @override
  String passwordSaved({required Object name}) {
    return 'New password for $name saved';
  }

  @override
  String makeAdminQuestion({required Object name}) {
    return 'Make $name an administrator?';
  }

  @override
  String get makeAdminWarning =>
      'Administrators can do everything, including blocking other users and changing their passwords.';

  @override
  String get giveRights => 'Give rights';

  @override
  String blockQuestion({required Object name}) {
    return 'Block $name?';
  }

  @override
  String get blockWarning =>
      'The login ends on all devices. Everything entered is kept, and unblocking is possible at any time.';

  @override
  String get newUser => 'New user';

  @override
  String userYou({required Object name}) {
    return '$name (you)';
  }

  @override
  String get saveAnyway => 'Save anyway';

  @override
  String unclearPassword({required Object message}) {
    return '$message\nIt is not clear whether the new password already applies.';
  }

  @override
  String newPasswordFor({required Object name}) {
    return 'New password for $name';
  }

  @override
  String get ownPasswordHint =>
      'After that you have to log in again with the new password, also on this phone. Waiting entries are kept.';

  @override
  String passwordHint({required Object name}) {
    return 'After that, $name has to log in again on all devices.';
  }

  @override
  String get usernameRules =>
      'At least 3 characters: letters a to z, digits, dot, _ and -';

  @override
  String atLeast({required Object n}) {
    return 'At least $n characters';
  }

  @override
  String atLeastSoFar({required Object count, required Object n}) {
    return 'At least $n characters, $count so far';
  }

  @override
  String atMost({required Object n}) {
    return 'At most $n characters';
  }

  @override
  String get adminHint => 'Can also manage users and products';

  @override
  String barcodeAt({required Object barcode, required Object position}) {
    return 'Barcode $position, $barcode';
  }

  @override
  String get cameraDenied =>
      'Without camera permission, you can only enter things by hand.';

  @override
  String get openSettings => 'Open settings';

  @override
  String get restartCamera => 'Restart camera';

  @override
  String get tapBarcode => 'Tap a barcode or hold it in the middle';

  @override
  String get tapOrHold => 'Hold briefly or tap another one';

  @override
  String get zoom => 'Zoom';

  @override
  String get lightOff => 'Light off';

  @override
  String get lightOn => 'Light on';

  @override
  String get stockReloaded =>
      'The stock has been reloaded. Please check your input again.';

  @override
  String get unclearCorrection =>
      'It is not clear whether the correction arrived. “Try again” will not count it twice.';

  @override
  String stockChange({
    required Object after,
    required Object before,
    required Object n,
  }) {
    return 'From $before to $after, that is $n';
  }

  @override
  String get correctStock => 'Correct stock';

  @override
  String howMuchReally({required Object name}) {
    return 'How much $name is really there?';
  }

  @override
  String sameButListed({required Object app, required Object listed}) {
    return 'This is what $app already has, but “Stock” still lists $listed.';
  }

  @override
  String sameStock({required Object app}) {
    return 'This is what $app already has.';
  }

  @override
  String get reason => 'Reason';

  @override
  String get tryAgain => 'Try again';

  @override
  String get whichMissingOne => 'Which one is missing?';

  @override
  String whichMissing({required Object n}) {
    return 'Which $n are missing?';
  }

  @override
  String chosenOf({required Object all, required Object n}) {
    return 'Selected: $n of $all';
  }

  @override
  String get discardChanges => 'Discard changes?';

  @override
  String get keepEditing => 'Keep editing';

  @override
  String get notProtected => 'Connection is not protected';

  @override
  String notProtectedText({required Object address}) {
    return '$address is not in your home network. Username and password are sent unencrypted over the internet, others could read them.\n\nIf the server supports https, enter the address with “https://” at the beginning.';
  }

  @override
  String get whichPackage => 'From which package?';

  @override
  String get firstToExpire => 'The one that expires first';

  @override
  String get standard => 'Default';

  @override
  String get waitingForServer => 'still waiting for the server';

  @override
  String remembersForProduct({required Object app}) {
    return '$app remembers the number for this product.';
  }

  @override
  String get howManyInPackage => 'How many pieces are in one package?';

  @override
  String get otherNumber => 'Other number';

  @override
  String get ok => 'OK';

  @override
  String get alreadyTakenQuestion => 'Was something already taken out?';

  @override
  String get yesNothingLeft => 'Yes, nothing is left';

  @override
  String get productOpened => 'Product opened';

  @override
  String get howLongOpened =>
      'How many days does the product keep after opening?';

  @override
  String get cannotKeepLonger =>
      'Opening a product cannot make it keep longer.';

  @override
  String newDate({required Object date}) {
    return 'New best before date: $date';
  }

  @override
  String get less => 'Less';

  @override
  String get enterNumber => 'Enter a number';

  @override
  String get more => 'More';

  @override
  String sizeFromPublic({required Object amount}) {
    return '$amount, according to Open Food Facts';
  }

  @override
  String get otherSize => 'Other';

  @override
  String sizeSuggested({required Object n}) {
    return 'According to Open Food Facts there are $n. Please tap the right number.';
  }

  @override
  String barcodeAlreadyHere({required Object barcode}) {
    return 'This product already has the barcode $barcode.';
  }

  @override
  String addBarcodeHint({required Object barcode}) {
    return 'The barcode $barcode will then belong to this product.';
  }

  @override
  String barcodeAdded({required Object barcode, required Object size}) {
    return 'Barcode $barcode added, $size.';
  }

  @override
  String sameProduct({required Object message}) {
    return '$message. Is this the same product?';
  }

  @override
  String mergedHere({required Object amount, required Object product}) {
    return '“$product” is now part of this product. There are $amount in stock.';
  }

  @override
  String remembersForOneBarcode({
    required Object app,
    required Object barcode,
  }) {
    return '$app remembers the number for the barcode $barcode.';
  }

  @override
  String get removeBarcodeQuestion => 'Remove barcode?';

  @override
  String removeBarcodeHint({required Object barcode}) {
    return 'The next time it is scanned, $barcode will be unknown again. The stock does not change.';
  }

  @override
  String barcodeRemoved({required Object barcode}) {
    return 'Barcode $barcode removed.';
  }

  @override
  String get noBarcodeYet => 'None yet';

  @override
  String get barcodes => 'Barcodes';

  @override
  String get furtherBarcodes => 'More';

  @override
  String get noBarcode => 'This product has no barcode.';

  @override
  String get mergeWithOther => 'Merge with another product';

  @override
  String changeBarcode({required Object barcode}) {
    return 'Change barcode $barcode';
  }

  @override
  String get changeSize => 'Change package size';

  @override
  String cameraNotOpening({required Object error}) {
    return 'The camera cannot be opened: $error';
  }

  @override
  String photoNotReadable({required Object error}) {
    return 'The photo cannot be read: $error';
  }

  @override
  String get searchingPicture => 'The server is searching Open Food Facts …';

  @override
  String get noPublicPicture => 'Open Food Facts has no image of this product.';

  @override
  String get fetchingPicture =>
      'The server is fetching the image. This takes up to 20 seconds.';

  @override
  String get pictureAccepted => 'Image accepted.';

  @override
  String get takeThisPicture => 'Use this image?';

  @override
  String get pictureReplaced => 'The current image will be lost.';

  @override
  String get replace => 'Replace';

  @override
  String get cameraOpening => 'Opening the camera …';

  @override
  String get photoUploading => 'Uploading the photo …';

  @override
  String get photoSaved => 'Photo saved.';

  @override
  String get removePictureQuestion => 'Remove image?';

  @override
  String get removePictureHint => 'The image will be deleted on the server.';

  @override
  String get pictureRemoving => 'Removing the image …';

  @override
  String get pictureRemoved => 'Image removed.';

  @override
  String get uploadAgain => 'Upload photo again';

  @override
  String get removePicture => 'Remove image';

  @override
  String get cropPicture => 'Crop image';

  @override
  String get crop => 'Crop';

  @override
  String get cropHint =>
      'Drag the corners or edges until only the product is left.';

  @override
  String get wholePicture => 'Whole image';

  @override
  String get cropFailed => 'The image could not be cropped.';

  @override
  String get fetchPicture => 'Get image from Open Food Facts';

  @override
  String get pictureLoading => 'Loading image …';

  @override
  String get pictureNotShown =>
      'The image cannot be shown right now. You can still use it, the server will fetch it itself.';

  @override
  String get loadAgain => 'Load again';

  @override
  String address({required Object app}) {
    return '$app address';
  }

  @override
  String get checking => 'Checking …';

  @override
  String get checkConnection => 'Check connection';

  @override
  String get expiryDate => 'Best before date';

  @override
  String get sortBy => 'Sort by';

  @override
  String get reset => 'Reset';

  @override
  String get choosePeriod => 'Choose period';

  @override
  String notCurrent({required Object error}) {
    return 'Not up to date: $error';
  }

  @override
  String expiredDays({required Object n}) {
    return 'expired $n days ago';
  }

  @override
  String get expiredYesterday => 'expired yesterday';

  @override
  String get expiresToday => 'expires today';

  @override
  String get openWaiting =>
      'Tap the waiting entries on the home page to sort this out.';

  @override
  String refusedCount({required num n}) {
    return '$n refused, please have a look';
  }

  @override
  String get tapToView => 'Tap to view';

  @override
  String get sendingFailed =>
      'There was an error while sending. It will be tried again.';

  @override
  String offlineAsOf({required Object time}) {
    return 'No connection. As of $time.';
  }

  @override
  String get discardPictures => 'Discard images?';

  @override
  String get discardPicturesHint =>
      'Everything stays stored, only the images will not be sent any more.';

  @override
  String get continueWithoutPicture => 'Continue without image';

  @override
  String get sendPictureAgain => 'Send image again';

  @override
  String picturesForAddress({required Object server}) {
    return 'Product images are waiting for the address $server. They will only be sent when this address is set again.';
  }

  @override
  String get discardPicturesButton => 'Discard images';
}
