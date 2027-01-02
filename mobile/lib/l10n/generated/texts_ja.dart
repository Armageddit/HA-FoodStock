// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'texts.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class TextsJa extends Texts {
  TextsJa([String locale = 'ja']) : super(locale);

  @override
  String get languageName => '日本語';

  @override
  String get languageFlag => '🇯🇵';

  @override
  String get language => '言語';

  @override
  String get languageOfPhone => '端末の設定に合わせる';

  @override
  String date({
    required Object d,
    required Object dd,
    required String m,
    required Object mm,
    required Object yyyy,
  }) {
    return '$yyyy年$m月$d日';
  }

  @override
  String dayAndTime({required Object day, required Object time}) {
    return '$day $time';
  }

  @override
  String pieces({required num n}) {
    return '$n個';
  }

  @override
  String get piecesUnit => '個';

  @override
  String amountOf({required Object amount, required Object part}) {
    return '$amount中$part';
  }

  @override
  String inStockAmount({required Object amount}) {
    return '在庫: $amount';
  }

  @override
  String packages({required num n}) {
    return '$nパッケージ';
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
    return '$packagesと$rest = $total';
  }

  @override
  String get left => '左';

  @override
  String get right => '右';

  @override
  String get top => '上';

  @override
  String get bottom => '下';

  @override
  String nthFromLeft({required Object n}) {
    return '左から$n番目';
  }

  @override
  String nthFromTop({required Object n}) {
    return '上から$n番目';
  }

  @override
  String mergeUnclear({
    required Object amount,
    required Object source,
    required Object target,
  }) {
    return '「$source」はもうありません。「$target」に統合されたかどうかは確認できません。「$target」の現在の在庫: $amount';
  }

  @override
  String mergeFailed({required Object source, required Object target}) {
    return '「$source」はもうありません。「$target」には統合されていません。';
  }

  @override
  String get all => 'すべて';

  @override
  String get expired => '期限切れ';

  @override
  String get urgent => '至急';

  @override
  String get soon => 'もうすぐ';

  @override
  String get nothingExpiring => '今後14日以内に期限が切れるものはありません。';

  @override
  String get nothingExpired => '期限切れのものはありません。';

  @override
  String get nothingUrgent => '今日から3日以内に期限が切れるものはありません。';

  @override
  String get nothingSoon => '4～7日後に期限が切れるものはありません。';

  @override
  String undoTakeOutBy({required Object amount, required Object title}) {
    return '$title: 在庫が$amount増えます。賞味期限と保管場所は元のままです。';
  }

  @override
  String undoTakeOutTo({
    required Object amount,
    required Object before,
    required Object title,
  }) {
    return '$title: 在庫が$beforeから$amountに増えます。賞味期限と保管場所は元のままです。';
  }

  @override
  String putBackDone({required Object amount, required Object title}) {
    return '$titleを在庫に戻しました。在庫: $amount';
  }

  @override
  String get assignBarcode => 'バーコードを登録';

  @override
  String get assignBarcodeQuestion => 'バーコードを登録しますか？';

  @override
  String get assign => '登録';

  @override
  String assignBarcodeTo({required Object barcode, required Object product}) {
    return 'バーコード$barcodeを「$product」に登録します。';
  }

  @override
  String assignBarcodeToSize({
    required Object barcode,
    required Object product,
    required Object size,
  }) {
    return 'バーコード$barcodeを「$product」に登録します（$size）。';
  }

  @override
  String entriesStillWaiting({required num n}) {
    return '送信待ちの記録が$n件あります';
  }

  @override
  String entriesOfOthers({
    required num n,
    required Object name,
    required Object names,
  }) {
    return '記録した人: $names。ログインすると、$n件が「$name」の名前で送信されます。\n\nそれを望まない場合は、先に正しい名前でログインしてください。';
  }

  @override
  String dateBy({required Object date, required Object who}) {
    return '$date、$whoさん';
  }

  @override
  String taskDone({required Object name}) {
    return '「$name」を完了しました。';
  }

  @override
  String taskDoneNext({required Object date, required Object name}) {
    return '「$name」を完了しました。次の予定日は$dateです。';
  }

  @override
  String taskOpen({required Object name}) {
    return '「$name」を未完了に戻しました。';
  }

  @override
  String taskOpenDue({required Object date, required Object name}) {
    return '「$name」を未完了に戻しました。予定日は$dateです。';
  }

  @override
  String daysWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '日');
    return '$_temp0';
  }

  @override
  String weeksWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '週間');
    return '$_temp0';
  }

  @override
  String monthsWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: 'か月');
    return '$_temp0';
  }

  @override
  String yearsWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '年');
    return '$_temp0';
  }

  @override
  String everyDays({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n日ごと',
      one: '毎日',
    );
    return '$_temp0';
  }

  @override
  String everyWeeks({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n週間ごと',
      one: '毎週',
    );
    return '$_temp0';
  }

  @override
  String everyMonths({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$nか月ごと',
      one: '毎月',
    );
    return '$_temp0';
  }

  @override
  String everyYears({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n年ごと',
      one: '毎年',
    );
    return '$_temp0';
  }

  @override
  String removedWithStock({required Object stock}) {
    return '削除済み、$stock';
  }

  @override
  String minimumIs({required Object n}) {
    return '最低在庫$n';
  }

  @override
  String idealIs({required Object n}) {
    return '理想在庫$n';
  }

  @override
  String mergeLosesOne({required Object product, required Object what}) {
    return '「$product」の$whatはなくなります。';
  }

  @override
  String mergeLosesBoth({
    required Object ideal,
    required Object minimum,
    required Object product,
  }) {
    return '「$product」の$minimumと$idealはなくなります。';
  }

  @override
  String mergeStockLess({required Object after, required Object amount}) {
    return 'そちらでは、追加した数より$amount多く取り出されています。統合後の在庫は$afterです。';
  }

  @override
  String mergeStockMore({
    required Object after,
    required Object amount,
    required num n,
  }) {
    return '$amountが加わり、統合後の在庫は$afterになります。6個入りを1と数えている場合は、そのままになります。数量はあとで「修正」から変更できます。';
  }

  @override
  String storeTitle({required Object n, required Object title}) {
    return '$title × $nを在庫に追加';
  }

  @override
  String takeOutTitle({required Object n, required Object title}) {
    return '$title × $nを取り出す';
  }

  @override
  String fromPackage({required Object package}) {
    return 'パッケージ$packageから';
  }

  @override
  String packageNumber({required Object n}) {
    return '$n番';
  }

  @override
  String stillListed({required Object amount, required Object app}) {
    return '「在庫」にはまだ$amountあります。どのパッケージがないのか、$appにはわかりません。';
  }

  @override
  String get stillListedFix => '「修正」から取り除けます。';

  @override
  String get packageNotAvailable => '選んだパッケージはもう選べません。';

  @override
  String get firstAgain => '期限が最も近いものに戻りました。';

  @override
  String openedHalf({required Object error, required Object title}) {
    return '$title × 1を取り出しましたが、新しい賞味期限での登録がまだです: $error 送信待ちの記録で確認できます。';
  }

  @override
  String get queuedLater => '端末に保存しました。あとで送信します。';

  @override
  String get queuedBehindRefused => '端末に保存しました。拒否された前の記録のあとに送信します。';

  @override
  String productKnown({required Object n}) {
    return '登録済み、現在の在庫: $n';
  }

  @override
  String productRemoved({required Object n}) {
    return '削除済み、現在の在庫: $n';
  }

  @override
  String isAdminNow({required Object name}) {
    return '$nameさんを管理者にしました';
  }

  @override
  String isUserNow({required Object name}) {
    return '$nameさんを一般ユーザーにしました';
  }

  @override
  String isUnblocked({required Object name}) {
    return '$nameさんのブロックを解除しました';
  }

  @override
  String isBlocked({required Object name}) {
    return '$nameさんをブロックしました';
  }

  @override
  String get blocked => 'ブロック中';

  @override
  String get reasonCounted => '数え直した';

  @override
  String get reasonThrownAway => '捨てた';

  @override
  String get reasonGivenAway => '人にあげた';

  @override
  String changeLess({required Object change}) {
    return '$change減ります。';
  }

  @override
  String changeMoreListed({required Object change, required Object listed}) {
    return '$change増えます。「在庫」にはまだ$listedあります。';
  }

  @override
  String changeMore({required Object change}) {
    return '$change増えます（賞味期限なし）。';
  }

  @override
  String takenFromThis({required Object amount, required num n}) {
    return '以前に$amountが先に取り出されています。このパッケージから取り出しましたか？';
  }

  @override
  String takenFromThese({
    required Object amount,
    required num n,
    required Object quantity,
  }) {
    return '以前に$amountが先に取り出されています。この$quantity個から取り出しましたか？';
  }

  @override
  String takenMore({required Object amount}) {
    return '「はい」を選ぶと、これはすべて使用済みになり、まだ$amount足りません。';
  }

  @override
  String noThereAre({required num n}) {
    return 'いいえ、$n個あります';
  }

  @override
  String yesLeft({required num n}) {
    return 'はい、残りは$n個です';
  }

  @override
  String perPackage({required Object amount}) {
    return '1パッケージ$amount';
  }

  @override
  String barcodeSize({required Object barcode, required Object size}) {
    return 'バーコード$barcode: $size。';
  }

  @override
  String sizeNotSaved({
    required Object barcode,
    required Object error,
    required Object n,
  }) {
    return 'パッケージの個数（$n）だけがまだ保存されていません: $error\n上のバーコード$barcodeで変更できます。';
  }

  @override
  String barcodesSame({required Object amount, required Object n}) {
    return 'バーコード$n件、それぞれ$amount';
  }

  @override
  String barcodesDifferent({
    required Object first,
    required Object last,
    required Object n,
  }) {
    return 'バーコード$n件、$first、$last';
  }

  @override
  String barcodeAndMore({required Object barcode, required num n}) {
    return '$barcode、ほか$n件';
  }

  @override
  String showProducts({required num n}) {
    return '$n件の商品を表示';
  }

  @override
  String nextDays({required Object n}) {
    return '今後$n日';
  }

  @override
  String lastDays({required Object n}) {
    return '過去$n日';
  }

  @override
  String olderThanDays({required Object n}) {
    return '$n日より前';
  }

  @override
  String get lastStored => '最後に追加した日';

  @override
  String daysLeft({required num n}) {
    return 'あと$n日';
  }

  @override
  String entriesKept({required num n}) {
    return 'この端末に送信待ちの記録が$n件あります。記録は保持されます。';
  }

  @override
  String entriesNotSentHere({required num n}) {
    return 'この商品の記録$n件がまだサーバーに届いていません。';
  }

  @override
  String entriesNotSent({required num n, required Object product}) {
    return '「$product」の記録$n件がまだサーバーに届いていません。';
  }

  @override
  String sentWhenReachable({required num n}) {
    return 'サーバーにつながり次第、送信します';
  }

  @override
  String entriesElsewhere({required num n}) {
    return '別のサーバーアドレスの記録が$n件';
  }

  @override
  String entriesWaiting({required num n}) {
    return '送信待ちの記録が$n件';
  }

  @override
  String get todayInText => '今日';

  @override
  String picturesWaiting({required num n}) {
    return '商品画像$n件を、サーバーにつながり次第、保存します。';
  }

  @override
  String pictureMissing({required Object error, required Object product}) {
    return '「$product」を在庫に追加しましたが、画像がありません: $error 「オプション → 商品」からあとで追加することもできます。';
  }

  @override
  String get vegetarian => 'ベジタリアン';

  @override
  String get vegan => 'ヴィーガン';

  @override
  String get glutenFree => 'グルテンフリー';

  @override
  String get lactoseFree => '乳糖フリー';

  @override
  String get nuts => 'ナッツ類';

  @override
  String get peanuts => '落花生';

  @override
  String get milk => '乳';

  @override
  String get eggs => '卵';

  @override
  String get soy => '大豆';

  @override
  String get fish => '魚';

  @override
  String get crustaceans => '甲殻類';

  @override
  String get molluscs => '軟体動物（貝・いかなど）';

  @override
  String get celery => 'セロリ';

  @override
  String get mustard => 'マスタード';

  @override
  String get sesame => 'ごま';

  @override
  String get lupin => 'ルピナス豆';

  @override
  String get sulphites => '亜硫酸塩';

  @override
  String get gluten => 'グルテン';

  @override
  String without({required Object what}) {
    return '$whatなし';
  }

  @override
  String get promptNeeds => '次の条件はすべてのレシピに当てはまり、ほかの何よりも優先してください:';

  @override
  String promptDiet({required Object list}) {
    return '食事: $list';
  }

  @override
  String promptAllergies({required Object list}) {
    return 'アレルギー（微量でも不可）: $list';
  }

  @override
  String promptOther({required Object text}) {
    return 'そのほか: $text';
  }

  @override
  String get promptSkip => '在庫の食品でも、条件に合わないものは期限が近くても使わないでください。';

  @override
  String get promptCheck => 'パッケージの原材料表示を確認する必要がある商品を挙げてください。';

  @override
  String get sessionExpired => 'ログインの有効期限が切れました。もう一度ログインしてください。';

  @override
  String savedLoginUnreadable({required Object error}) {
    return '保存されたログイン情報を読み取れません: $error';
  }

  @override
  String get start => 'ホーム';

  @override
  String get scan => 'スキャン';

  @override
  String get stock => '在庫';

  @override
  String get options => 'オプション';

  @override
  String packagesNone({required Object amount}) {
    return '$amount、1パッケージに満たない数です';
  }

  @override
  String get noCamera => 'カメラが見つかりません';

  @override
  String get cameraError => 'カメラのエラー';

  @override
  String get cameraNotStarting => 'カメラが起動しません。';

  @override
  String cameraErrorDetails({required Object error}) {
    return 'カメラのエラー: $error';
  }

  @override
  String get cameraStalled => 'カメラの映像が止まりました。';

  @override
  String get enterAddress => 'アドレスを入力してください';

  @override
  String get invalidAddress => 'アドレスが正しくありません。例: 192.168.1.10:8000';

  @override
  String get otherServerLogin => 'このアドレスではまだログインしていません。もう一度ログインしてください。';

  @override
  String get noLoginToken => 'サーバーからログイントークンが送られてきませんでした。';

  @override
  String get pleaseLogIn => 'もう一度ログインしてください。';

  @override
  String get adminsOnly => 'この操作は管理者だけができます。';

  @override
  String checkNoHttps({required Object message}) {
    return '$message\nhttpsを使わないと、インターネット上でパスワードを読み取られるおそれがあります。';
  }

  @override
  String get checkNoDatabase => 'サーバーは動いていますが、データベースに接続できません。';

  @override
  String checkNotOurs({required Object app, required Object status}) {
    return 'このアドレスに$appはありません（HTTP $status）。';
  }

  @override
  String get checkOk => '接続しました。サーバーとデータベースが応答しています。';

  @override
  String get checkLoginValid => '接続しました。保存されたログインは有効です。';

  @override
  String get checkLoginExpired => '接続しましたが、保存されたログインの有効期限が切れています。';

  @override
  String checkLoginUnknown({required Object status}) {
    return '接続しました。ログインは確認できませんでした（HTTP $status）。';
  }

  @override
  String unexpectedAnswer({required Object app}) {
    return '予期しない応答です。これは$appのアドレスですか？';
  }

  @override
  String serverStillBusy({required Object seconds}) {
    return '$seconds秒たってもサーバーの処理が終わりません。';
  }

  @override
  String serverNoAnswer({required Object seconds}) {
    return 'サーバーが応答しません（$seconds秒待ちました）。';
  }

  @override
  String get serverOffline => 'サーバーに接続できません。Wi-FiかVPNを確認してください。';

  @override
  String get tlsFailed => '安全な接続に失敗しました（証明書を確認してください）。';

  @override
  String get notAllowed => 'この操作の権限がありません。';

  @override
  String get notFound => '見つかりません。';

  @override
  String tooManyAttempts({required num n}) {
    return '試行回数が多すぎます。$n秒後にもう一度お試しください。';
  }

  @override
  String get tooManyAttemptsLater => '試行回数が多すぎます。あとでもう一度お試しください。';

  @override
  String serverError({required Object status}) {
    return 'サーバーエラー（HTTP $status）。';
  }

  @override
  String requestFailed({required Object status}) {
    return 'リクエストに失敗しました（HTTP $status）。';
  }

  @override
  String get taskChanged => 'その間に作業が変更されました。もう一度確認してください。';

  @override
  String get photoUnreadable => '端末の写真を読み取れません。';

  @override
  String get serverChanged => 'サーバーアドレスが変更されました。';

  @override
  String get queueUnreadable => '端末の送信待ちの記録を読み取れません。';

  @override
  String get queueNotSaved => '記録を端末に保存できませんでした。';

  @override
  String get appError => 'アプリで予期しないエラーが発生しました。続く場合は、記録を破棄してもう一度登録してください。';

  @override
  String get forChosenPackage => '特定のパッケージを選ぶ';

  @override
  String get forSettling => '先に取り出した分を調整する';

  @override
  String get entryWithoutProduct => 'この記録には商品がありません。破棄してもう一度登録してください。';

  @override
  String get productMissing => 'この商品はサーバーにありません。';

  @override
  String get productRemovedStore =>
      'この商品は削除されています。管理者は「オプション → 商品」のメニュー「削除した商品」から復元できます。復元後に在庫に追加できます。';

  @override
  String get noPicture => '画像がありません。';

  @override
  String get noConnection => '接続がありません。';

  @override
  String get notAPicture => '応答が画像ではありません。';

  @override
  String get forThis => 'この操作をする';

  @override
  String get forReducing => '在庫を減らす';

  @override
  String imageTypeNotAllowed({required Object app}) {
    return '$appで使える形式はJPEG、PNG、WebPだけです。';
  }

  @override
  String get photoTooLarge => '写真が10 MBを超えています。';

  @override
  String serverTooOld({
    required Object app,
    required Object version,
    required Object what,
  }) {
    return '$whatには、サーバーの$app $version以降が必要です。';
  }

  @override
  String get expiry => '期限';

  @override
  String get history => '変更履歴';

  @override
  String get undoTakeOut => '取り出しを取り消しますか？';

  @override
  String get putBack => '在庫に戻す';

  @override
  String unclearBooking({required Object message}) {
    return '$message 届いたかどうかは不明です。もう一度試しても二重には記録されません。';
  }

  @override
  String get noEntries => 'まだ記録がありません。';

  @override
  String get noMatch => '一致するものがありません。';

  @override
  String lastEntries({required Object n}) {
    return '最新の$n件だけを表示しています。';
  }

  @override
  String get undo => '元に戻す';

  @override
  String get stored => '在庫に追加';

  @override
  String get used => '使用';

  @override
  String get corrected => '修正';

  @override
  String get merged => '統合';

  @override
  String mergedWith({required Object product}) {
    return '「$product」と統合';
  }

  @override
  String get openedReason => '開封';

  @override
  String get takeOutUndone => '取り出しを取り消し';

  @override
  String get missingWrittenOff => '在庫への追加時に不足分を精算';

  @override
  String get takenBeforeStoring => '在庫への追加前に取り出し済み';

  @override
  String get settledWithNew => '新しいパッケージで不足分を調整';

  @override
  String settledToo({required Object reason}) {
    return '$reason、不足分を調整';
  }

  @override
  String get takenBeforeMerging => '統合前に取り出し済み';

  @override
  String get settledByMerging => '統合時に不足分を調整';

  @override
  String get takenAfterwards => 'そのあとに取り出し済み';

  @override
  String get settledWithPutBack => '戻したパッケージで不足分を調整';

  @override
  String bookedBy({
    required Object time,
    required Object what,
    required Object who,
  }) {
    return '$what: $whoさん、$time';
  }

  @override
  String bestBeforeOn({required Object date}) {
    return '賞味期限 $date';
  }

  @override
  String reasonIs({required Object reason}) {
    return '理由: $reason';
  }

  @override
  String get undone => '取り消し済み';

  @override
  String get today => '今日';

  @override
  String get yesterday => '昨日';

  @override
  String get promptCopied => 'コピーしました。お好きなAIに貼り付けてください。';

  @override
  String get maintenance => 'メンテナンス';

  @override
  String get foodTotal => '食品の合計';

  @override
  String get urgentDays => '至急（3日以内）';

  @override
  String get soonDays => 'もうすぐ（4～7日）';

  @override
  String get shoppingList => '買い物リスト';

  @override
  String tasksSoon({required Object n}) {
    return '今後7日間に$n件';
  }

  @override
  String get storageLocations => '保管場所';

  @override
  String get notLoaded => '読み込めていません';

  @override
  String get recipeIdeas => 'レシピのアイデア';

  @override
  String get copyStockForAi => '在庫をAI用にコピー';

  @override
  String usedOne({required Object amount, required Object title}) {
    return '$titleを$amount使いました';
  }

  @override
  String savedForLater({required Object message}) {
    return '$message。保存しました。あとで送信します。';
  }

  @override
  String get filterAndSort => '絞り込みと並べ替え';

  @override
  String get noLocation => '保管場所なし';

  @override
  String locations({required Object n}) {
    return '保管場所$nか所';
  }

  @override
  String filterExpiry({required Object rule}) {
    return '賞味期限: $rule';
  }

  @override
  String filterStored({required Object rule}) {
    return '追加日: $rule';
  }

  @override
  String get removeFilter => '絞り込みを解除';

  @override
  String get nothingStored => 'まだ在庫がありません。';

  @override
  String get useOne => '1つ使う';

  @override
  String storedOn({required Object date}) {
    return '$dateに追加';
  }

  @override
  String get stillWaiting => '送信待ち';

  @override
  String get search => '検索';

  @override
  String get chooseProduct => '商品を選ぶ';

  @override
  String get newLocation => '新しい保管場所';

  @override
  String get locationCreated => '保管場所を作成しました';

  @override
  String get renameLocation => '保管場所の名前を変更';

  @override
  String get locationRenamed => '保管場所の名前を変更しました';

  @override
  String removeLocationQuestion({required Object name}) {
    return '保管場所「$name」を削除しますか？';
  }

  @override
  String get removeLocationHint => 'そこにある商品はそのまま残ります。';

  @override
  String get remove => '削除';

  @override
  String get locationRemoved => '保管場所を削除しました';

  @override
  String get add => '追加';

  @override
  String get noLocations => 'まだ保管場所がありません。';

  @override
  String renameItem({required Object name}) {
    return '$nameの名前を変更';
  }

  @override
  String removeItem({required Object name}) {
    return '$nameを削除';
  }

  @override
  String unexpectedError({required Object error}) {
    return '予期しないエラー: $error';
  }

  @override
  String get logInAnyway => 'それでもログイン';

  @override
  String get changeAddress => 'アドレスを変更';

  @override
  String get unknownUser => '不明';

  @override
  String get offlineOnlyOldAddress =>
      'このアドレスではログインしていません。接続がない場合は、これまでのアドレスでのみ続けられます。';

  @override
  String version({required Object version}) {
    return 'バージョン $version';
  }

  @override
  String get stillLoggedIn =>
      'まだログインしています。サーバーにつながると、ここから続けられます。在庫への追加と取り出しは、接続がなくてもできます。';

  @override
  String get reconnect => '再接続';

  @override
  String get continueOffline => '接続なしで続ける';

  @override
  String get logInAsOther => '別のユーザーでログイン';

  @override
  String get username => 'ユーザー名';

  @override
  String get enterUsername => 'ユーザー名を入力してください';

  @override
  String get password => 'パスワード';

  @override
  String get hidePassword => 'パスワードを隠す';

  @override
  String get showPassword => 'パスワードを表示';

  @override
  String get enterPassword => 'パスワードを入力してください';

  @override
  String get logIn => 'ログイン';

  @override
  String get enterName => '名前を入力してください';

  @override
  String upTo({required Object max, required Object min}) {
    return '$min～$max';
  }

  @override
  String get chooseDate => '予定日を選んでください';

  @override
  String get nextDueDate => '次の予定日';

  @override
  String get lastDoneOn => '前回の完了日';

  @override
  String removedMeanwhile({required Object name}) {
    return 'その間に「$name」が削除されました。';
  }

  @override
  String created({required Object name}) {
    return '「$name」を作成しました。';
  }

  @override
  String savedItem({required Object name}) {
    return '「$name」を保存しました。';
  }

  @override
  String unclearSave({required Object message}) {
    return '$message\n届いたかどうかは不明です。もう一度保存できます。';
  }

  @override
  String get newTask => '新しい作業';

  @override
  String get editTask => '作業を編集';

  @override
  String get name => '名前';

  @override
  String get taskExample => '例: 浄水フィルターの交換';

  @override
  String get noteOptional => 'メモ（任意）';

  @override
  String get repeat => '繰り返し';

  @override
  String get repeatHint => '「完了」を押すと、次の予定日が自動で決まります。';

  @override
  String get onceHint => '1回だけの作業です。「完了」を押すと終わります。';

  @override
  String get lastDoneHint => '任意。予定日の計算だけに使います';

  @override
  String get removeDate => '日付を消す';

  @override
  String get noDueDate => 'なし（作業は完了しています）';

  @override
  String get pleaseChoose => '選んでください';

  @override
  String get calculateDueDate => '間隔から予定日を計算';

  @override
  String get create => '作成';

  @override
  String get save => '保存';

  @override
  String get every => '間隔';

  @override
  String get done => '完了';

  @override
  String get due => '期日';

  @override
  String get dueSoon => '近日中';

  @override
  String get dueLater => 'その後';

  @override
  String get noTasks => 'まだ作業がありません。';

  @override
  String tasksHint({required Object app}) {
    return '「浄水フィルターの交換、4週間ごと」のような定期的な作業をここに登録します。「完了」を押すと、$appが次の予定日を計算します。';
  }

  @override
  String get tasksAdminsOnly => '作成できるのは管理者だけです。';

  @override
  String get neverDone => 'まだありません';

  @override
  String get whenDone => 'いつ完了しましたか？';

  @override
  String takeBackQuestion({required Object date}) {
    return '$dateの記録を取り消しますか？';
  }

  @override
  String get takeBackHint => '取り消すと、前の予定日に戻ります。その後に予定日を手動で変更した場合は、そのままです。';

  @override
  String get takeBack => '記録を取り消す';

  @override
  String removeTaskQuestion({required Object name}) {
    return '作業「$name」を削除しますか？';
  }

  @override
  String get removeTaskHint => '「メンテナンス」に表示されなくなります。履歴はサーバーに残ります。';

  @override
  String removed({required Object name}) {
    return '「$name」を削除しました。';
  }

  @override
  String isBack({required Object name}) {
    return '「$name」を復元しました。';
  }

  @override
  String stillRemoved({required Object message, required Object name}) {
    return '「$name」はまだ削除されたままです。$message';
  }

  @override
  String get task => '作業';

  @override
  String get taskGone => 'この作業はもうありません。';

  @override
  String get doneState => '完了';

  @override
  String get note => 'メモ';

  @override
  String get once => '1回のみ';

  @override
  String get lastDone => '前回の完了';

  @override
  String get doneOtherDay => '別の日に完了';

  @override
  String get edit => '編集';

  @override
  String get entries => '履歴';

  @override
  String get notOffline => '接続がないと表示できません。';

  @override
  String get noEntry => 'まだ記録がありません。';

  @override
  String lastTaskEntries({required Object n}) {
    return '最新の$n件だけを表示しています。';
  }

  @override
  String recordedAt({required Object time}) {
    return '登録: $time';
  }

  @override
  String dueSinceDays({required Object n}) {
    return '予定日を$n日過ぎています';
  }

  @override
  String get dueSinceYesterday => '予定日は昨日でした';

  @override
  String get dueToday => '今日が予定日';

  @override
  String get tomorrow => '明日';

  @override
  String inDays({required Object n}) {
    return '$n日後';
  }

  @override
  String get doneToday => '今日完了';

  @override
  String get tryOnlineAgain => '接続してからもう一度お試しください。二重には数えられません。';

  @override
  String get unclearTask => '届いたかどうかは不明です。もう一度試しても二重には数えられません。';

  @override
  String get merge => '統合';

  @override
  String mergeWhich({required Object product}) {
    return '「$product」に統合する商品はどれですか？';
  }

  @override
  String get mergeAfterwards => 'そのあとで統合できます。';

  @override
  String get unclearMerge => '成功したかどうかは不明です。もう一度試しても二重には数えられません。';

  @override
  String get mergeQuestion => '1つの商品にまとめますか？';

  @override
  String get cannotUndo => 'この操作は元に戻せません。';

  @override
  String get stays => '残る商品';

  @override
  String get goes => 'なくなる商品';

  @override
  String differentUnits({
    required Object source,
    required Object sourceUnit,
    required Object target,
    required Object targetUnit,
  }) {
    return '単位が異なります。「$source」は$sourceUnit、「$target」は$targetUnitです。それでも数字はそのまま足されます。';
  }

  @override
  String get mergeRest => '履歴とバーコードも移されます。';

  @override
  String get cancel => 'キャンセル';

  @override
  String get leaveIt => 'キャンセル';

  @override
  String mergeSize({required Object amount, required Object barcode}) {
    return 'バーコード$barcodeは、そちらでは1パッケージ$amountになっています。違う場合は、正しい数をタップしてください。';
  }

  @override
  String remembersForBarcode({required Object app}) {
    return '$appはこのバーコードの数を記憶します。';
  }

  @override
  String barcodeSizeAfter({required Object barcode, required Object size}) {
    return 'バーコード$barcode: 統合後は$size';
  }

  @override
  String get change => '変更';

  @override
  String get mergeStockSame => '在庫は変わりません。';

  @override
  String get ocrLab => 'OCRテスト';

  @override
  String get holdDateInFrame => '賞味期限を枠に入れてください';

  @override
  String get confirmedDate => '確定した日付';

  @override
  String get readText => '読み取ったテキスト';

  @override
  String get discardEntryQuestion => '記録を破棄しますか？';

  @override
  String discardEntry({required Object entry}) {
    return '「$entry」は送信されなくなります。';
  }

  @override
  String get discardTaken => 'サーバーではすでに取り出されています。破棄すると、新しい賞味期限では戻されません。';

  @override
  String get discardMaybeSent => 'サーバーがすでに受け取っていた場合、記録はサーバーに残ります。';

  @override
  String get keep => '残す';

  @override
  String get discard => '破棄';

  @override
  String openedTitle({required Object title}) {
    return '$titleを開封';
  }

  @override
  String markedTitle({required Object title}) {
    return '$titleにチェック';
  }

  @override
  String unmarkedTitle({required Object title}) {
    return '$titleのチェックを解除';
  }

  @override
  String get noDate => '賞味期限なし';

  @override
  String bestBefore({required Object date}) {
    return '賞味期限 $date';
  }

  @override
  String alreadyTaken({required num n}) {
    return 'うち$nは取り出し済み';
  }

  @override
  String get withOwnPhoto => '自分で撮った写真あり';

  @override
  String get withPublicPicture => 'Open Food Factsの画像あり';

  @override
  String bookedAt({required Object time}) {
    return '記録: $time';
  }

  @override
  String get waitingEntries => '送信待ちの記録';

  @override
  String get allSent => 'すべて送信しました。送信待ちはありません。';

  @override
  String waitingForAddress({required Object server}) {
    return 'アドレス$serverを待っています。このアドレスに設定し直すと送信されます。';
  }

  @override
  String get sending => '同期中…';

  @override
  String get sendNow => '今すぐ送信';

  @override
  String refused({required Object error}) {
    return '拒否されました: $error';
  }

  @override
  String willRetry({required Object error}) {
    return 'もう一度試します: $error';
  }

  @override
  String get waitsForRefused => '拒否された前の記録を待っています';

  @override
  String get takenNotPutBack => '取り出し済み、まだ戻していません';

  @override
  String get sendAgain => 'もう一度送信';

  @override
  String get products => '商品';

  @override
  String get removedProducts => '削除した商品';

  @override
  String get noProducts => 'まだ商品がありません。';

  @override
  String tooMuchListed({required Object amount}) {
    return '「在庫」が$amount多くなっています。修正してください。';
  }

  @override
  String locationsNotLoaded({required Object message}) {
    return '保管場所を読み込めませんでした: $message';
  }

  @override
  String get stockWrongUntilThen => 'それまでは、ここの在庫は正しくありません。';

  @override
  String correctedChanged({required Object amount}) {
    return '在庫を修正しました。その間に別の記録があり、現在は$amountです。';
  }

  @override
  String correctedPackages({required Object amount}) {
    return 'なくなったパッケージを取り除きました。残りは$amountです。';
  }

  @override
  String correctedTo({required Object amount, required Object before}) {
    return '在庫を$beforeから$amountに修正しました。';
  }

  @override
  String stockNotUpdated({required Object error}) {
    return '在庫を更新できませんでした: $error';
  }

  @override
  String removeQuestion({required Object name}) {
    return '「$name」を削除しますか？';
  }

  @override
  String removeStillStored({required Object amount, required num n}) {
    return 'まだ$amountの在庫があります。使い切るまで「在庫」に残ります。';
  }

  @override
  String get removeProductHint =>
      '商品は商品一覧に表示されなくなります。商品一覧の右上のメニュー「削除した商品」から復元できます。';

  @override
  String get productsAdminsOnly => '商品を変更できるのは管理者だけです。';

  @override
  String get barcodeUnknownThere => 'Open Food Factsにこのバーコードはありません。';

  @override
  String get brand => 'ブランド';

  @override
  String get category => 'カテゴリー';

  @override
  String get piecesPerPackage => '1パッケージの個数';

  @override
  String get dataUpToDate => 'データはすでにOpen Food Factsと一致しています。';

  @override
  String get acceptedNotSaved => '反映しました。「保存」を押すと確定します。';

  @override
  String get packageSizeHint => '在庫に追加するときにこの数量が提案されます。例: 卵は10';

  @override
  String get editProduct => '商品を編集';

  @override
  String get removeProduct => '商品を削除';

  @override
  String currentStock({required Object stock}) {
    return '現在の$stock';
  }

  @override
  String get correct => '修正';

  @override
  String get nameHint => 'ブランドは含めないでください。名前の前に表示されます。';

  @override
  String get barcode => 'バーコード';

  @override
  String get updateData => 'データを更新';

  @override
  String get saveBarcodeFirst => 'バーコードが変更されています。先に保存してから更新してください。';

  @override
  String get usualLocation => 'いつもの保管場所';

  @override
  String get usualLocationHint => '在庫に追加するときに提案されます';

  @override
  String get none => 'なし';

  @override
  String get mainBarcode => 'メインのバーコード';

  @override
  String get minimumStock => '最低在庫';

  @override
  String get minimumOff => 'オフ: この商品は買い物リストに入りません。';

  @override
  String minimumOn({required Object n}) {
    return '在庫が$nより少なくなると、買い物リストに入ります。';
  }

  @override
  String get idealStock => '理想在庫';

  @override
  String idealHint({required Object n}) {
    return '在庫が$nになるまで買い足します。';
  }

  @override
  String get publicData => 'Open Food Factsのデータ';

  @override
  String get beforeEmpty => 'これまでは空欄';

  @override
  String before({required Object old}) {
    return 'これまで: $old';
  }

  @override
  String get accept => '反映';

  @override
  String get barcodeTooShort => 'バーコードが短すぎます。';

  @override
  String get addBarcode => 'バーコードを追加';

  @override
  String get holdBarcode => 'バーコードにカメラを向けてください';

  @override
  String get orByHand => 'または手で入力';

  @override
  String severalWhich({required Object n}) {
    return '画像にバーコードが$n件あります。どれですか？';
  }

  @override
  String get scanAgain => 'もう一度スキャン';

  @override
  String get recipeSuggestions => 'レシピの提案';

  @override
  String get recipeNeedsHint => 'ここで選んだ内容は、「ホーム」の「レシピのアイデア」でコピーするテキストに入ります。';

  @override
  String get diet => '食事';

  @override
  String get allergies => 'アレルギー（使わないもの）';

  @override
  String get anythingElse => 'ほかにありますか？';

  @override
  String get addYourself => '自分で入力';

  @override
  String get otherNeedsExample => '例: パクチーなし、砂糖控えめ';

  @override
  String get aiWarning => 'AIは間違えることがあります。アレルギーがある場合は、必ずパッケージの原材料表示を確認してください。';

  @override
  String isBackShort({required Object name}) {
    return '$nameを復元しました';
  }

  @override
  String get noRemovedProducts => '削除した商品はありません。';

  @override
  String get restore => '復元';

  @override
  String sentMeanwhile({required Object what}) {
    return '$what。送信されました。';
  }

  @override
  String get allWaitingSent => '送信待ちの記録をすべて送信しました。';

  @override
  String confirmedStock({required Object n, required Object what}) {
    return '$what、現在の在庫: $n';
  }

  @override
  String get unknownProduct => '不明な商品';

  @override
  String get nameNotAvailable => '名前を取得できません';

  @override
  String get eanTooShort => 'EANが短すぎます。';

  @override
  String get linkToProduct => '登録済みの商品に追加';

  @override
  String get cameraNoImage => 'カメラから画像を取得できませんでした。もう一度お試しください。';

  @override
  String photoNotRead({required Object error}) {
    return '写真を読み取れませんでした: $error';
  }

  @override
  String photoFailed({required Object error}) {
    return '写真を撮れませんでした: $error';
  }

  @override
  String get bestBeforeDate => '賞味期限';

  @override
  String get missingRestore => '商品の復元';

  @override
  String get missingName => '商品名';

  @override
  String get missingDate => '賞味期限';

  @override
  String get missingSize => '1パッケージの個数';

  @override
  String get missingLocations => 'サーバーの保管場所';

  @override
  String get missingLocation => '保管場所';

  @override
  String inputKept({required Object message}) {
    return '$message 入力内容は残っています。';
  }

  @override
  String get locationGone => '選んだ保管場所はもうありません。確認してもう一度追加してください。';

  @override
  String storedDone({required Object n, required Object title}) {
    return '$title × $nを在庫に追加しました';
  }

  @override
  String takenOutDone({required Object n, required Object title}) {
    return '$title × $nを取り出しました';
  }

  @override
  String openedDone({required Object date, required Object title}) {
    return '$titleを開封、期限は$date';
  }

  @override
  String get toStart => 'ホームへ';

  @override
  String get startOver => '最初から';

  @override
  String get store => '在庫に追加';

  @override
  String get takeOut => '取り出す';

  @override
  String removedFromList({required Object name}) {
    return '「$name」は商品一覧から削除されています。';
  }

  @override
  String get removedCannotStore => '管理者が復元すると、在庫に追加できます。';

  @override
  String get removedCanTakeOut => '残っている分は取り出せます。';

  @override
  String severalBarcodes({required Object n}) {
    return '画像にバーコードが$n件あります';
  }

  @override
  String get whichItem => 'どの商品ですか？';

  @override
  String get searchingName => '名前を検索中…';

  @override
  String get holdDate => '賞味期限を枠の中央に入れてください';

  @override
  String get dateNearEdge => '日付をもっと中央に入れてください';

  @override
  String get dateSideways => 'パッケージか端末を回してください';

  @override
  String get dateHoldStill => 'そのまま動かさないでください';

  @override
  String get noDateYet => 'まだ日付を認識できません。ライトをつけるか、距離を変えるか、日付を手で選んでください。';

  @override
  String get takeDatePhoto => '写真から読み取る';

  @override
  String get byHand => '手で入力';

  @override
  String get phoneCamera => '端末のカメラ';

  @override
  String get withoutDate => '賞味期限なし';

  @override
  String get foundDate => '認識した日付';

  @override
  String get monthOnly =>
      '年と月だけを読み取ったため、月末の日付にしました。パッケージに日も書いてある場合は、撮り直してください。';

  @override
  String yearAdded({required Object year}) {
    return '年を読み取れなかったため、$year年を補いました。パッケージに年が書いてある場合は、撮り直してください。';
  }

  @override
  String get maybeMade => 'これは製造日ではありませんか？その場合は、賞味期限を撮り直してください。';

  @override
  String get noDateFound => '日付を認識できませんでした。';

  @override
  String get retake => '撮り直す';

  @override
  String get eanByHand => 'EANを手で入力';

  @override
  String get searchEan => 'EANを検索';

  @override
  String get searchAgain => '商品をもう一度検索';

  @override
  String get product => '商品';

  @override
  String get productSuggested => '新規。Open Food Factsの候補です。確認してください';

  @override
  String get productNew => '新しい商品です。名前を入力してください';

  @override
  String get productOffline =>
      'ブランドと名前を入力してください。サーバーにこのバーコードがある場合は、登録済みの商品が使われます。';

  @override
  String get productOfflineCheck =>
      '内容を確認してください。サーバーにこのバーコードがある場合は、登録済みの商品が使われます。';

  @override
  String get publicSearching => 'サーバーに接続できません。アプリがOpen Food Factsで検索中…';

  @override
  String get publicFound => 'サーバーに接続できません。Open Food Factsから直接取得した候補です。';

  @override
  String get publicUnknown => 'サーバーに接続できません。Open Food Factsにもこのバーコードはありません。';

  @override
  String get publicUnreachable =>
      'サーバーにもOpen Food Factsにも接続できません。Wi-Fi、VPN、モバイルデータを確認してください。';

  @override
  String get retakeDate => '賞味期限を撮り直す';

  @override
  String get storageLocation => '保管場所';

  @override
  String get noneAvailable => 'ありません';

  @override
  String get reloadLocations => '保管場所を読み込み直す';

  @override
  String get addLocation => '保管場所を追加';

  @override
  String get productPicture => '商品画像';

  @override
  String get ownPhoto => '自分で撮った写真';

  @override
  String get publicPicture => 'Open Food Factsの画像';

  @override
  String get takePhoto => '写真を撮る';

  @override
  String get noPictureChoice => '画像なし';

  @override
  String get offlineTakeOutOnly => '接続がないときは、端末に情報がある商品だけを取り出せます。';

  @override
  String get notInStock => 'この商品は現在、在庫にありません。';

  @override
  String get nextProduct => '次の商品';

  @override
  String get takeFirst => '先に取り出すもの';

  @override
  String get takeFromThis => 'このパッケージから取り出す';

  @override
  String get chooseOtherPackage => '別のパッケージを選ぶ';

  @override
  String get packageLess => '− パッケージ';

  @override
  String get packageMore => '+ パッケージ';

  @override
  String piecesPerPackageIs({required Object n}) {
    return '1パッケージの個数: $n';
  }

  @override
  String rememberedSize({required Object size}) {
    return 'これまでの記憶: $size。';
  }

  @override
  String sizeInName({required Object amount}) {
    return '名前に$amountとあります。1パッケージの中身の数ですか？';
  }

  @override
  String acceptNumber({required Object n}) {
    return '$nにする';
  }

  @override
  String get quantity => '数量';

  @override
  String stillMissing({required Object what}) {
    return 'まだ必要なもの: $what';
  }

  @override
  String storePieces({required Object amount}) {
    return '$amountを在庫に追加';
  }

  @override
  String get opened => '開封した';

  @override
  String get addressSaved => 'アドレスを保存しました';

  @override
  String get loggedIn => 'ログイン中';

  @override
  String loggedInAs({required Object name}) {
    return '$nameさんとしてログイン中';
  }

  @override
  String get userNotLoaded => 'ユーザーを読み込めていません';

  @override
  String get historyHint => 'だれが、いつ、何を記録したか';

  @override
  String get users => 'ユーザー';

  @override
  String get usersHint => '作成、ブロック、パスワード、権限';

  @override
  String get settings => '設定';

  @override
  String get productsHint => 'これまでにスキャンしたすべての商品（在庫なしも含む）';

  @override
  String get recipeNeedsEmpty => '食事とアレルギーを入力';

  @override
  String get maintenanceTasks => 'メンテナンス作業';

  @override
  String get maintenanceHint => 'フィルターの交換などです。予定日が来た作業は「ホーム」に表示されます。';

  @override
  String get server => 'サーバー';

  @override
  String get saveAddress => 'アドレスを保存';

  @override
  String get appearance => '表示';

  @override
  String get themeSystem => 'システム';

  @override
  String get themeLight => 'ライト';

  @override
  String get themeDark => 'ダーク';

  @override
  String get showOcr => 'OCRの生テキストを表示';

  @override
  String get showOcrHint => '賞味期限のスキャン中に読み取った内容を表示します。';

  @override
  String get ocrLabHint => '何も記録せずに、賞味期限の読み取りを試せます。';

  @override
  String get logOutHint => 'ログイン画面に戻ります。';

  @override
  String get logOutQuestion => 'ログアウトしますか？';

  @override
  String get logOut => 'ログアウト';

  @override
  String get shoppingEmpty =>
      '買うものはありません。最低在庫を下回った商品がここに表示されます。最低在庫は「オプション → 商品」で設定できます。';

  @override
  String get roleAdmin => '管理者';

  @override
  String get roleUser => 'ユーザー';

  @override
  String userCanLogIn({required Object name}) {
    return '$nameさんがログインできるようになりました';
  }

  @override
  String get thisIsYou => 'これはご自分です。ブロックや権限の変更は、ほかの管理者だけができます。';

  @override
  String get newPassword => '新しいパスワード';

  @override
  String get newPasswordLogsOut => 'すべての端末でログアウトされます';

  @override
  String get newPasswordNextLogin => '次回のログインから有効です';

  @override
  String get revokeAdmin => '管理者権限を外す';

  @override
  String get revokeAdminHint => '在庫への追加と使用は引き続きできます';

  @override
  String get makeAdmin => '管理者にする';

  @override
  String get makeAdminHint => 'ユーザーと商品も管理できるようになります';

  @override
  String get block => 'ブロック';

  @override
  String get blockHint => 'すぐに使えなくなります';

  @override
  String get unblock => 'ブロックを解除';

  @override
  String get unblockHint => 'もう一度ログインできるようになります';

  @override
  String get ownPasswordSaved => '新しいパスワードを保存しました。そのパスワードでもう一度ログインしてください。';

  @override
  String passwordSaved({required Object name}) {
    return '$nameさんの新しいパスワードを保存しました';
  }

  @override
  String makeAdminQuestion({required Object name}) {
    return '$nameさんを管理者にしますか？';
  }

  @override
  String get makeAdminWarning => '管理者はすべての操作ができます。ほかのユーザーのブロックやパスワードの変更もできます。';

  @override
  String get giveRights => '権限を与える';

  @override
  String blockQuestion({required Object name}) {
    return '$nameさんをブロックしますか？';
  }

  @override
  String get blockWarning => 'すべての端末でログアウトされます。記録は残り、ブロックはいつでも解除できます。';

  @override
  String get newUser => '新しいユーザー';

  @override
  String userYou({required Object name}) {
    return '$name（自分）';
  }

  @override
  String get saveAnyway => 'それでも保存';

  @override
  String unclearPassword({required Object message}) {
    return '$message\n新しいパスワードがすでに有効かどうかは不明です。';
  }

  @override
  String newPasswordFor({required Object name}) {
    return '$nameさんの新しいパスワード';
  }

  @override
  String get ownPasswordHint =>
      'このあと、この端末でも新しいパスワードでもう一度ログインする必要があります。送信待ちの記録は残ります。';

  @override
  String passwordHint({required Object name}) {
    return 'このあと、$nameさんはすべての端末でもう一度ログインする必要があります。';
  }

  @override
  String get usernameRules => '3文字以上: 半角の英字、数字、ピリオド、_、-';

  @override
  String atLeast({required Object n}) {
    return '$n文字以上';
  }

  @override
  String atLeastSoFar({required Object count, required Object n}) {
    return '$n文字以上、現在$count文字';
  }

  @override
  String atMost({required Object n}) {
    return '$n文字以内';
  }

  @override
  String get adminHint => 'ユーザーと商品も管理できます';

  @override
  String barcodeAt({required Object barcode, required Object position}) {
    return 'バーコード（$position）、$barcode';
  }

  @override
  String get cameraDenied => 'カメラの使用が許可されていないため、手での入力だけができます。';

  @override
  String get openSettings => '設定を開く';

  @override
  String get restartCamera => 'カメラを再起動';

  @override
  String get tapBarcode => 'バーコードをタップするか、中央に入れてください';

  @override
  String get tapOrHold => 'そのまま少し待つか、別のものをタップしてください';

  @override
  String get zoom => 'ズーム';

  @override
  String get lightOff => 'ライトを消す';

  @override
  String get lightOn => 'ライトをつける';

  @override
  String get stockReloaded => '在庫を読み込み直しました。入力内容をもう一度確認してください。';

  @override
  String get unclearCorrection => '修正が届いたかどうかは不明です。「もう一度試す」を押しても二重には記録されません。';

  @override
  String stockChange({
    required Object after,
    required Object before,
    required Object n,
  }) {
    return '$beforeから$afterへ、$n';
  }

  @override
  String get correctStock => '在庫を修正';

  @override
  String howMuchReally({required Object name}) {
    return '$nameは実際にいくつありますか？';
  }

  @override
  String sameButListed({required Object app, required Object listed}) {
    return '$appの数と同じですが、「在庫」にはまだ$listedあります。';
  }

  @override
  String sameStock({required Object app}) {
    return '$appの数と同じです。';
  }

  @override
  String get reason => '理由';

  @override
  String get tryAgain => 'もう一度試す';

  @override
  String get whichMissingOne => 'どれがありませんか？';

  @override
  String whichMissing({required Object n}) {
    return 'どの$n個がありませんか？';
  }

  @override
  String chosenOf({required Object all, required Object n}) {
    return '選択: $all個中$n個';
  }

  @override
  String get discardChanges => '変更を破棄しますか？';

  @override
  String get keepEditing => '編集を続ける';

  @override
  String get notProtected => '接続が保護されていません';

  @override
  String notProtectedText({required Object address}) {
    return '$addressは家庭内ネットワークの外にあります。ユーザー名とパスワードが暗号化されずにインターネットを通るため、ほかの人に読み取られるおそれがあります。\n\nサーバーがhttpsに対応している場合は、アドレスの先頭に「https://」を付けて入力してください。';
  }

  @override
  String get whichPackage => 'どのパッケージからですか？';

  @override
  String get firstToExpire => '期限が最も近いもの';

  @override
  String get standard => '標準';

  @override
  String get waitingForServer => 'サーバーを待っています';

  @override
  String remembersForProduct({required Object app}) {
    return '$appはこの商品の数を記憶します。';
  }

  @override
  String get howManyInPackage => '1パッケージに何個入っていますか？';

  @override
  String get otherNumber => '別の数';

  @override
  String get ok => 'OK';

  @override
  String get alreadyTakenQuestion => 'すでに取り出しましたか？';

  @override
  String get yesNothingLeft => 'はい、もう残っていません';

  @override
  String get productOpened => '商品を開封';

  @override
  String get howLongOpened => '開封後、何日もちますか？';

  @override
  String get cannotKeepLonger => '開封しても期限は延びません。';

  @override
  String newDate({required Object date}) {
    return '新しい賞味期限: $date';
  }

  @override
  String get less => '減らす';

  @override
  String get enterNumber => '数を入力';

  @override
  String get more => '増やす';

  @override
  String sizeFromPublic({required Object amount}) {
    return '$amount（Open Food Factsによる）';
  }

  @override
  String get otherSize => 'その他';

  @override
  String sizeSuggested({required Object n}) {
    return 'Open Food Factsによると$n個です。正しい数をタップしてください。';
  }

  @override
  String barcodeAlreadyHere({required Object barcode}) {
    return 'この商品にはバーコード$barcodeがすでに登録されています。';
  }

  @override
  String addBarcodeHint({required Object barcode}) {
    return 'バーコード$barcodeをこの商品に登録します。';
  }

  @override
  String barcodeAdded({required Object barcode, required Object size}) {
    return 'バーコード$barcodeを追加しました。$size。';
  }

  @override
  String sameProduct({required Object message}) {
    return '$message。同じ商品ですか？';
  }

  @override
  String mergedHere({required Object amount, required Object product}) {
    return '「$product」をこの商品に統合しました。在庫: $amount';
  }

  @override
  String remembersForOneBarcode({
    required Object app,
    required Object barcode,
  }) {
    return '$appはバーコード$barcodeの数を記憶します。';
  }

  @override
  String get removeBarcodeQuestion => 'バーコードを削除しますか？';

  @override
  String removeBarcodeHint({required Object barcode}) {
    return '次にスキャンすると、$barcodeは未登録になります。在庫は変わりません。';
  }

  @override
  String barcodeRemoved({required Object barcode}) {
    return 'バーコード$barcodeを削除しました。';
  }

  @override
  String get noBarcodeYet => 'まだありません';

  @override
  String get barcodes => 'バーコード';

  @override
  String get furtherBarcodes => '追加のバーコード';

  @override
  String get noBarcode => 'この商品にはバーコードがありません。';

  @override
  String get mergeWithOther => '別の商品と統合';

  @override
  String changeBarcode({required Object barcode}) {
    return 'バーコード$barcodeを変更';
  }

  @override
  String get changeSize => 'パッケージの個数を変更';

  @override
  String cameraNotOpening({required Object error}) {
    return 'カメラを開けません: $error';
  }

  @override
  String photoNotReadable({required Object error}) {
    return '写真を読み取れません: $error';
  }

  @override
  String get searchingPicture => 'サーバーがOpen Food Factsで検索中…';

  @override
  String get noPublicPicture => 'Open Food Factsにこの商品の画像はありません。';

  @override
  String get fetchingPicture => 'サーバーが画像を取得しています。最大20秒かかります。';

  @override
  String get pictureAccepted => '画像を保存しました。';

  @override
  String get takeThisPicture => 'この画像を使いますか？';

  @override
  String get pictureReplaced => '現在の画像は失われます。';

  @override
  String get replace => '置き換える';

  @override
  String get cameraOpening => 'カメラを開いています…';

  @override
  String get photoUploading => '写真をアップロード中…';

  @override
  String get photoSaved => '写真を保存しました。';

  @override
  String get removePictureQuestion => '画像を削除しますか？';

  @override
  String get removePictureHint => '画像はサーバーから削除されます。';

  @override
  String get pictureRemoving => '画像を削除中…';

  @override
  String get pictureRemoved => '画像を削除しました。';

  @override
  String get uploadAgain => '写真をもう一度アップロード';

  @override
  String get removePicture => '画像を削除';

  @override
  String get cropPicture => '画像を切り抜く';

  @override
  String get crop => '切り抜く';

  @override
  String get cropHint => '商品だけが写るように、角や端をドラッグしてください。';

  @override
  String get wholePicture => '画像全体';

  @override
  String get cropFailed => '画像を切り抜けません。';

  @override
  String get fetchPicture => 'Open Food Factsから画像を取得';

  @override
  String get pictureLoading => '画像を読み込み中…';

  @override
  String get pictureNotShown => '現在、画像を表示できません。それでも使用できます。画像はサーバーが取得します。';

  @override
  String get loadAgain => 'もう一度読み込む';

  @override
  String address({required Object app}) {
    return '$appのアドレス';
  }

  @override
  String get checking => '確認中…';

  @override
  String get checkConnection => '接続を確認';

  @override
  String get expiryDate => '賞味期限';

  @override
  String get sortBy => '並べ替え';

  @override
  String get reset => 'リセット';

  @override
  String get choosePeriod => '期間を選ぶ';

  @override
  String notCurrent({required Object error}) {
    return '最新ではありません: $error';
  }

  @override
  String expiredDays({required Object n}) {
    return '$n日前に期限切れ';
  }

  @override
  String get expiredYesterday => '昨日期限切れ';

  @override
  String get expiresToday => '今日まで';

  @override
  String get openWaiting => '解決するには、ホームで送信待ちの記録をタップしてください。';

  @override
  String refusedCount({required num n}) {
    return '$n件が拒否されました。確認してください';
  }

  @override
  String get tapToView => 'タップして表示';

  @override
  String get sendingFailed => '送信中にエラーが発生しました。もう一度試します。';

  @override
  String offlineAsOf({required Object time}) {
    return '接続がありません。$time時点の情報です。';
  }

  @override
  String get discardPictures => '画像を破棄しますか？';

  @override
  String get discardPicturesHint => '在庫はそのまま残ります。画像だけが送信されなくなります。';

  @override
  String get continueWithoutPicture => '画像なしで続ける';

  @override
  String get sendPictureAgain => '画像をもう一度送信';

  @override
  String picturesForAddress({required Object server}) {
    return '商品画像がアドレス$serverを待っています。このアドレスに設定し直すと送信されます。';
  }

  @override
  String get discardPicturesButton => '画像を破棄';
}
