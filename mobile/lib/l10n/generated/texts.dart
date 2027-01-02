import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'texts_de.dart';
import 'texts_en.dart';
import 'texts_es.dart';
import 'texts_fr.dart';
import 'texts_it.dart';
import 'texts_ja.dart';
import 'texts_ko.dart';
import 'texts_nl.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of Texts
/// returned by `Texts.of(context)`.
///
/// Applications need to include `Texts.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/texts.dart';
///
/// return MaterialApp(
///   localizationsDelegates: Texts.localizationsDelegates,
///   supportedLocales: Texts.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the Texts.supportedLocales
/// property.
abstract class Texts {
  Texts(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static Texts of(BuildContext context) {
    return Localizations.of<Texts>(context, Texts)!;
  }

  static const LocalizationsDelegate<Texts> delegate = _TextsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('it'),
    Locale('ja'),
    Locale('ko'),
    Locale('nl'),
  ];

  /// No description provided for @languageName.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageName;

  /// No description provided for @languageFlag.
  ///
  /// In en, this message translates to:
  /// **'🇬🇧'**
  String get languageFlag;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageOfPhone.
  ///
  /// In en, this message translates to:
  /// **'Same as phone'**
  String get languageOfPhone;

  /// No description provided for @date.
  ///
  /// In en, this message translates to:
  /// **'{d} {m, select, 1{Jan} 2{Feb} 3{Mar} 4{Apr} 5{May} 6{Jun} 7{Jul} 8{Aug} 9{Sep} 10{Oct} 11{Nov} other{Dec}} {yyyy}'**
  String date({
    required Object d,
    required Object dd,
    required String m,
    required Object mm,
    required Object yyyy,
  });

  /// No description provided for @dayAndTime.
  ///
  /// In en, this message translates to:
  /// **'{day}, {time}'**
  String dayAndTime({required Object day, required Object time});

  /// No description provided for @pieces.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{{n} pc} other{{n} pcs}}'**
  String pieces({required num n});

  /// No description provided for @piecesUnit.
  ///
  /// In en, this message translates to:
  /// **'pieces'**
  String get piecesUnit;

  /// No description provided for @amountOf.
  ///
  /// In en, this message translates to:
  /// **'{part} of {amount}'**
  String amountOf({required Object amount, required Object part});

  /// No description provided for @inStockAmount.
  ///
  /// In en, this message translates to:
  /// **'{amount} in stock'**
  String inStockAmount({required Object amount});

  /// No description provided for @packages.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{{n} package} other{{n} packages}}'**
  String packages({required num n});

  /// No description provided for @packagesExact.
  ///
  /// In en, this message translates to:
  /// **'{packages} = {total}'**
  String packagesExact({required Object packages, required Object total});

  /// No description provided for @packagesAndRest.
  ///
  /// In en, this message translates to:
  /// **'{packages} and {rest} = {total}'**
  String packagesAndRest({
    required Object packages,
    required Object rest,
    required Object total,
  });

  /// No description provided for @left.
  ///
  /// In en, this message translates to:
  /// **'left'**
  String get left;

  /// No description provided for @right.
  ///
  /// In en, this message translates to:
  /// **'right'**
  String get right;

  /// No description provided for @top.
  ///
  /// In en, this message translates to:
  /// **'top'**
  String get top;

  /// No description provided for @bottom.
  ///
  /// In en, this message translates to:
  /// **'bottom'**
  String get bottom;

  /// No description provided for @nthFromLeft.
  ///
  /// In en, this message translates to:
  /// **'no. {n} from the left'**
  String nthFromLeft({required Object n});

  /// No description provided for @nthFromTop.
  ///
  /// In en, this message translates to:
  /// **'no. {n} from the top'**
  String nthFromTop({required Object n});

  /// No description provided for @mergeUnclear.
  ///
  /// In en, this message translates to:
  /// **'“{source}” no longer exists. It is not clear whether it was merged into “{target}”. There are now {amount} in stock there.'**
  String mergeUnclear({
    required Object amount,
    required Object source,
    required Object target,
  });

  /// No description provided for @mergeFailed.
  ///
  /// In en, this message translates to:
  /// **'“{source}” no longer exists. It was not merged into “{target}”.'**
  String mergeFailed({required Object source, required Object target});

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @expired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get expired;

  /// No description provided for @urgent.
  ///
  /// In en, this message translates to:
  /// **'Urgent'**
  String get urgent;

  /// No description provided for @soon.
  ///
  /// In en, this message translates to:
  /// **'Soon'**
  String get soon;

  /// No description provided for @nothingExpiring.
  ///
  /// In en, this message translates to:
  /// **'Nothing expires in the next 14 days.'**
  String get nothingExpiring;

  /// No description provided for @nothingExpired.
  ///
  /// In en, this message translates to:
  /// **'Nothing has expired.'**
  String get nothingExpired;

  /// No description provided for @nothingUrgent.
  ///
  /// In en, this message translates to:
  /// **'Nothing expires today or in the next 3 days.'**
  String get nothingUrgent;

  /// No description provided for @nothingSoon.
  ///
  /// In en, this message translates to:
  /// **'Nothing expires in 4 to 7 days.'**
  String get nothingSoon;

  /// No description provided for @undoTakeOutBy.
  ///
  /// In en, this message translates to:
  /// **'{title}: the stock goes up by {amount}. Best before date and storage location stay as they were.'**
  String undoTakeOutBy({required Object amount, required Object title});

  /// No description provided for @undoTakeOutTo.
  ///
  /// In en, this message translates to:
  /// **'{title}: the stock goes up from {before} to {amount}. Best before date and storage location stay as they were.'**
  String undoTakeOutTo({
    required Object amount,
    required Object before,
    required Object title,
  });

  /// No description provided for @putBackDone.
  ///
  /// In en, this message translates to:
  /// **'{title} put back. Stock: {amount}'**
  String putBackDone({required Object amount, required Object title});

  /// No description provided for @assignBarcode.
  ///
  /// In en, this message translates to:
  /// **'Assign barcode'**
  String get assignBarcode;

  /// No description provided for @assignBarcodeQuestion.
  ///
  /// In en, this message translates to:
  /// **'Assign barcode?'**
  String get assignBarcodeQuestion;

  /// No description provided for @assign.
  ///
  /// In en, this message translates to:
  /// **'Assign'**
  String get assign;

  /// No description provided for @assignBarcodeTo.
  ///
  /// In en, this message translates to:
  /// **'The barcode {barcode} will then belong to “{product}”.'**
  String assignBarcodeTo({required Object barcode, required Object product});

  /// No description provided for @assignBarcodeToSize.
  ///
  /// In en, this message translates to:
  /// **'The barcode {barcode} will then belong to “{product}”, {size}.'**
  String assignBarcodeToSize({
    required Object barcode,
    required Object product,
    required Object size,
  });

  /// No description provided for @entriesStillWaiting.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{{n} entry is still waiting} other{{n} entries are still waiting}}'**
  String entriesStillWaiting({required num n});

  /// No description provided for @entriesOfOthers.
  ///
  /// In en, this message translates to:
  /// **'Made by: {names}. After logging in, {n, plural, one{it} other{they}} will be sent under the name “{name}”.\n\nIf you do not want this, log in with the right name first.'**
  String entriesOfOthers({
    required num n,
    required Object name,
    required Object names,
  });

  /// No description provided for @dateBy.
  ///
  /// In en, this message translates to:
  /// **'{date} by {who}'**
  String dateBy({required Object date, required Object who});

  /// No description provided for @taskDone.
  ///
  /// In en, this message translates to:
  /// **'“{name}” is done.'**
  String taskDone({required Object name});

  /// No description provided for @taskDoneNext.
  ///
  /// In en, this message translates to:
  /// **'“{name}” is done. Next time on {date}.'**
  String taskDoneNext({required Object date, required Object name});

  /// No description provided for @taskOpen.
  ///
  /// In en, this message translates to:
  /// **'“{name}” is open again.'**
  String taskOpen({required Object name});

  /// No description provided for @taskOpenDue.
  ///
  /// In en, this message translates to:
  /// **'“{name}” is open again, due on {date}.'**
  String taskOpenDue({required Object date, required Object name});

  /// No description provided for @daysWord.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{day} other{days}}'**
  String daysWord({required num n});

  /// No description provided for @weeksWord.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{week} other{weeks}}'**
  String weeksWord({required num n});

  /// No description provided for @monthsWord.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{month} other{months}}'**
  String monthsWord({required num n});

  /// No description provided for @yearsWord.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{year} other{years}}'**
  String yearsWord({required num n});

  /// No description provided for @everyDays.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{every day} other{every {n} days}}'**
  String everyDays({required num n});

  /// No description provided for @everyWeeks.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{every week} other{every {n} weeks}}'**
  String everyWeeks({required num n});

  /// No description provided for @everyMonths.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{every month} other{every {n} months}}'**
  String everyMonths({required num n});

  /// No description provided for @everyYears.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{every year} other{every {n} years}}'**
  String everyYears({required num n});

  /// No description provided for @removedWithStock.
  ///
  /// In en, this message translates to:
  /// **'Removed, {stock}'**
  String removedWithStock({required Object stock});

  /// No description provided for @minimumIs.
  ///
  /// In en, this message translates to:
  /// **'Minimum stock {n}'**
  String minimumIs({required Object n});

  /// No description provided for @idealIs.
  ///
  /// In en, this message translates to:
  /// **'Ideal stock {n}'**
  String idealIs({required Object n});

  /// No description provided for @mergeLosesOne.
  ///
  /// In en, this message translates to:
  /// **'{what} of “{product}” is dropped.'**
  String mergeLosesOne({required Object product, required Object what});

  /// No description provided for @mergeLosesBoth.
  ///
  /// In en, this message translates to:
  /// **'{minimum} and {ideal} of “{product}” are dropped.'**
  String mergeLosesBoth({
    required Object ideal,
    required Object minimum,
    required Object product,
  });

  /// No description provided for @mergeStockLess.
  ///
  /// In en, this message translates to:
  /// **'{amount} more taken out than stored there, the stock will then be {after}.'**
  String mergeStockLess({required Object after, required Object amount});

  /// No description provided for @mergeStockMore.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{{amount} is added} other{{amount} are added}}, the stock will then be {after}. If a six-pack counts as 1 there, it stays that way. You can change the quantity afterwards with “Correct”.'**
  String mergeStockMore({
    required Object after,
    required Object amount,
    required num n,
  });

  /// No description provided for @storeTitle.
  ///
  /// In en, this message translates to:
  /// **'Store {n} × {title}'**
  String storeTitle({required Object n, required Object title});

  /// No description provided for @takeOutTitle.
  ///
  /// In en, this message translates to:
  /// **'Take out {n} × {title}'**
  String takeOutTitle({required Object n, required Object title});

  /// No description provided for @fromPackage.
  ///
  /// In en, this message translates to:
  /// **'from the package {package}'**
  String fromPackage({required Object package});

  /// No description provided for @packageNumber.
  ///
  /// In en, this message translates to:
  /// **'no. {n}'**
  String packageNumber({required Object n});

  /// No description provided for @stillListed.
  ///
  /// In en, this message translates to:
  /// **'“Stock” still lists {amount}. {app} does not know which of these packages are missing.'**
  String stillListed({required Object amount, required Object app});

  /// No description provided for @stillListedFix.
  ///
  /// In en, this message translates to:
  /// **'You can remove them with “Correct”.'**
  String get stillListedFix;

  /// No description provided for @packageNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'The chosen package is no longer available.'**
  String get packageNotAvailable;

  /// No description provided for @firstAgain.
  ///
  /// In en, this message translates to:
  /// **'The one that expires first is used again.'**
  String get firstAgain;

  /// No description provided for @openedHalf.
  ///
  /// In en, this message translates to:
  /// **'1 × {title} was taken out, but not put back with the new best before date yet: {error} You can find it in the waiting entries.'**
  String openedHalf({required Object error, required Object title});

  /// No description provided for @queuedLater.
  ///
  /// In en, this message translates to:
  /// **'Saved on the phone, will be sent later.'**
  String get queuedLater;

  /// No description provided for @queuedBehindRefused.
  ///
  /// In en, this message translates to:
  /// **'Saved on the phone, will be sent after the refused entry before it.'**
  String get queuedBehindRefused;

  /// No description provided for @productKnown.
  ///
  /// In en, this message translates to:
  /// **'Known, currently {n} in stock'**
  String productKnown({required Object n});

  /// No description provided for @productRemoved.
  ///
  /// In en, this message translates to:
  /// **'Removed, currently {n} in stock'**
  String productRemoved({required Object n});

  /// No description provided for @isAdminNow.
  ///
  /// In en, this message translates to:
  /// **'{name} is now an administrator'**
  String isAdminNow({required Object name});

  /// No description provided for @isUserNow.
  ///
  /// In en, this message translates to:
  /// **'{name} is now a normal user'**
  String isUserNow({required Object name});

  /// No description provided for @isUnblocked.
  ///
  /// In en, this message translates to:
  /// **'{name} is unblocked'**
  String isUnblocked({required Object name});

  /// No description provided for @isBlocked.
  ///
  /// In en, this message translates to:
  /// **'{name} is blocked'**
  String isBlocked({required Object name});

  /// No description provided for @blocked.
  ///
  /// In en, this message translates to:
  /// **'blocked'**
  String get blocked;

  /// No description provided for @reasonCounted.
  ///
  /// In en, this message translates to:
  /// **'Counted again'**
  String get reasonCounted;

  /// No description provided for @reasonThrownAway.
  ///
  /// In en, this message translates to:
  /// **'Thrown away'**
  String get reasonThrownAway;

  /// No description provided for @reasonGivenAway.
  ///
  /// In en, this message translates to:
  /// **'Given away'**
  String get reasonGivenAway;

  /// No description provided for @changeLess.
  ///
  /// In en, this message translates to:
  /// **'{change} less.'**
  String changeLess({required Object change});

  /// No description provided for @changeMoreListed.
  ///
  /// In en, this message translates to:
  /// **'{change} more. “Stock” still lists {listed}.'**
  String changeMoreListed({required Object change, required Object listed});

  /// No description provided for @changeMore.
  ///
  /// In en, this message translates to:
  /// **'{change} more, without a best before date.'**
  String changeMore({required Object change});

  /// No description provided for @takenFromThis.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{{amount} was already taken out earlier. Was it} other{{amount} were already taken out earlier. Were they}} from this package?'**
  String takenFromThis({required Object amount, required num n});

  /// No description provided for @takenFromThese.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{{amount} was already taken out earlier. Was it} other{{amount} were already taken out earlier. Were they}} from these {quantity}?'**
  String takenFromThese({
    required Object amount,
    required num n,
    required Object quantity,
  });

  /// No description provided for @takenMore.
  ///
  /// In en, this message translates to:
  /// **'With “Yes”, all of this is already used up and {amount} are still missing.'**
  String takenMore({required Object amount});

  /// No description provided for @noThereAre.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{No, there is {n}} other{No, there are {n}}}'**
  String noThereAre({required num n});

  /// No description provided for @yesLeft.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{Yes, then there is {n} left} other{Yes, then there are {n} left}}'**
  String yesLeft({required num n});

  /// No description provided for @perPackage.
  ///
  /// In en, this message translates to:
  /// **'{amount} per package'**
  String perPackage({required Object amount});

  /// No description provided for @barcodeSize.
  ///
  /// In en, this message translates to:
  /// **'Barcode {barcode}: {size}.'**
  String barcodeSize({required Object barcode, required Object size});

  /// No description provided for @sizeNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Only the package size {n} has not been saved yet: {error}\nYou can change it above at the barcode {barcode}.'**
  String sizeNotSaved({
    required Object barcode,
    required Object error,
    required Object n,
  });

  /// No description provided for @barcodesSame.
  ///
  /// In en, this message translates to:
  /// **'{n} barcodes with {amount} each'**
  String barcodesSame({required Object amount, required Object n});

  /// No description provided for @barcodesDifferent.
  ///
  /// In en, this message translates to:
  /// **'{n} barcodes with {first} and {last}'**
  String barcodesDifferent({
    required Object first,
    required Object last,
    required Object n,
  });

  /// No description provided for @barcodeAndMore.
  ///
  /// In en, this message translates to:
  /// **'{barcode} and {n} more'**
  String barcodeAndMore({required Object barcode, required num n});

  /// No description provided for @showProducts.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{Show {n} product} other{Show {n} products}}'**
  String showProducts({required num n});

  /// No description provided for @nextDays.
  ///
  /// In en, this message translates to:
  /// **'Next {n} days'**
  String nextDays({required Object n});

  /// No description provided for @lastDays.
  ///
  /// In en, this message translates to:
  /// **'Last {n} days'**
  String lastDays({required Object n});

  /// No description provided for @olderThanDays.
  ///
  /// In en, this message translates to:
  /// **'More than {n} days ago'**
  String olderThanDays({required Object n});

  /// No description provided for @lastStored.
  ///
  /// In en, this message translates to:
  /// **'Stored last'**
  String get lastStored;

  /// No description provided for @daysLeft.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{{n} day left} other{{n} days left}}'**
  String daysLeft({required num n});

  /// No description provided for @entriesKept.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{{n} entry is still waiting on this phone. It is kept.} other{{n} entries are still waiting on this phone. They are kept.}}'**
  String entriesKept({required num n});

  /// No description provided for @entriesNotSentHere.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{{n} entry for this product has} other{{n} entries for this product have}} not reached the server yet.'**
  String entriesNotSentHere({required num n});

  /// No description provided for @entriesNotSent.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{{n} entry for “{product}” has} other{{n} entries for “{product}” have}} not reached the server yet.'**
  String entriesNotSent({required num n, required Object product});

  /// No description provided for @sentWhenReachable.
  ///
  /// In en, this message translates to:
  /// **'Will be sent as soon as the server is reachable'**
  String sentWhenReachable({required num n});

  /// No description provided for @entriesElsewhere.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{{n} entry} other{{n} entries}} for another server address'**
  String entriesElsewhere({required num n});

  /// No description provided for @entriesWaiting.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{{n} entry waiting} other{{n} entries waiting}}'**
  String entriesWaiting({required num n});

  /// No description provided for @todayInText.
  ///
  /// In en, this message translates to:
  /// **'today'**
  String get todayInText;

  /// No description provided for @picturesWaiting.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{{n} product image will be saved as soon as the server is reachable.} other{{n} product images will be saved as soon as the server is reachable.}}'**
  String picturesWaiting({required num n});

  /// No description provided for @pictureMissing.
  ///
  /// In en, this message translates to:
  /// **'“{product}” is stored, but the image is missing: {error} You can also add it later under “Options → Products”.'**
  String pictureMissing({required Object error, required Object product});

  /// No description provided for @vegetarian.
  ///
  /// In en, this message translates to:
  /// **'Vegetarian'**
  String get vegetarian;

  /// No description provided for @vegan.
  ///
  /// In en, this message translates to:
  /// **'Vegan'**
  String get vegan;

  /// No description provided for @glutenFree.
  ///
  /// In en, this message translates to:
  /// **'Gluten-free'**
  String get glutenFree;

  /// No description provided for @lactoseFree.
  ///
  /// In en, this message translates to:
  /// **'Lactose-free'**
  String get lactoseFree;

  /// No description provided for @nuts.
  ///
  /// In en, this message translates to:
  /// **'Nuts'**
  String get nuts;

  /// No description provided for @peanuts.
  ///
  /// In en, this message translates to:
  /// **'Peanuts'**
  String get peanuts;

  /// No description provided for @milk.
  ///
  /// In en, this message translates to:
  /// **'Milk'**
  String get milk;

  /// No description provided for @eggs.
  ///
  /// In en, this message translates to:
  /// **'Eggs'**
  String get eggs;

  /// No description provided for @soy.
  ///
  /// In en, this message translates to:
  /// **'Soy'**
  String get soy;

  /// No description provided for @fish.
  ///
  /// In en, this message translates to:
  /// **'Fish'**
  String get fish;

  /// No description provided for @crustaceans.
  ///
  /// In en, this message translates to:
  /// **'Crustaceans'**
  String get crustaceans;

  /// No description provided for @molluscs.
  ///
  /// In en, this message translates to:
  /// **'Molluscs'**
  String get molluscs;

  /// No description provided for @celery.
  ///
  /// In en, this message translates to:
  /// **'Celery'**
  String get celery;

  /// No description provided for @mustard.
  ///
  /// In en, this message translates to:
  /// **'Mustard'**
  String get mustard;

  /// No description provided for @sesame.
  ///
  /// In en, this message translates to:
  /// **'Sesame'**
  String get sesame;

  /// No description provided for @lupin.
  ///
  /// In en, this message translates to:
  /// **'Lupin'**
  String get lupin;

  /// No description provided for @sulphites.
  ///
  /// In en, this message translates to:
  /// **'Sulphites'**
  String get sulphites;

  /// No description provided for @gluten.
  ///
  /// In en, this message translates to:
  /// **'Gluten'**
  String get gluten;

  /// No description provided for @without.
  ///
  /// In en, this message translates to:
  /// **'no {what}'**
  String without({required Object what});

  /// No description provided for @promptNeeds.
  ///
  /// In en, this message translates to:
  /// **'This applies to every recipe and takes priority over everything else:'**
  String get promptNeeds;

  /// No description provided for @promptDiet.
  ///
  /// In en, this message translates to:
  /// **'Diet: {list}'**
  String promptDiet({required Object list});

  /// No description provided for @promptAllergies.
  ///
  /// In en, this message translates to:
  /// **'Allergies, not even traces are allowed: {list}'**
  String promptAllergies({required Object list});

  /// No description provided for @promptOther.
  ///
  /// In en, this message translates to:
  /// **'Also: {text}'**
  String promptOther({required Object text});

  /// No description provided for @promptSkip.
  ///
  /// In en, this message translates to:
  /// **'Leave out food from my stock that does not fit, even if it expires soon.'**
  String get promptSkip;

  /// No description provided for @promptCheck.
  ///
  /// In en, this message translates to:
  /// **'Name the products for which I have to check the list of ingredients on the package.'**
  String get promptCheck;

  /// No description provided for @sessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Your login has expired. Please log in again.'**
  String get sessionExpired;

  /// No description provided for @savedLoginUnreadable.
  ///
  /// In en, this message translates to:
  /// **'The saved login cannot be read: {error}'**
  String savedLoginUnreadable({required Object error});

  /// No description provided for @start.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get start;

  /// No description provided for @scan.
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get scan;

  /// No description provided for @stock.
  ///
  /// In en, this message translates to:
  /// **'Stock'**
  String get stock;

  /// No description provided for @options.
  ///
  /// In en, this message translates to:
  /// **'Options'**
  String get options;

  /// No description provided for @packagesNone.
  ///
  /// In en, this message translates to:
  /// **'{amount}, not a full package'**
  String packagesNone({required Object amount});

  /// No description provided for @noCamera.
  ///
  /// In en, this message translates to:
  /// **'No camera found'**
  String get noCamera;

  /// No description provided for @cameraError.
  ///
  /// In en, this message translates to:
  /// **'Camera error'**
  String get cameraError;

  /// No description provided for @cameraNotStarting.
  ///
  /// In en, this message translates to:
  /// **'The camera does not start.'**
  String get cameraNotStarting;

  /// No description provided for @cameraErrorDetails.
  ///
  /// In en, this message translates to:
  /// **'Camera error: {error}'**
  String cameraErrorDetails({required Object error});

  /// No description provided for @cameraStalled.
  ///
  /// In en, this message translates to:
  /// **'The camera has stopped sending images.'**
  String get cameraStalled;

  /// No description provided for @enterAddress.
  ///
  /// In en, this message translates to:
  /// **'Please enter an address'**
  String get enterAddress;

  /// No description provided for @invalidAddress.
  ///
  /// In en, this message translates to:
  /// **'Invalid address, e.g. 192.168.1.10:8000'**
  String get invalidAddress;

  /// No description provided for @otherServerLogin.
  ///
  /// In en, this message translates to:
  /// **'You are not logged in at this address yet. Please log in again.'**
  String get otherServerLogin;

  /// No description provided for @noLoginToken.
  ///
  /// In en, this message translates to:
  /// **'The server did not send a login token.'**
  String get noLoginToken;

  /// No description provided for @pleaseLogIn.
  ///
  /// In en, this message translates to:
  /// **'Please log in again.'**
  String get pleaseLogIn;

  /// No description provided for @adminsOnly.
  ///
  /// In en, this message translates to:
  /// **'Only administrators can do this.'**
  String get adminsOnly;

  /// No description provided for @checkNoHttps.
  ///
  /// In en, this message translates to:
  /// **'{message}\nWithout https, others on the internet could read the password.'**
  String checkNoHttps({required Object message});

  /// No description provided for @checkNoDatabase.
  ///
  /// In en, this message translates to:
  /// **'The server is running but cannot reach its database.'**
  String get checkNoDatabase;

  /// No description provided for @checkNotOurs.
  ///
  /// In en, this message translates to:
  /// **'There is no {app} at this address (HTTP {status}).'**
  String checkNotOurs({required Object app, required Object status});

  /// No description provided for @checkOk.
  ///
  /// In en, this message translates to:
  /// **'Connected. Server and database are responding.'**
  String get checkOk;

  /// No description provided for @checkLoginValid.
  ///
  /// In en, this message translates to:
  /// **'Connected. The saved login is valid.'**
  String get checkLoginValid;

  /// No description provided for @checkLoginExpired.
  ///
  /// In en, this message translates to:
  /// **'Connected, but the saved login has expired.'**
  String get checkLoginExpired;

  /// No description provided for @checkLoginUnknown.
  ///
  /// In en, this message translates to:
  /// **'Connected. The login could not be checked (HTTP {status}).'**
  String checkLoginUnknown({required Object status});

  /// No description provided for @unexpectedAnswer.
  ///
  /// In en, this message translates to:
  /// **'Unexpected answer. Is this the {app} address?'**
  String unexpectedAnswer({required Object app});

  /// No description provided for @serverStillBusy.
  ///
  /// In en, this message translates to:
  /// **'The server is not finished after {seconds} s.'**
  String serverStillBusy({required Object seconds});

  /// No description provided for @serverNoAnswer.
  ///
  /// In en, this message translates to:
  /// **'The server is not responding (waited {seconds} s).'**
  String serverNoAnswer({required Object seconds});

  /// No description provided for @serverOffline.
  ///
  /// In en, this message translates to:
  /// **'Server not reachable. Check Wi-Fi or VPN.'**
  String get serverOffline;

  /// No description provided for @tlsFailed.
  ///
  /// In en, this message translates to:
  /// **'Secure connection failed (check the certificate).'**
  String get tlsFailed;

  /// No description provided for @notAllowed.
  ///
  /// In en, this message translates to:
  /// **'You do not have permission for this.'**
  String get notAllowed;

  /// No description provided for @notFound.
  ///
  /// In en, this message translates to:
  /// **'Not found.'**
  String get notFound;

  /// No description provided for @tooManyAttempts.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Please try again in {n, plural, one{{n} second} other{{n} seconds}}.'**
  String tooManyAttempts({required num n});

  /// No description provided for @tooManyAttemptsLater.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Please try again later.'**
  String get tooManyAttemptsLater;

  /// No description provided for @serverError.
  ///
  /// In en, this message translates to:
  /// **'Server error (HTTP {status}).'**
  String serverError({required Object status});

  /// No description provided for @requestFailed.
  ///
  /// In en, this message translates to:
  /// **'Request failed (HTTP {status}).'**
  String requestFailed({required Object status});

  /// No description provided for @taskChanged.
  ///
  /// In en, this message translates to:
  /// **'The task has changed in the meantime. Please look at it again.'**
  String get taskChanged;

  /// No description provided for @photoUnreadable.
  ///
  /// In en, this message translates to:
  /// **'The photo on the phone cannot be read.'**
  String get photoUnreadable;

  /// No description provided for @serverChanged.
  ///
  /// In en, this message translates to:
  /// **'The server address was changed.'**
  String get serverChanged;

  /// No description provided for @queueUnreadable.
  ///
  /// In en, this message translates to:
  /// **'The waiting entries on the phone cannot be read.'**
  String get queueUnreadable;

  /// No description provided for @queueNotSaved.
  ///
  /// In en, this message translates to:
  /// **'The entry could not be saved on the phone.'**
  String get queueNotSaved;

  /// No description provided for @appError.
  ///
  /// In en, this message translates to:
  /// **'Unexpected error in the app. If this does not go away, discard the entry and make it again.'**
  String get appError;

  /// No description provided for @forChosenPackage.
  ///
  /// In en, this message translates to:
  /// **'To use a specific package'**
  String get forChosenPackage;

  /// No description provided for @forSettling.
  ///
  /// In en, this message translates to:
  /// **'To settle what was already taken out'**
  String get forSettling;

  /// No description provided for @entryWithoutProduct.
  ///
  /// In en, this message translates to:
  /// **'The product for this entry is missing. Please discard it and make it again.'**
  String get entryWithoutProduct;

  /// No description provided for @productMissing.
  ///
  /// In en, this message translates to:
  /// **'The product does not exist on the server.'**
  String get productMissing;

  /// No description provided for @productRemovedStore.
  ///
  /// In en, this message translates to:
  /// **'This product was removed. An administrator can restore it under “Options → Products” in the menu “Removed products”. After that it can be stored.'**
  String get productRemovedStore;

  /// No description provided for @noPicture.
  ///
  /// In en, this message translates to:
  /// **'No image.'**
  String get noPicture;

  /// No description provided for @noConnection.
  ///
  /// In en, this message translates to:
  /// **'No connection.'**
  String get noConnection;

  /// No description provided for @notAPicture.
  ///
  /// In en, this message translates to:
  /// **'The answer is not an image.'**
  String get notAPicture;

  /// No description provided for @forThis.
  ///
  /// In en, this message translates to:
  /// **'For this'**
  String get forThis;

  /// No description provided for @forReducing.
  ///
  /// In en, this message translates to:
  /// **'To reduce the stock'**
  String get forReducing;

  /// No description provided for @imageTypeNotAllowed.
  ///
  /// In en, this message translates to:
  /// **'{app} only accepts JPEG, PNG and WebP.'**
  String imageTypeNotAllowed({required Object app});

  /// No description provided for @photoTooLarge.
  ///
  /// In en, this message translates to:
  /// **'The photo is larger than 10 MB.'**
  String get photoTooLarge;

  /// No description provided for @serverTooOld.
  ///
  /// In en, this message translates to:
  /// **'{what}, the server needs {app} {version} or newer.'**
  String serverTooOld({
    required Object app,
    required Object version,
    required Object what,
  });

  /// No description provided for @expiry.
  ///
  /// In en, this message translates to:
  /// **'Expiry'**
  String get expiry;

  /// No description provided for @history.
  ///
  /// In en, this message translates to:
  /// **'History of changes'**
  String get history;

  /// No description provided for @undoTakeOut.
  ///
  /// In en, this message translates to:
  /// **'Undo taking out?'**
  String get undoTakeOut;

  /// No description provided for @putBack.
  ///
  /// In en, this message translates to:
  /// **'Put back'**
  String get putBack;

  /// No description provided for @unclearBooking.
  ///
  /// In en, this message translates to:
  /// **'{message} It is not clear whether it arrived. A second attempt will not count twice.'**
  String unclearBooking({required Object message});

  /// No description provided for @noEntries.
  ///
  /// In en, this message translates to:
  /// **'No entries yet.'**
  String get noEntries;

  /// No description provided for @noMatch.
  ///
  /// In en, this message translates to:
  /// **'No match.'**
  String get noMatch;

  /// No description provided for @lastEntries.
  ///
  /// In en, this message translates to:
  /// **'Only the last {n} entries are shown here.'**
  String lastEntries({required Object n});

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @stored.
  ///
  /// In en, this message translates to:
  /// **'Stored'**
  String get stored;

  /// No description provided for @used.
  ///
  /// In en, this message translates to:
  /// **'Used'**
  String get used;

  /// No description provided for @corrected.
  ///
  /// In en, this message translates to:
  /// **'Corrected'**
  String get corrected;

  /// No description provided for @merged.
  ///
  /// In en, this message translates to:
  /// **'Merged'**
  String get merged;

  /// No description provided for @mergedWith.
  ///
  /// In en, this message translates to:
  /// **'Merged with “{product}”'**
  String mergedWith({required Object product});

  /// No description provided for @openedReason.
  ///
  /// In en, this message translates to:
  /// **'opened'**
  String get openedReason;

  /// No description provided for @takeOutUndone.
  ///
  /// In en, this message translates to:
  /// **'Taking out was undone'**
  String get takeOutUndone;

  /// No description provided for @missingWrittenOff.
  ///
  /// In en, this message translates to:
  /// **'shortage written off when storing'**
  String get missingWrittenOff;

  /// No description provided for @takenBeforeStoring.
  ///
  /// In en, this message translates to:
  /// **'already taken out before storing'**
  String get takenBeforeStoring;

  /// No description provided for @settledWithNew.
  ///
  /// In en, this message translates to:
  /// **'shortage settled with the new package'**
  String get settledWithNew;

  /// No description provided for @settledToo.
  ///
  /// In en, this message translates to:
  /// **'{reason}, shortage settled'**
  String settledToo({required Object reason});

  /// No description provided for @takenBeforeMerging.
  ///
  /// In en, this message translates to:
  /// **'already taken out before merging'**
  String get takenBeforeMerging;

  /// No description provided for @settledByMerging.
  ///
  /// In en, this message translates to:
  /// **'shortage settled when merging'**
  String get settledByMerging;

  /// No description provided for @takenAfterwards.
  ///
  /// In en, this message translates to:
  /// **'already taken out afterwards'**
  String get takenAfterwards;

  /// No description provided for @settledWithPutBack.
  ///
  /// In en, this message translates to:
  /// **'shortage settled with the package that was put back'**
  String get settledWithPutBack;

  /// No description provided for @bookedBy.
  ///
  /// In en, this message translates to:
  /// **'{what} by {who}, {time}'**
  String bookedBy({
    required Object time,
    required Object what,
    required Object who,
  });

  /// No description provided for @bestBeforeOn.
  ///
  /// In en, this message translates to:
  /// **'Best before {date}'**
  String bestBeforeOn({required Object date});

  /// No description provided for @reasonIs.
  ///
  /// In en, this message translates to:
  /// **'Reason: {reason}'**
  String reasonIs({required Object reason});

  /// No description provided for @undone.
  ///
  /// In en, this message translates to:
  /// **'Undone'**
  String get undone;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// No description provided for @promptCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied. Now paste it into an AI of your choice.'**
  String get promptCopied;

  /// No description provided for @maintenance.
  ///
  /// In en, this message translates to:
  /// **'Maintenance'**
  String get maintenance;

  /// No description provided for @foodTotal.
  ///
  /// In en, this message translates to:
  /// **'All food'**
  String get foodTotal;

  /// No description provided for @urgentDays.
  ///
  /// In en, this message translates to:
  /// **'Urgent (up to 3 days)'**
  String get urgentDays;

  /// No description provided for @soonDays.
  ///
  /// In en, this message translates to:
  /// **'Soon (4 to 7 days)'**
  String get soonDays;

  /// No description provided for @shoppingList.
  ///
  /// In en, this message translates to:
  /// **'Shopping list'**
  String get shoppingList;

  /// No description provided for @tasksSoon.
  ///
  /// In en, this message translates to:
  /// **'{n} in the next 7 days'**
  String tasksSoon({required Object n});

  /// No description provided for @storageLocations.
  ///
  /// In en, this message translates to:
  /// **'Storage locations'**
  String get storageLocations;

  /// No description provided for @notLoaded.
  ///
  /// In en, this message translates to:
  /// **'Not loaded'**
  String get notLoaded;

  /// No description provided for @recipeIdeas.
  ///
  /// In en, this message translates to:
  /// **'Recipe ideas'**
  String get recipeIdeas;

  /// No description provided for @copyStockForAi.
  ///
  /// In en, this message translates to:
  /// **'Copy stock for AI'**
  String get copyStockForAi;

  /// No description provided for @usedOne.
  ///
  /// In en, this message translates to:
  /// **'Used {amount} {title}'**
  String usedOne({required Object amount, required Object title});

  /// No description provided for @savedForLater.
  ///
  /// In en, this message translates to:
  /// **'{message}. Saved, will be sent later.'**
  String savedForLater({required Object message});

  /// No description provided for @filterAndSort.
  ///
  /// In en, this message translates to:
  /// **'Filter and sort'**
  String get filterAndSort;

  /// No description provided for @noLocation.
  ///
  /// In en, this message translates to:
  /// **'No storage location'**
  String get noLocation;

  /// No description provided for @locations.
  ///
  /// In en, this message translates to:
  /// **'{n} storage locations'**
  String locations({required Object n});

  /// No description provided for @filterExpiry.
  ///
  /// In en, this message translates to:
  /// **'Best before date: {rule}'**
  String filterExpiry({required Object rule});

  /// No description provided for @filterStored.
  ///
  /// In en, this message translates to:
  /// **'Stored: {rule}'**
  String filterStored({required Object rule});

  /// No description provided for @removeFilter.
  ///
  /// In en, this message translates to:
  /// **'Remove filter'**
  String get removeFilter;

  /// No description provided for @nothingStored.
  ///
  /// In en, this message translates to:
  /// **'Nothing in stock yet.'**
  String get nothingStored;

  /// No description provided for @useOne.
  ///
  /// In en, this message translates to:
  /// **'Use 1'**
  String get useOne;

  /// No description provided for @storedOn.
  ///
  /// In en, this message translates to:
  /// **'stored on {date}'**
  String storedOn({required Object date});

  /// No description provided for @stillWaiting.
  ///
  /// In en, this message translates to:
  /// **'still waiting'**
  String get stillWaiting;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @chooseProduct.
  ///
  /// In en, this message translates to:
  /// **'Choose product'**
  String get chooseProduct;

  /// No description provided for @newLocation.
  ///
  /// In en, this message translates to:
  /// **'New storage location'**
  String get newLocation;

  /// No description provided for @locationCreated.
  ///
  /// In en, this message translates to:
  /// **'Storage location created'**
  String get locationCreated;

  /// No description provided for @renameLocation.
  ///
  /// In en, this message translates to:
  /// **'Rename storage location'**
  String get renameLocation;

  /// No description provided for @locationRenamed.
  ///
  /// In en, this message translates to:
  /// **'Storage location renamed'**
  String get locationRenamed;

  /// No description provided for @removeLocationQuestion.
  ///
  /// In en, this message translates to:
  /// **'Remove storage location “{name}”?'**
  String removeLocationQuestion({required Object name});

  /// No description provided for @removeLocationHint.
  ///
  /// In en, this message translates to:
  /// **'Products stored there are kept.'**
  String get removeLocationHint;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @locationRemoved.
  ///
  /// In en, this message translates to:
  /// **'Storage location removed'**
  String get locationRemoved;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @noLocations.
  ///
  /// In en, this message translates to:
  /// **'No storage locations yet.'**
  String get noLocations;

  /// No description provided for @renameItem.
  ///
  /// In en, this message translates to:
  /// **'Rename {name}'**
  String renameItem({required Object name});

  /// No description provided for @removeItem.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}'**
  String removeItem({required Object name});

  /// No description provided for @unexpectedError.
  ///
  /// In en, this message translates to:
  /// **'Unexpected error: {error}'**
  String unexpectedError({required Object error});

  /// No description provided for @logInAnyway.
  ///
  /// In en, this message translates to:
  /// **'Log in anyway'**
  String get logInAnyway;

  /// No description provided for @changeAddress.
  ///
  /// In en, this message translates to:
  /// **'Change address'**
  String get changeAddress;

  /// No description provided for @unknownUser.
  ///
  /// In en, this message translates to:
  /// **'unknown'**
  String get unknownUser;

  /// No description provided for @offlineOnlyOldAddress.
  ///
  /// In en, this message translates to:
  /// **'You are not logged in at this address. Without a connection you can only continue with the previous one.'**
  String get offlineOnlyOldAddress;

  /// No description provided for @version.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String version({required Object version});

  /// No description provided for @stillLoggedIn.
  ///
  /// In en, this message translates to:
  /// **'You are still logged in. As soon as the server is reachable, you can go on here. Storing and taking out also work without a connection.'**
  String get stillLoggedIn;

  /// No description provided for @reconnect.
  ///
  /// In en, this message translates to:
  /// **'Reconnect'**
  String get reconnect;

  /// No description provided for @continueOffline.
  ///
  /// In en, this message translates to:
  /// **'Continue without connection'**
  String get continueOffline;

  /// No description provided for @logInAsOther.
  ///
  /// In en, this message translates to:
  /// **'Log in as another user'**
  String get logInAsOther;

  /// No description provided for @username.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get username;

  /// No description provided for @enterUsername.
  ///
  /// In en, this message translates to:
  /// **'Please enter a username'**
  String get enterUsername;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @enterPassword.
  ///
  /// In en, this message translates to:
  /// **'Please enter a password'**
  String get enterPassword;

  /// No description provided for @logIn.
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get logIn;

  /// No description provided for @enterName.
  ///
  /// In en, this message translates to:
  /// **'Please enter a name'**
  String get enterName;

  /// No description provided for @upTo.
  ///
  /// In en, this message translates to:
  /// **'{min} to {max}'**
  String upTo({required Object max, required Object min});

  /// No description provided for @chooseDate.
  ///
  /// In en, this message translates to:
  /// **'Please choose a date'**
  String get chooseDate;

  /// No description provided for @nextDueDate.
  ///
  /// In en, this message translates to:
  /// **'Next due date'**
  String get nextDueDate;

  /// No description provided for @lastDoneOn.
  ///
  /// In en, this message translates to:
  /// **'Last done on'**
  String get lastDoneOn;

  /// No description provided for @removedMeanwhile.
  ///
  /// In en, this message translates to:
  /// **'“{name}” was removed in the meantime.'**
  String removedMeanwhile({required Object name});

  /// No description provided for @created.
  ///
  /// In en, this message translates to:
  /// **'“{name}” created.'**
  String created({required Object name});

  /// No description provided for @savedItem.
  ///
  /// In en, this message translates to:
  /// **'“{name}” saved.'**
  String savedItem({required Object name});

  /// No description provided for @unclearSave.
  ///
  /// In en, this message translates to:
  /// **'{message}\nIt is not clear whether it arrived. You can save again.'**
  String unclearSave({required Object message});

  /// No description provided for @newTask.
  ///
  /// In en, this message translates to:
  /// **'New task'**
  String get newTask;

  /// No description provided for @editTask.
  ///
  /// In en, this message translates to:
  /// **'Edit task'**
  String get editTask;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @taskExample.
  ///
  /// In en, this message translates to:
  /// **'e.g. change water filter'**
  String get taskExample;

  /// No description provided for @noteOptional.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get noteOptional;

  /// No description provided for @repeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get repeat;

  /// No description provided for @repeatHint.
  ///
  /// In en, this message translates to:
  /// **'After “Done”, the next due date is set automatically.'**
  String get repeatHint;

  /// No description provided for @onceHint.
  ///
  /// In en, this message translates to:
  /// **'One-time task, after “Done” it is finished.'**
  String get onceHint;

  /// No description provided for @lastDoneHint.
  ///
  /// In en, this message translates to:
  /// **'Optional, only used to calculate the due date'**
  String get lastDoneHint;

  /// No description provided for @removeDate.
  ///
  /// In en, this message translates to:
  /// **'Remove date'**
  String get removeDate;

  /// No description provided for @noDueDate.
  ///
  /// In en, this message translates to:
  /// **'None, the task is done'**
  String get noDueDate;

  /// No description provided for @pleaseChoose.
  ///
  /// In en, this message translates to:
  /// **'Please choose'**
  String get pleaseChoose;

  /// No description provided for @calculateDueDate.
  ///
  /// In en, this message translates to:
  /// **'Calculate the date from the interval'**
  String get calculateDueDate;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @every.
  ///
  /// In en, this message translates to:
  /// **'Every'**
  String get every;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @due.
  ///
  /// In en, this message translates to:
  /// **'Due'**
  String get due;

  /// No description provided for @dueSoon.
  ///
  /// In en, this message translates to:
  /// **'Coming up'**
  String get dueSoon;

  /// No description provided for @dueLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get dueLater;

  /// No description provided for @noTasks.
  ///
  /// In en, this message translates to:
  /// **'No tasks yet.'**
  String get noTasks;

  /// No description provided for @tasksHint.
  ///
  /// In en, this message translates to:
  /// **'This is the place for everything that has to be done regularly, for example “change water filter, every 4 weeks”. After “Done”, {app} calculates the next due date.'**
  String tasksHint({required Object app});

  /// No description provided for @tasksAdminsOnly.
  ///
  /// In en, this message translates to:
  /// **'Only administrators can create them.'**
  String get tasksAdminsOnly;

  /// No description provided for @neverDone.
  ///
  /// In en, this message translates to:
  /// **'never'**
  String get neverDone;

  /// No description provided for @whenDone.
  ///
  /// In en, this message translates to:
  /// **'When was it done?'**
  String get whenDone;

  /// No description provided for @takeBackQuestion.
  ///
  /// In en, this message translates to:
  /// **'Undo the entry of {date}?'**
  String takeBackQuestion({required Object date});

  /// No description provided for @takeBackHint.
  ///
  /// In en, this message translates to:
  /// **'After that, the previous due date applies again. If the due date has been changed by hand since then, it stays as it is.'**
  String get takeBackHint;

  /// No description provided for @takeBack.
  ///
  /// In en, this message translates to:
  /// **'Undo entry'**
  String get takeBack;

  /// No description provided for @removeTaskQuestion.
  ///
  /// In en, this message translates to:
  /// **'Remove the task “{name}”?'**
  String removeTaskQuestion({required Object name});

  /// No description provided for @removeTaskHint.
  ///
  /// In en, this message translates to:
  /// **'It will no longer be listed under “Maintenance”. Its history is kept on the server.'**
  String get removeTaskHint;

  /// No description provided for @removed.
  ///
  /// In en, this message translates to:
  /// **'“{name}” removed.'**
  String removed({required Object name});

  /// No description provided for @isBack.
  ///
  /// In en, this message translates to:
  /// **'“{name}” is back.'**
  String isBack({required Object name});

  /// No description provided for @stillRemoved.
  ///
  /// In en, this message translates to:
  /// **'“{name}” is still removed. {message}'**
  String stillRemoved({required Object message, required Object name});

  /// No description provided for @task.
  ///
  /// In en, this message translates to:
  /// **'Task'**
  String get task;

  /// No description provided for @taskGone.
  ///
  /// In en, this message translates to:
  /// **'This task no longer exists.'**
  String get taskGone;

  /// No description provided for @doneState.
  ///
  /// In en, this message translates to:
  /// **'done'**
  String get doneState;

  /// No description provided for @note.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get note;

  /// No description provided for @once.
  ///
  /// In en, this message translates to:
  /// **'once'**
  String get once;

  /// No description provided for @lastDone.
  ///
  /// In en, this message translates to:
  /// **'Last done'**
  String get lastDone;

  /// No description provided for @doneOtherDay.
  ///
  /// In en, this message translates to:
  /// **'Done on another day'**
  String get doneOtherDay;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @entries.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get entries;

  /// No description provided for @notOffline.
  ///
  /// In en, this message translates to:
  /// **'Not available without a connection.'**
  String get notOffline;

  /// No description provided for @noEntry.
  ///
  /// In en, this message translates to:
  /// **'No entry yet.'**
  String get noEntry;

  /// No description provided for @lastTaskEntries.
  ///
  /// In en, this message translates to:
  /// **'Only the last {n} entries are shown here.'**
  String lastTaskEntries({required Object n});

  /// No description provided for @recordedAt.
  ///
  /// In en, this message translates to:
  /// **'Entered {time}'**
  String recordedAt({required Object time});

  /// No description provided for @dueSinceDays.
  ///
  /// In en, this message translates to:
  /// **'due for {n} days'**
  String dueSinceDays({required Object n});

  /// No description provided for @dueSinceYesterday.
  ///
  /// In en, this message translates to:
  /// **'due since yesterday'**
  String get dueSinceYesterday;

  /// No description provided for @dueToday.
  ///
  /// In en, this message translates to:
  /// **'due today'**
  String get dueToday;

  /// No description provided for @tomorrow.
  ///
  /// In en, this message translates to:
  /// **'tomorrow'**
  String get tomorrow;

  /// No description provided for @inDays.
  ///
  /// In en, this message translates to:
  /// **'in {n} days'**
  String inDays({required Object n});

  /// No description provided for @doneToday.
  ///
  /// In en, this message translates to:
  /// **'Done today'**
  String get doneToday;

  /// No description provided for @tryOnlineAgain.
  ///
  /// In en, this message translates to:
  /// **'Please try again with a connection, it will not count twice.'**
  String get tryOnlineAgain;

  /// No description provided for @unclearTask.
  ///
  /// In en, this message translates to:
  /// **'It is not clear whether it arrived. A second attempt will not count twice.'**
  String get unclearTask;

  /// No description provided for @merge.
  ///
  /// In en, this message translates to:
  /// **'Merge'**
  String get merge;

  /// No description provided for @mergeWhich.
  ///
  /// In en, this message translates to:
  /// **'Which product belongs to “{product}” and should be merged into it?'**
  String mergeWhich({required Object product});

  /// No description provided for @mergeAfterwards.
  ///
  /// In en, this message translates to:
  /// **'It can only be merged after that.'**
  String get mergeAfterwards;

  /// No description provided for @unclearMerge.
  ///
  /// In en, this message translates to:
  /// **'It is not clear whether it worked. A second attempt will not count anything twice.'**
  String get unclearMerge;

  /// No description provided for @mergeQuestion.
  ///
  /// In en, this message translates to:
  /// **'Make one product of these?'**
  String get mergeQuestion;

  /// No description provided for @cannotUndo.
  ///
  /// In en, this message translates to:
  /// **'This cannot be undone.'**
  String get cannotUndo;

  /// No description provided for @stays.
  ///
  /// In en, this message translates to:
  /// **'Stays'**
  String get stays;

  /// No description provided for @goes.
  ///
  /// In en, this message translates to:
  /// **'Goes away'**
  String get goes;

  /// No description provided for @differentUnits.
  ///
  /// In en, this message translates to:
  /// **'Attention, different units: “{source}” is counted in {sourceUnit}, “{target}” in {targetUnit}. The numbers will simply be added anyway.'**
  String differentUnits({
    required Object source,
    required Object sourceUnit,
    required Object target,
    required Object targetUnit,
  });

  /// No description provided for @mergeRest.
  ///
  /// In en, this message translates to:
  /// **'The history and the barcodes are moved as well.'**
  String get mergeRest;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @leaveIt.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get leaveIt;

  /// No description provided for @mergeSize.
  ///
  /// In en, this message translates to:
  /// **'The barcode {barcode} is set to {amount} per package there. If this is wrong, tap the right number.'**
  String mergeSize({required Object amount, required Object barcode});

  /// No description provided for @remembersForBarcode.
  ///
  /// In en, this message translates to:
  /// **'{app} remembers the number for this barcode.'**
  String remembersForBarcode({required Object app});

  /// No description provided for @barcodeSizeAfter.
  ///
  /// In en, this message translates to:
  /// **'Barcode {barcode}: {size} afterwards'**
  String barcodeSizeAfter({required Object barcode, required Object size});

  /// No description provided for @change.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get change;

  /// No description provided for @mergeStockSame.
  ///
  /// In en, this message translates to:
  /// **'The stock does not change.'**
  String get mergeStockSame;

  /// No description provided for @ocrLab.
  ///
  /// In en, this message translates to:
  /// **'OCR test lab'**
  String get ocrLab;

  /// No description provided for @holdDateInFrame.
  ///
  /// In en, this message translates to:
  /// **'Hold the best before date in the frame'**
  String get holdDateInFrame;

  /// No description provided for @confirmedDate.
  ///
  /// In en, this message translates to:
  /// **'Confirmed date'**
  String get confirmedDate;

  /// No description provided for @readText.
  ///
  /// In en, this message translates to:
  /// **'Text that was read'**
  String get readText;

  /// No description provided for @discardEntryQuestion.
  ///
  /// In en, this message translates to:
  /// **'Discard entry?'**
  String get discardEntryQuestion;

  /// No description provided for @discardEntry.
  ///
  /// In en, this message translates to:
  /// **'“{entry}” will not be sent any more.'**
  String discardEntry({required Object entry});

  /// No description provided for @discardTaken.
  ///
  /// In en, this message translates to:
  /// **'It was already taken out on the server and will then not be put back with the new best before date.'**
  String get discardTaken;

  /// No description provided for @discardMaybeSent.
  ///
  /// In en, this message translates to:
  /// **'If the server has already received it, it stays booked there.'**
  String get discardMaybeSent;

  /// No description provided for @keep.
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get keep;

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @openedTitle.
  ///
  /// In en, this message translates to:
  /// **'{title} opened'**
  String openedTitle({required Object title});

  /// No description provided for @markedTitle.
  ///
  /// In en, this message translates to:
  /// **'{title} ticked off'**
  String markedTitle({required Object title});

  /// No description provided for @unmarkedTitle.
  ///
  /// In en, this message translates to:
  /// **'{title} open again'**
  String unmarkedTitle({required Object title});

  /// No description provided for @noDate.
  ///
  /// In en, this message translates to:
  /// **'no best before date'**
  String get noDate;

  /// No description provided for @bestBefore.
  ///
  /// In en, this message translates to:
  /// **'best before {date}'**
  String bestBefore({required Object date});

  /// No description provided for @alreadyTaken.
  ///
  /// In en, this message translates to:
  /// **'{n} of them already taken out'**
  String alreadyTaken({required num n});

  /// No description provided for @withOwnPhoto.
  ///
  /// In en, this message translates to:
  /// **'with your own photo'**
  String get withOwnPhoto;

  /// No description provided for @withPublicPicture.
  ///
  /// In en, this message translates to:
  /// **'with image from Open Food Facts'**
  String get withPublicPicture;

  /// No description provided for @bookedAt.
  ///
  /// In en, this message translates to:
  /// **'made {time}'**
  String bookedAt({required Object time});

  /// No description provided for @waitingEntries.
  ///
  /// In en, this message translates to:
  /// **'Waiting entries'**
  String get waitingEntries;

  /// No description provided for @allSent.
  ///
  /// In en, this message translates to:
  /// **'Everything has been sent, nothing is waiting.'**
  String get allSent;

  /// No description provided for @waitingForAddress.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the address {server}. It will only be sent when this address is set again.'**
  String waitingForAddress({required Object server});

  /// No description provided for @sending.
  ///
  /// In en, this message translates to:
  /// **'Synchronising …'**
  String get sending;

  /// No description provided for @sendNow.
  ///
  /// In en, this message translates to:
  /// **'Send now'**
  String get sendNow;

  /// No description provided for @refused.
  ///
  /// In en, this message translates to:
  /// **'Refused: {error}'**
  String refused({required Object error});

  /// No description provided for @willRetry.
  ///
  /// In en, this message translates to:
  /// **'Will be tried again: {error}'**
  String willRetry({required Object error});

  /// No description provided for @waitsForRefused.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the refused entry before it'**
  String get waitsForRefused;

  /// No description provided for @takenNotPutBack.
  ///
  /// In en, this message translates to:
  /// **'Taken out, not put back yet'**
  String get takenNotPutBack;

  /// No description provided for @sendAgain.
  ///
  /// In en, this message translates to:
  /// **'Send again'**
  String get sendAgain;

  /// No description provided for @products.
  ///
  /// In en, this message translates to:
  /// **'Products'**
  String get products;

  /// No description provided for @removedProducts.
  ///
  /// In en, this message translates to:
  /// **'Removed products'**
  String get removedProducts;

  /// No description provided for @noProducts.
  ///
  /// In en, this message translates to:
  /// **'No products yet.'**
  String get noProducts;

  /// No description provided for @tooMuchListed.
  ///
  /// In en, this message translates to:
  /// **'“Stock” lists {amount} too many. Please correct this.'**
  String tooMuchListed({required Object amount});

  /// No description provided for @locationsNotLoaded.
  ///
  /// In en, this message translates to:
  /// **'Storage locations not loaded: {message}'**
  String locationsNotLoaded({required Object message});

  /// No description provided for @stockWrongUntilThen.
  ///
  /// In en, this message translates to:
  /// **'Until then, the stock shown here is not correct.'**
  String get stockWrongUntilThen;

  /// No description provided for @correctedChanged.
  ///
  /// In en, this message translates to:
  /// **'Stock corrected. Something else was booked in the meantime, it is now {amount}.'**
  String correctedChanged({required Object amount});

  /// No description provided for @correctedPackages.
  ///
  /// In en, this message translates to:
  /// **'The missing packages have been removed. {amount} left.'**
  String correctedPackages({required Object amount});

  /// No description provided for @correctedTo.
  ///
  /// In en, this message translates to:
  /// **'Stock corrected: from {before} to {amount}.'**
  String correctedTo({required Object amount, required Object before});

  /// No description provided for @stockNotUpdated.
  ///
  /// In en, this message translates to:
  /// **'Stock not updated: {error}'**
  String stockNotUpdated({required Object error});

  /// No description provided for @removeQuestion.
  ///
  /// In en, this message translates to:
  /// **'Remove “{name}”?'**
  String removeQuestion({required Object name});

  /// No description provided for @removeStillStored.
  ///
  /// In en, this message translates to:
  /// **'Attention: {n, plural, one{{amount} is still in stock. It stays under “Stock” until it is used up.} other{{amount} are still in stock. They stay under “Stock” until they are used up.}}'**
  String removeStillStored({required Object amount, required num n});

  /// No description provided for @removeProductHint.
  ///
  /// In en, this message translates to:
  /// **'The product disappears from the list of products. You can find it in the menu at the top right of that list under “Removed products” and restore it there.'**
  String get removeProductHint;

  /// No description provided for @productsAdminsOnly.
  ///
  /// In en, this message translates to:
  /// **'Only administrators can change products.'**
  String get productsAdminsOnly;

  /// No description provided for @barcodeUnknownThere.
  ///
  /// In en, this message translates to:
  /// **'Open Food Facts does not know this barcode.'**
  String get barcodeUnknownThere;

  /// No description provided for @brand.
  ///
  /// In en, this message translates to:
  /// **'Brand'**
  String get brand;

  /// No description provided for @category.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get category;

  /// No description provided for @piecesPerPackage.
  ///
  /// In en, this message translates to:
  /// **'Pieces per package'**
  String get piecesPerPackage;

  /// No description provided for @dataUpToDate.
  ///
  /// In en, this message translates to:
  /// **'The data already matches Open Food Facts.'**
  String get dataUpToDate;

  /// No description provided for @acceptedNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Accepted. Tap “Save” to keep the changes.'**
  String get acceptedNotSaved;

  /// No description provided for @packageSizeHint.
  ///
  /// In en, this message translates to:
  /// **'This quantity is suggested when storing, e.g. 10 for eggs.'**
  String get packageSizeHint;

  /// No description provided for @editProduct.
  ///
  /// In en, this message translates to:
  /// **'Edit product'**
  String get editProduct;

  /// No description provided for @removeProduct.
  ///
  /// In en, this message translates to:
  /// **'Remove product'**
  String get removeProduct;

  /// No description provided for @currentStock.
  ///
  /// In en, this message translates to:
  /// **'Currently {stock}'**
  String currentStock({required Object stock});

  /// No description provided for @correct.
  ///
  /// In en, this message translates to:
  /// **'Correct'**
  String get correct;

  /// No description provided for @nameHint.
  ///
  /// In en, this message translates to:
  /// **'Without the brand. It is shown before the name everywhere.'**
  String get nameHint;

  /// No description provided for @barcode.
  ///
  /// In en, this message translates to:
  /// **'Barcode'**
  String get barcode;

  /// No description provided for @updateData.
  ///
  /// In en, this message translates to:
  /// **'Update data'**
  String get updateData;

  /// No description provided for @saveBarcodeFirst.
  ///
  /// In en, this message translates to:
  /// **'The barcode has been changed. Please save first, then update.'**
  String get saveBarcodeFirst;

  /// No description provided for @usualLocation.
  ///
  /// In en, this message translates to:
  /// **'Usual storage location'**
  String get usualLocation;

  /// No description provided for @usualLocationHint.
  ///
  /// In en, this message translates to:
  /// **'Suggested when storing'**
  String get usualLocationHint;

  /// No description provided for @none.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get none;

  /// No description provided for @mainBarcode.
  ///
  /// In en, this message translates to:
  /// **'Main barcode'**
  String get mainBarcode;

  /// No description provided for @minimumStock.
  ///
  /// In en, this message translates to:
  /// **'Minimum stock'**
  String get minimumStock;

  /// No description provided for @minimumOff.
  ///
  /// In en, this message translates to:
  /// **'Off: this product is never put on the shopping list.'**
  String get minimumOff;

  /// No description provided for @minimumOn.
  ///
  /// In en, this message translates to:
  /// **'If there are fewer than {n}, it is put on the shopping list.'**
  String minimumOn({required Object n});

  /// No description provided for @idealStock.
  ///
  /// In en, this message translates to:
  /// **'Ideal stock'**
  String get idealStock;

  /// No description provided for @idealHint.
  ///
  /// In en, this message translates to:
  /// **'Buy more until there are {n} again.'**
  String idealHint({required Object n});

  /// No description provided for @publicData.
  ///
  /// In en, this message translates to:
  /// **'Data from Open Food Facts'**
  String get publicData;

  /// No description provided for @beforeEmpty.
  ///
  /// In en, this message translates to:
  /// **'Empty so far'**
  String get beforeEmpty;

  /// No description provided for @before.
  ///
  /// In en, this message translates to:
  /// **'So far: {old}'**
  String before({required Object old});

  /// No description provided for @accept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get accept;

  /// No description provided for @barcodeTooShort.
  ///
  /// In en, this message translates to:
  /// **'The barcode is too short.'**
  String get barcodeTooShort;

  /// No description provided for @addBarcode.
  ///
  /// In en, this message translates to:
  /// **'Add barcode'**
  String get addBarcode;

  /// No description provided for @holdBarcode.
  ///
  /// In en, this message translates to:
  /// **'Point the camera at the barcode'**
  String get holdBarcode;

  /// No description provided for @orByHand.
  ///
  /// In en, this message translates to:
  /// **'Or enter it by hand'**
  String get orByHand;

  /// No description provided for @severalWhich.
  ///
  /// In en, this message translates to:
  /// **'{n} barcodes in the picture. Which one belongs to it?'**
  String severalWhich({required Object n});

  /// No description provided for @scanAgain.
  ///
  /// In en, this message translates to:
  /// **'Scan again'**
  String get scanAgain;

  /// No description provided for @recipeSuggestions.
  ///
  /// In en, this message translates to:
  /// **'Recipe suggestions'**
  String get recipeSuggestions;

  /// No description provided for @recipeNeedsHint.
  ///
  /// In en, this message translates to:
  /// **'What you select here is added to the text that you copy on “Home” under “Recipe ideas”.'**
  String get recipeNeedsHint;

  /// No description provided for @diet.
  ///
  /// In en, this message translates to:
  /// **'Diet'**
  String get diet;

  /// No description provided for @allergies.
  ///
  /// In en, this message translates to:
  /// **'Allergies, do not use'**
  String get allergies;

  /// No description provided for @anythingElse.
  ///
  /// In en, this message translates to:
  /// **'Anything missing?'**
  String get anythingElse;

  /// No description provided for @addYourself.
  ///
  /// In en, this message translates to:
  /// **'Add your own'**
  String get addYourself;

  /// No description provided for @otherNeedsExample.
  ///
  /// In en, this message translates to:
  /// **'e.g. no coriander, little sugar'**
  String get otherNeedsExample;

  /// No description provided for @aiWarning.
  ///
  /// In en, this message translates to:
  /// **'An AI can be wrong. If you have an allergy, always check the list of ingredients on the package.'**
  String get aiWarning;

  /// No description provided for @isBackShort.
  ///
  /// In en, this message translates to:
  /// **'{name} is back'**
  String isBackShort({required Object name});

  /// No description provided for @noRemovedProducts.
  ///
  /// In en, this message translates to:
  /// **'No removed products.'**
  String get noRemovedProducts;

  /// No description provided for @restore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restore;

  /// No description provided for @sentMeanwhile.
  ///
  /// In en, this message translates to:
  /// **'{what}. Sent in the meantime.'**
  String sentMeanwhile({required Object what});

  /// No description provided for @allWaitingSent.
  ///
  /// In en, this message translates to:
  /// **'All waiting entries have been sent.'**
  String get allWaitingSent;

  /// No description provided for @confirmedStock.
  ///
  /// In en, this message translates to:
  /// **'{what}, now {n} in stock'**
  String confirmedStock({required Object n, required Object what});

  /// No description provided for @unknownProduct.
  ///
  /// In en, this message translates to:
  /// **'Unknown product'**
  String get unknownProduct;

  /// No description provided for @nameNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'Name not available'**
  String get nameNotAvailable;

  /// No description provided for @eanTooShort.
  ///
  /// In en, this message translates to:
  /// **'The EAN is too short.'**
  String get eanTooShort;

  /// No description provided for @linkToProduct.
  ///
  /// In en, this message translates to:
  /// **'Belongs to an existing product'**
  String get linkToProduct;

  /// No description provided for @cameraNoImage.
  ///
  /// In en, this message translates to:
  /// **'The camera did not deliver an image. Please try again.'**
  String get cameraNoImage;

  /// No description provided for @photoNotRead.
  ///
  /// In en, this message translates to:
  /// **'The photo could not be evaluated: {error}'**
  String photoNotRead({required Object error});

  /// No description provided for @photoFailed.
  ///
  /// In en, this message translates to:
  /// **'The photo did not work: {error}'**
  String photoFailed({required Object error});

  /// No description provided for @bestBeforeDate.
  ///
  /// In en, this message translates to:
  /// **'Best before date'**
  String get bestBeforeDate;

  /// No description provided for @missingRestore.
  ///
  /// In en, this message translates to:
  /// **'restoring the product'**
  String get missingRestore;

  /// No description provided for @missingName.
  ///
  /// In en, this message translates to:
  /// **'product name'**
  String get missingName;

  /// No description provided for @missingDate.
  ///
  /// In en, this message translates to:
  /// **'best before date'**
  String get missingDate;

  /// No description provided for @missingSize.
  ///
  /// In en, this message translates to:
  /// **'pieces per package'**
  String get missingSize;

  /// No description provided for @missingLocations.
  ///
  /// In en, this message translates to:
  /// **'storage locations from the server'**
  String get missingLocations;

  /// No description provided for @missingLocation.
  ///
  /// In en, this message translates to:
  /// **'storage location'**
  String get missingLocation;

  /// No description provided for @inputKept.
  ///
  /// In en, this message translates to:
  /// **'{message} Your input is still there.'**
  String inputKept({required Object message});

  /// No description provided for @locationGone.
  ///
  /// In en, this message translates to:
  /// **'The chosen storage location no longer exists. Please check and store again.'**
  String get locationGone;

  /// No description provided for @storedDone.
  ///
  /// In en, this message translates to:
  /// **'{n} × {title} stored'**
  String storedDone({required Object n, required Object title});

  /// No description provided for @takenOutDone.
  ///
  /// In en, this message translates to:
  /// **'{n} × {title} taken out'**
  String takenOutDone({required Object n, required Object title});

  /// No description provided for @openedDone.
  ///
  /// In en, this message translates to:
  /// **'{title} opened, keeps until {date}'**
  String openedDone({required Object date, required Object title});

  /// No description provided for @toStart.
  ///
  /// In en, this message translates to:
  /// **'To the home page'**
  String get toStart;

  /// No description provided for @startOver.
  ///
  /// In en, this message translates to:
  /// **'Start over'**
  String get startOver;

  /// No description provided for @store.
  ///
  /// In en, this message translates to:
  /// **'Store'**
  String get store;

  /// No description provided for @takeOut.
  ///
  /// In en, this message translates to:
  /// **'Take out'**
  String get takeOut;

  /// No description provided for @removedFromList.
  ///
  /// In en, this message translates to:
  /// **'“{name}” was removed from the list of products.'**
  String removedFromList({required Object name});

  /// No description provided for @removedCannotStore.
  ///
  /// In en, this message translates to:
  /// **'It can only be stored after an administrator has restored it.'**
  String get removedCannotStore;

  /// No description provided for @removedCanTakeOut.
  ///
  /// In en, this message translates to:
  /// **'You can take out what is left.'**
  String get removedCanTakeOut;

  /// No description provided for @severalBarcodes.
  ///
  /// In en, this message translates to:
  /// **'{n} barcodes in the picture'**
  String severalBarcodes({required Object n});

  /// No description provided for @whichItem.
  ///
  /// In en, this message translates to:
  /// **'Which item do you mean?'**
  String get whichItem;

  /// No description provided for @searchingName.
  ///
  /// In en, this message translates to:
  /// **'Looking for the name …'**
  String get searchingName;

  /// No description provided for @holdDate.
  ///
  /// In en, this message translates to:
  /// **'Hold the best before date in the middle of the frame'**
  String get holdDate;

  /// No description provided for @dateNearEdge.
  ///
  /// In en, this message translates to:
  /// **'Move the date closer to the middle'**
  String get dateNearEdge;

  /// No description provided for @dateSideways.
  ///
  /// In en, this message translates to:
  /// **'Turn the package or the phone'**
  String get dateSideways;

  /// No description provided for @dateHoldStill.
  ///
  /// In en, this message translates to:
  /// **'Hold still'**
  String get dateHoldStill;

  /// No description provided for @noDateYet.
  ///
  /// In en, this message translates to:
  /// **'No date found yet. Turn on the light, change the distance or choose the date by hand.'**
  String get noDateYet;

  /// No description provided for @takeDatePhoto.
  ///
  /// In en, this message translates to:
  /// **'Read from photo'**
  String get takeDatePhoto;

  /// No description provided for @byHand.
  ///
  /// In en, this message translates to:
  /// **'By hand'**
  String get byHand;

  /// No description provided for @phoneCamera.
  ///
  /// In en, this message translates to:
  /// **'Phone camera'**
  String get phoneCamera;

  /// No description provided for @withoutDate.
  ///
  /// In en, this message translates to:
  /// **'No best before date'**
  String get withoutDate;

  /// No description provided for @foundDate.
  ///
  /// In en, this message translates to:
  /// **'Date found'**
  String get foundDate;

  /// No description provided for @monthOnly.
  ///
  /// In en, this message translates to:
  /// **'Only month and year were read, so the last day is used. Is there also a day on the package? Then please take the picture again.'**
  String get monthOnly;

  /// No description provided for @yearAdded.
  ///
  /// In en, this message translates to:
  /// **'No year was read, so {year} was added. Is there a year on the package? Then please take the picture again.'**
  String yearAdded({required Object year});

  /// No description provided for @maybeMade.
  ///
  /// In en, this message translates to:
  /// **'Could this be the production date? Then please take a picture of the best before date.'**
  String get maybeMade;

  /// No description provided for @noDateFound.
  ///
  /// In en, this message translates to:
  /// **'No date found.'**
  String get noDateFound;

  /// No description provided for @retake.
  ///
  /// In en, this message translates to:
  /// **'Take again'**
  String get retake;

  /// No description provided for @eanByHand.
  ///
  /// In en, this message translates to:
  /// **'Enter EAN by hand'**
  String get eanByHand;

  /// No description provided for @searchEan.
  ///
  /// In en, this message translates to:
  /// **'Search for EAN'**
  String get searchEan;

  /// No description provided for @searchAgain.
  ///
  /// In en, this message translates to:
  /// **'Search for product again'**
  String get searchAgain;

  /// No description provided for @product.
  ///
  /// In en, this message translates to:
  /// **'Product'**
  String get product;

  /// No description provided for @productSuggested.
  ///
  /// In en, this message translates to:
  /// **'New. Suggestion from Open Food Facts, please check'**
  String get productSuggested;

  /// No description provided for @productNew.
  ///
  /// In en, this message translates to:
  /// **'New product, please enter a name'**
  String get productNew;

  /// No description provided for @productOffline.
  ///
  /// In en, this message translates to:
  /// **'Please enter brand and name. If the server already knows the barcode, the existing product is used.'**
  String get productOffline;

  /// No description provided for @productOfflineCheck.
  ///
  /// In en, this message translates to:
  /// **'Please check. If the server already knows the barcode, the existing product is used.'**
  String get productOfflineCheck;

  /// No description provided for @publicSearching.
  ///
  /// In en, this message translates to:
  /// **'No connection to the server. The app is searching Open Food Facts …'**
  String get publicSearching;

  /// No description provided for @publicFound.
  ///
  /// In en, this message translates to:
  /// **'No connection to the server. The suggestion comes straight from Open Food Facts.'**
  String get publicFound;

  /// No description provided for @publicUnknown.
  ///
  /// In en, this message translates to:
  /// **'No connection to the server. Open Food Facts does not know this barcode.'**
  String get publicUnknown;

  /// No description provided for @publicUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Neither the server nor Open Food Facts can be reached. Check Wi-Fi, VPN or mobile data.'**
  String get publicUnreachable;

  /// No description provided for @retakeDate.
  ///
  /// In en, this message translates to:
  /// **'Take the best before date again'**
  String get retakeDate;

  /// No description provided for @storageLocation.
  ///
  /// In en, this message translates to:
  /// **'Storage location'**
  String get storageLocation;

  /// No description provided for @noneAvailable.
  ///
  /// In en, this message translates to:
  /// **'None available'**
  String get noneAvailable;

  /// No description provided for @reloadLocations.
  ///
  /// In en, this message translates to:
  /// **'Load storage locations again'**
  String get reloadLocations;

  /// No description provided for @addLocation.
  ///
  /// In en, this message translates to:
  /// **'Add storage location'**
  String get addLocation;

  /// No description provided for @productPicture.
  ///
  /// In en, this message translates to:
  /// **'Product image'**
  String get productPicture;

  /// No description provided for @ownPhoto.
  ///
  /// In en, this message translates to:
  /// **'Your own photo'**
  String get ownPhoto;

  /// No description provided for @publicPicture.
  ///
  /// In en, this message translates to:
  /// **'Image from Open Food Facts'**
  String get publicPicture;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get takePhoto;

  /// No description provided for @noPictureChoice.
  ///
  /// In en, this message translates to:
  /// **'No image'**
  String get noPictureChoice;

  /// No description provided for @offlineTakeOutOnly.
  ///
  /// In en, this message translates to:
  /// **'Without a connection, only items that are known on the phone can be taken out.'**
  String get offlineTakeOutOnly;

  /// No description provided for @notInStock.
  ///
  /// In en, this message translates to:
  /// **'This product is not in stock at the moment.'**
  String get notInStock;

  /// No description provided for @nextProduct.
  ///
  /// In en, this message translates to:
  /// **'Next product'**
  String get nextProduct;

  /// No description provided for @takeFirst.
  ///
  /// In en, this message translates to:
  /// **'Take out first'**
  String get takeFirst;

  /// No description provided for @takeFromThis.
  ///
  /// In en, this message translates to:
  /// **'Take from this package'**
  String get takeFromThis;

  /// No description provided for @chooseOtherPackage.
  ///
  /// In en, this message translates to:
  /// **'Choose another package'**
  String get chooseOtherPackage;

  /// No description provided for @packageLess.
  ///
  /// In en, this message translates to:
  /// **'− package'**
  String get packageLess;

  /// No description provided for @packageMore.
  ///
  /// In en, this message translates to:
  /// **'+ package'**
  String get packageMore;

  /// No description provided for @piecesPerPackageIs.
  ///
  /// In en, this message translates to:
  /// **'Pieces per package: {n}'**
  String piecesPerPackageIs({required Object n});

  /// No description provided for @rememberedSize.
  ///
  /// In en, this message translates to:
  /// **'Remembered so far: {size}.'**
  String rememberedSize({required Object size});

  /// No description provided for @sizeInName.
  ///
  /// In en, this message translates to:
  /// **'The name says {amount}. Is that the content of one package?'**
  String sizeInName({required Object amount});

  /// No description provided for @acceptNumber.
  ///
  /// In en, this message translates to:
  /// **'Accept {n}'**
  String acceptNumber({required Object n});

  /// No description provided for @quantity.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get quantity;

  /// No description provided for @stillMissing.
  ///
  /// In en, this message translates to:
  /// **'Still missing: {what}'**
  String stillMissing({required Object what});

  /// No description provided for @storePieces.
  ///
  /// In en, this message translates to:
  /// **'Store {amount}'**
  String storePieces({required Object amount});

  /// No description provided for @opened.
  ///
  /// In en, this message translates to:
  /// **'Opened'**
  String get opened;

  /// No description provided for @addressSaved.
  ///
  /// In en, this message translates to:
  /// **'Address saved'**
  String get addressSaved;

  /// No description provided for @loggedIn.
  ///
  /// In en, this message translates to:
  /// **'Logged in'**
  String get loggedIn;

  /// No description provided for @loggedInAs.
  ///
  /// In en, this message translates to:
  /// **'Logged in as {name}'**
  String loggedInAs({required Object name});

  /// No description provided for @userNotLoaded.
  ///
  /// In en, this message translates to:
  /// **'User not loaded'**
  String get userNotLoaded;

  /// No description provided for @historyHint.
  ///
  /// In en, this message translates to:
  /// **'Who changed what and when'**
  String get historyHint;

  /// No description provided for @users.
  ///
  /// In en, this message translates to:
  /// **'Users'**
  String get users;

  /// No description provided for @usersHint.
  ///
  /// In en, this message translates to:
  /// **'Create, block, password and rights'**
  String get usersHint;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @productsHint.
  ///
  /// In en, this message translates to:
  /// **'Everything that has ever been scanned, even without stock'**
  String get productsHint;

  /// No description provided for @recipeNeedsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Enter diet and allergies'**
  String get recipeNeedsEmpty;

  /// No description provided for @maintenanceTasks.
  ///
  /// In en, this message translates to:
  /// **'Maintenance tasks'**
  String get maintenanceTasks;

  /// No description provided for @maintenanceHint.
  ///
  /// In en, this message translates to:
  /// **'For example changing filters. What is due is shown on “Home”.'**
  String get maintenanceHint;

  /// No description provided for @server.
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get server;

  /// No description provided for @saveAddress.
  ///
  /// In en, this message translates to:
  /// **'Save address'**
  String get saveAddress;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @showOcr.
  ///
  /// In en, this message translates to:
  /// **'Show raw OCR text'**
  String get showOcr;

  /// No description provided for @showOcrHint.
  ///
  /// In en, this message translates to:
  /// **'Shows what is read when scanning the best before date.'**
  String get showOcrHint;

  /// No description provided for @ocrLabHint.
  ///
  /// In en, this message translates to:
  /// **'Try out reading best before dates without storing anything.'**
  String get ocrLabHint;

  /// No description provided for @logOutHint.
  ///
  /// In en, this message translates to:
  /// **'You will return to the login page.'**
  String get logOutHint;

  /// No description provided for @logOutQuestion.
  ///
  /// In en, this message translates to:
  /// **'Log out?'**
  String get logOutQuestion;

  /// No description provided for @logOut.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get logOut;

  /// No description provided for @shoppingEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing to buy. Products appear here as soon as they fall below their minimum stock. You can set the minimum stock under “Options → Products”.'**
  String get shoppingEmpty;

  /// No description provided for @roleAdmin.
  ///
  /// In en, this message translates to:
  /// **'Administrator'**
  String get roleAdmin;

  /// No description provided for @roleUser.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get roleUser;

  /// No description provided for @userCanLogIn.
  ///
  /// In en, this message translates to:
  /// **'{name} can log in now'**
  String userCanLogIn({required Object name});

  /// No description provided for @thisIsYou.
  ///
  /// In en, this message translates to:
  /// **'This is you. Only another administrator can block you or change your rights.'**
  String get thisIsYou;

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get newPassword;

  /// No description provided for @newPasswordLogsOut.
  ///
  /// In en, this message translates to:
  /// **'Ends the login on all devices'**
  String get newPasswordLogsOut;

  /// No description provided for @newPasswordNextLogin.
  ///
  /// In en, this message translates to:
  /// **'Applies from the next login'**
  String get newPasswordNextLogin;

  /// No description provided for @revokeAdmin.
  ///
  /// In en, this message translates to:
  /// **'Remove administrator rights'**
  String get revokeAdmin;

  /// No description provided for @revokeAdminHint.
  ///
  /// In en, this message translates to:
  /// **'Can still store and use products'**
  String get revokeAdminHint;

  /// No description provided for @makeAdmin.
  ///
  /// In en, this message translates to:
  /// **'Make administrator'**
  String get makeAdmin;

  /// No description provided for @makeAdminHint.
  ///
  /// In en, this message translates to:
  /// **'Can then also manage users and products'**
  String get makeAdminHint;

  /// No description provided for @block.
  ///
  /// In en, this message translates to:
  /// **'Block'**
  String get block;

  /// No description provided for @blockHint.
  ///
  /// In en, this message translates to:
  /// **'Loses access immediately'**
  String get blockHint;

  /// No description provided for @unblock.
  ///
  /// In en, this message translates to:
  /// **'Unblock'**
  String get unblock;

  /// No description provided for @unblockHint.
  ///
  /// In en, this message translates to:
  /// **'Can log in again'**
  String get unblockHint;

  /// No description provided for @ownPasswordSaved.
  ///
  /// In en, this message translates to:
  /// **'New password saved. Please log in again with it.'**
  String get ownPasswordSaved;

  /// No description provided for @passwordSaved.
  ///
  /// In en, this message translates to:
  /// **'New password for {name} saved'**
  String passwordSaved({required Object name});

  /// No description provided for @makeAdminQuestion.
  ///
  /// In en, this message translates to:
  /// **'Make {name} an administrator?'**
  String makeAdminQuestion({required Object name});

  /// No description provided for @makeAdminWarning.
  ///
  /// In en, this message translates to:
  /// **'Administrators can do everything, including blocking other users and changing their passwords.'**
  String get makeAdminWarning;

  /// No description provided for @giveRights.
  ///
  /// In en, this message translates to:
  /// **'Give rights'**
  String get giveRights;

  /// No description provided for @blockQuestion.
  ///
  /// In en, this message translates to:
  /// **'Block {name}?'**
  String blockQuestion({required Object name});

  /// No description provided for @blockWarning.
  ///
  /// In en, this message translates to:
  /// **'The login ends on all devices. Everything entered is kept, and unblocking is possible at any time.'**
  String get blockWarning;

  /// No description provided for @newUser.
  ///
  /// In en, this message translates to:
  /// **'New user'**
  String get newUser;

  /// No description provided for @userYou.
  ///
  /// In en, this message translates to:
  /// **'{name} (you)'**
  String userYou({required Object name});

  /// No description provided for @saveAnyway.
  ///
  /// In en, this message translates to:
  /// **'Save anyway'**
  String get saveAnyway;

  /// No description provided for @unclearPassword.
  ///
  /// In en, this message translates to:
  /// **'{message}\nIt is not clear whether the new password already applies.'**
  String unclearPassword({required Object message});

  /// No description provided for @newPasswordFor.
  ///
  /// In en, this message translates to:
  /// **'New password for {name}'**
  String newPasswordFor({required Object name});

  /// No description provided for @ownPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'After that you have to log in again with the new password, also on this phone. Waiting entries are kept.'**
  String get ownPasswordHint;

  /// No description provided for @passwordHint.
  ///
  /// In en, this message translates to:
  /// **'After that, {name} has to log in again on all devices.'**
  String passwordHint({required Object name});

  /// No description provided for @usernameRules.
  ///
  /// In en, this message translates to:
  /// **'At least 3 characters: letters a to z, digits, dot, _ and -'**
  String get usernameRules;

  /// No description provided for @atLeast.
  ///
  /// In en, this message translates to:
  /// **'At least {n} characters'**
  String atLeast({required Object n});

  /// No description provided for @atLeastSoFar.
  ///
  /// In en, this message translates to:
  /// **'At least {n} characters, {count} so far'**
  String atLeastSoFar({required Object count, required Object n});

  /// No description provided for @atMost.
  ///
  /// In en, this message translates to:
  /// **'At most {n} characters'**
  String atMost({required Object n});

  /// No description provided for @adminHint.
  ///
  /// In en, this message translates to:
  /// **'Can also manage users and products'**
  String get adminHint;

  /// No description provided for @barcodeAt.
  ///
  /// In en, this message translates to:
  /// **'Barcode {position}, {barcode}'**
  String barcodeAt({required Object barcode, required Object position});

  /// No description provided for @cameraDenied.
  ///
  /// In en, this message translates to:
  /// **'Without camera permission, you can only enter things by hand.'**
  String get cameraDenied;

  /// No description provided for @openSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get openSettings;

  /// No description provided for @restartCamera.
  ///
  /// In en, this message translates to:
  /// **'Restart camera'**
  String get restartCamera;

  /// No description provided for @tapBarcode.
  ///
  /// In en, this message translates to:
  /// **'Tap a barcode or hold it in the middle'**
  String get tapBarcode;

  /// No description provided for @tapOrHold.
  ///
  /// In en, this message translates to:
  /// **'Hold briefly or tap another one'**
  String get tapOrHold;

  /// No description provided for @zoom.
  ///
  /// In en, this message translates to:
  /// **'Zoom'**
  String get zoom;

  /// No description provided for @lightOff.
  ///
  /// In en, this message translates to:
  /// **'Light off'**
  String get lightOff;

  /// No description provided for @lightOn.
  ///
  /// In en, this message translates to:
  /// **'Light on'**
  String get lightOn;

  /// No description provided for @stockReloaded.
  ///
  /// In en, this message translates to:
  /// **'The stock has been reloaded. Please check your input again.'**
  String get stockReloaded;

  /// No description provided for @unclearCorrection.
  ///
  /// In en, this message translates to:
  /// **'It is not clear whether the correction arrived. “Try again” will not count it twice.'**
  String get unclearCorrection;

  /// No description provided for @stockChange.
  ///
  /// In en, this message translates to:
  /// **'From {before} to {after}, that is {n}'**
  String stockChange({
    required Object after,
    required Object before,
    required Object n,
  });

  /// No description provided for @correctStock.
  ///
  /// In en, this message translates to:
  /// **'Correct stock'**
  String get correctStock;

  /// No description provided for @howMuchReally.
  ///
  /// In en, this message translates to:
  /// **'How much {name} is really there?'**
  String howMuchReally({required Object name});

  /// No description provided for @sameButListed.
  ///
  /// In en, this message translates to:
  /// **'This is what {app} already has, but “Stock” still lists {listed}.'**
  String sameButListed({required Object app, required Object listed});

  /// No description provided for @sameStock.
  ///
  /// In en, this message translates to:
  /// **'This is what {app} already has.'**
  String sameStock({required Object app});

  /// No description provided for @reason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get reason;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @whichMissingOne.
  ///
  /// In en, this message translates to:
  /// **'Which one is missing?'**
  String get whichMissingOne;

  /// No description provided for @whichMissing.
  ///
  /// In en, this message translates to:
  /// **'Which {n} are missing?'**
  String whichMissing({required Object n});

  /// No description provided for @chosenOf.
  ///
  /// In en, this message translates to:
  /// **'Selected: {n} of {all}'**
  String chosenOf({required Object all, required Object n});

  /// No description provided for @discardChanges.
  ///
  /// In en, this message translates to:
  /// **'Discard changes?'**
  String get discardChanges;

  /// No description provided for @keepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get keepEditing;

  /// No description provided for @notProtected.
  ///
  /// In en, this message translates to:
  /// **'Connection is not protected'**
  String get notProtected;

  /// No description provided for @notProtectedText.
  ///
  /// In en, this message translates to:
  /// **'{address} is not in your home network. Username and password are sent unencrypted over the internet, others could read them.\n\nIf the server supports https, enter the address with “https://” at the beginning.'**
  String notProtectedText({required Object address});

  /// No description provided for @whichPackage.
  ///
  /// In en, this message translates to:
  /// **'From which package?'**
  String get whichPackage;

  /// No description provided for @firstToExpire.
  ///
  /// In en, this message translates to:
  /// **'The one that expires first'**
  String get firstToExpire;

  /// No description provided for @standard.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get standard;

  /// No description provided for @waitingForServer.
  ///
  /// In en, this message translates to:
  /// **'still waiting for the server'**
  String get waitingForServer;

  /// No description provided for @remembersForProduct.
  ///
  /// In en, this message translates to:
  /// **'{app} remembers the number for this product.'**
  String remembersForProduct({required Object app});

  /// No description provided for @howManyInPackage.
  ///
  /// In en, this message translates to:
  /// **'How many pieces are in one package?'**
  String get howManyInPackage;

  /// No description provided for @otherNumber.
  ///
  /// In en, this message translates to:
  /// **'Other number'**
  String get otherNumber;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @alreadyTakenQuestion.
  ///
  /// In en, this message translates to:
  /// **'Was something already taken out?'**
  String get alreadyTakenQuestion;

  /// No description provided for @yesNothingLeft.
  ///
  /// In en, this message translates to:
  /// **'Yes, nothing is left'**
  String get yesNothingLeft;

  /// No description provided for @productOpened.
  ///
  /// In en, this message translates to:
  /// **'Product opened'**
  String get productOpened;

  /// No description provided for @howLongOpened.
  ///
  /// In en, this message translates to:
  /// **'How many days does the product keep after opening?'**
  String get howLongOpened;

  /// No description provided for @cannotKeepLonger.
  ///
  /// In en, this message translates to:
  /// **'Opening a product cannot make it keep longer.'**
  String get cannotKeepLonger;

  /// No description provided for @newDate.
  ///
  /// In en, this message translates to:
  /// **'New best before date: {date}'**
  String newDate({required Object date});

  /// No description provided for @less.
  ///
  /// In en, this message translates to:
  /// **'Less'**
  String get less;

  /// No description provided for @enterNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a number'**
  String get enterNumber;

  /// No description provided for @more.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get more;

  /// No description provided for @sizeFromPublic.
  ///
  /// In en, this message translates to:
  /// **'{amount}, according to Open Food Facts'**
  String sizeFromPublic({required Object amount});

  /// No description provided for @otherSize.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get otherSize;

  /// No description provided for @sizeSuggested.
  ///
  /// In en, this message translates to:
  /// **'According to Open Food Facts there are {n}. Please tap the right number.'**
  String sizeSuggested({required Object n});

  /// No description provided for @barcodeAlreadyHere.
  ///
  /// In en, this message translates to:
  /// **'This product already has the barcode {barcode}.'**
  String barcodeAlreadyHere({required Object barcode});

  /// No description provided for @addBarcodeHint.
  ///
  /// In en, this message translates to:
  /// **'The barcode {barcode} will then belong to this product.'**
  String addBarcodeHint({required Object barcode});

  /// No description provided for @barcodeAdded.
  ///
  /// In en, this message translates to:
  /// **'Barcode {barcode} added, {size}.'**
  String barcodeAdded({required Object barcode, required Object size});

  /// No description provided for @sameProduct.
  ///
  /// In en, this message translates to:
  /// **'{message}. Is this the same product?'**
  String sameProduct({required Object message});

  /// No description provided for @mergedHere.
  ///
  /// In en, this message translates to:
  /// **'“{product}” is now part of this product. There are {amount} in stock.'**
  String mergedHere({required Object amount, required Object product});

  /// No description provided for @remembersForOneBarcode.
  ///
  /// In en, this message translates to:
  /// **'{app} remembers the number for the barcode {barcode}.'**
  String remembersForOneBarcode({required Object app, required Object barcode});

  /// No description provided for @removeBarcodeQuestion.
  ///
  /// In en, this message translates to:
  /// **'Remove barcode?'**
  String get removeBarcodeQuestion;

  /// No description provided for @removeBarcodeHint.
  ///
  /// In en, this message translates to:
  /// **'The next time it is scanned, {barcode} will be unknown again. The stock does not change.'**
  String removeBarcodeHint({required Object barcode});

  /// No description provided for @barcodeRemoved.
  ///
  /// In en, this message translates to:
  /// **'Barcode {barcode} removed.'**
  String barcodeRemoved({required Object barcode});

  /// No description provided for @noBarcodeYet.
  ///
  /// In en, this message translates to:
  /// **'None yet'**
  String get noBarcodeYet;

  /// No description provided for @barcodes.
  ///
  /// In en, this message translates to:
  /// **'Barcodes'**
  String get barcodes;

  /// No description provided for @furtherBarcodes.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get furtherBarcodes;

  /// No description provided for @noBarcode.
  ///
  /// In en, this message translates to:
  /// **'This product has no barcode.'**
  String get noBarcode;

  /// No description provided for @mergeWithOther.
  ///
  /// In en, this message translates to:
  /// **'Merge with another product'**
  String get mergeWithOther;

  /// No description provided for @changeBarcode.
  ///
  /// In en, this message translates to:
  /// **'Change barcode {barcode}'**
  String changeBarcode({required Object barcode});

  /// No description provided for @changeSize.
  ///
  /// In en, this message translates to:
  /// **'Change package size'**
  String get changeSize;

  /// No description provided for @cameraNotOpening.
  ///
  /// In en, this message translates to:
  /// **'The camera cannot be opened: {error}'**
  String cameraNotOpening({required Object error});

  /// No description provided for @photoNotReadable.
  ///
  /// In en, this message translates to:
  /// **'The photo cannot be read: {error}'**
  String photoNotReadable({required Object error});

  /// No description provided for @searchingPicture.
  ///
  /// In en, this message translates to:
  /// **'The server is searching Open Food Facts …'**
  String get searchingPicture;

  /// No description provided for @noPublicPicture.
  ///
  /// In en, this message translates to:
  /// **'Open Food Facts has no image of this product.'**
  String get noPublicPicture;

  /// No description provided for @fetchingPicture.
  ///
  /// In en, this message translates to:
  /// **'The server is fetching the image. This takes up to 20 seconds.'**
  String get fetchingPicture;

  /// No description provided for @pictureAccepted.
  ///
  /// In en, this message translates to:
  /// **'Image accepted.'**
  String get pictureAccepted;

  /// No description provided for @takeThisPicture.
  ///
  /// In en, this message translates to:
  /// **'Use this image?'**
  String get takeThisPicture;

  /// No description provided for @pictureReplaced.
  ///
  /// In en, this message translates to:
  /// **'The current image will be lost.'**
  String get pictureReplaced;

  /// No description provided for @replace.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get replace;

  /// No description provided for @cameraOpening.
  ///
  /// In en, this message translates to:
  /// **'Opening the camera …'**
  String get cameraOpening;

  /// No description provided for @photoUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading the photo …'**
  String get photoUploading;

  /// No description provided for @photoSaved.
  ///
  /// In en, this message translates to:
  /// **'Photo saved.'**
  String get photoSaved;

  /// No description provided for @removePictureQuestion.
  ///
  /// In en, this message translates to:
  /// **'Remove image?'**
  String get removePictureQuestion;

  /// No description provided for @removePictureHint.
  ///
  /// In en, this message translates to:
  /// **'The image will be deleted on the server.'**
  String get removePictureHint;

  /// No description provided for @pictureRemoving.
  ///
  /// In en, this message translates to:
  /// **'Removing the image …'**
  String get pictureRemoving;

  /// No description provided for @pictureRemoved.
  ///
  /// In en, this message translates to:
  /// **'Image removed.'**
  String get pictureRemoved;

  /// No description provided for @uploadAgain.
  ///
  /// In en, this message translates to:
  /// **'Upload photo again'**
  String get uploadAgain;

  /// No description provided for @removePicture.
  ///
  /// In en, this message translates to:
  /// **'Remove image'**
  String get removePicture;

  /// No description provided for @cropPicture.
  ///
  /// In en, this message translates to:
  /// **'Crop image'**
  String get cropPicture;

  /// No description provided for @crop.
  ///
  /// In en, this message translates to:
  /// **'Crop'**
  String get crop;

  /// No description provided for @cropHint.
  ///
  /// In en, this message translates to:
  /// **'Drag the corners or edges until only the product is left.'**
  String get cropHint;

  /// No description provided for @wholePicture.
  ///
  /// In en, this message translates to:
  /// **'Whole image'**
  String get wholePicture;

  /// No description provided for @cropFailed.
  ///
  /// In en, this message translates to:
  /// **'The image could not be cropped.'**
  String get cropFailed;

  /// No description provided for @fetchPicture.
  ///
  /// In en, this message translates to:
  /// **'Get image from Open Food Facts'**
  String get fetchPicture;

  /// No description provided for @pictureLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading image …'**
  String get pictureLoading;

  /// No description provided for @pictureNotShown.
  ///
  /// In en, this message translates to:
  /// **'The image cannot be shown right now. You can still use it, the server will fetch it itself.'**
  String get pictureNotShown;

  /// No description provided for @loadAgain.
  ///
  /// In en, this message translates to:
  /// **'Load again'**
  String get loadAgain;

  /// No description provided for @address.
  ///
  /// In en, this message translates to:
  /// **'{app} address'**
  String address({required Object app});

  /// No description provided for @checking.
  ///
  /// In en, this message translates to:
  /// **'Checking …'**
  String get checking;

  /// No description provided for @checkConnection.
  ///
  /// In en, this message translates to:
  /// **'Check connection'**
  String get checkConnection;

  /// No description provided for @expiryDate.
  ///
  /// In en, this message translates to:
  /// **'Best before date'**
  String get expiryDate;

  /// No description provided for @sortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get sortBy;

  /// No description provided for @reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// No description provided for @choosePeriod.
  ///
  /// In en, this message translates to:
  /// **'Choose period'**
  String get choosePeriod;

  /// No description provided for @notCurrent.
  ///
  /// In en, this message translates to:
  /// **'Not up to date: {error}'**
  String notCurrent({required Object error});

  /// No description provided for @expiredDays.
  ///
  /// In en, this message translates to:
  /// **'expired {n} days ago'**
  String expiredDays({required Object n});

  /// No description provided for @expiredYesterday.
  ///
  /// In en, this message translates to:
  /// **'expired yesterday'**
  String get expiredYesterday;

  /// No description provided for @expiresToday.
  ///
  /// In en, this message translates to:
  /// **'expires today'**
  String get expiresToday;

  /// No description provided for @openWaiting.
  ///
  /// In en, this message translates to:
  /// **'Tap the waiting entries on the home page to sort this out.'**
  String get openWaiting;

  /// No description provided for @refusedCount.
  ///
  /// In en, this message translates to:
  /// **'{n} refused, please have a look'**
  String refusedCount({required num n});

  /// No description provided for @tapToView.
  ///
  /// In en, this message translates to:
  /// **'Tap to view'**
  String get tapToView;

  /// No description provided for @sendingFailed.
  ///
  /// In en, this message translates to:
  /// **'There was an error while sending. It will be tried again.'**
  String get sendingFailed;

  /// No description provided for @offlineAsOf.
  ///
  /// In en, this message translates to:
  /// **'No connection. As of {time}.'**
  String offlineAsOf({required Object time});

  /// No description provided for @discardPictures.
  ///
  /// In en, this message translates to:
  /// **'Discard images?'**
  String get discardPictures;

  /// No description provided for @discardPicturesHint.
  ///
  /// In en, this message translates to:
  /// **'Everything stays stored, only the images will not be sent any more.'**
  String get discardPicturesHint;

  /// No description provided for @continueWithoutPicture.
  ///
  /// In en, this message translates to:
  /// **'Continue without image'**
  String get continueWithoutPicture;

  /// No description provided for @sendPictureAgain.
  ///
  /// In en, this message translates to:
  /// **'Send image again'**
  String get sendPictureAgain;

  /// No description provided for @picturesForAddress.
  ///
  /// In en, this message translates to:
  /// **'Product images are waiting for the address {server}. They will only be sent when this address is set again.'**
  String picturesForAddress({required Object server});

  /// No description provided for @discardPicturesButton.
  ///
  /// In en, this message translates to:
  /// **'Discard images'**
  String get discardPicturesButton;
}

class _TextsDelegate extends LocalizationsDelegate<Texts> {
  const _TextsDelegate();

  @override
  Future<Texts> load(Locale locale) {
    return SynchronousFuture<Texts>(lookupTexts(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'de',
    'en',
    'es',
    'fr',
    'it',
    'ja',
    'ko',
    'nl',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_TextsDelegate old) => false;
}

Texts lookupTexts(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return TextsDe();
    case 'en':
      return TextsEn();
    case 'es':
      return TextsEs();
    case 'fr':
      return TextsFr();
    case 'it':
      return TextsIt();
    case 'ja':
      return TextsJa();
    case 'ko':
      return TextsKo();
    case 'nl':
      return TextsNl();
  }

  throw FlutterError(
    'Texts.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
