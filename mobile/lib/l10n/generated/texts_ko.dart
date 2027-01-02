// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'texts.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class TextsKo extends Texts {
  TextsKo([String locale = 'ko']) : super(locale);

  @override
  String get languageName => '한국어';

  @override
  String get languageFlag => '🇰🇷';

  @override
  String get language => '언어';

  @override
  String get languageOfPhone => '휴대전화 설정과 같게';

  @override
  String date({
    required Object d,
    required Object dd,
    required String m,
    required Object mm,
    required Object yyyy,
  }) {
    return '$yyyy년 $m월 $d일';
  }

  @override
  String dayAndTime({required Object day, required Object time}) {
    return '$day $time';
  }

  @override
  String pieces({required num n}) {
    return '$n개';
  }

  @override
  String get piecesUnit => '개';

  @override
  String amountOf({required Object amount, required Object part}) {
    return '$amount 중 $part';
  }

  @override
  String inStockAmount({required Object amount}) {
    return '재고: $amount';
  }

  @override
  String packages({required num n}) {
    return '포장 $n개';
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
    return '$packages + 낱개 $rest = $total';
  }

  @override
  String get left => '왼쪽';

  @override
  String get right => '오른쪽';

  @override
  String get top => '위';

  @override
  String get bottom => '아래';

  @override
  String nthFromLeft({required Object n}) {
    return '왼쪽에서 $n번째';
  }

  @override
  String nthFromTop({required Object n}) {
    return '위에서 $n번째';
  }

  @override
  String mergeUnclear({
    required Object amount,
    required Object source,
    required Object target,
  }) {
    return '‘$source’ 제품은 더 이상 없습니다. ‘$target’ 제품과 합쳐졌는지는 확인할 수 없습니다. ‘$target’의 현재 재고: $amount';
  }

  @override
  String mergeFailed({required Object source, required Object target}) {
    return '‘$source’ 제품은 더 이상 없습니다. ‘$target’ 제품과 합쳐지지 않았습니다.';
  }

  @override
  String get all => '전체';

  @override
  String get expired => '기한 지남';

  @override
  String get urgent => '긴급';

  @override
  String get soon => '곧';

  @override
  String get nothingExpiring => '앞으로 14일 안에 기한이 끝나는 것이 없습니다.';

  @override
  String get nothingExpired => '기한이 지난 것이 없습니다.';

  @override
  String get nothingUrgent => '오늘부터 3일 안에 기한이 끝나는 것이 없습니다.';

  @override
  String get nothingSoon => '4~7일 뒤에 기한이 끝나는 것이 없습니다.';

  @override
  String undoTakeOutBy({required Object amount, required Object title}) {
    return '$title: 재고가 $amount 늘어납니다. 소비기한과 보관 장소는 그대로입니다.';
  }

  @override
  String undoTakeOutTo({
    required Object amount,
    required Object before,
    required Object title,
  }) {
    return '$title: 재고가 $before에서 $amount로 늘어납니다. 소비기한과 보관 장소는 그대로입니다.';
  }

  @override
  String putBackDone({required Object amount, required Object title}) {
    return '$title: 다시 넣었습니다. 재고: $amount';
  }

  @override
  String get assignBarcode => '바코드 연결';

  @override
  String get assignBarcodeQuestion => '바코드를 연결할까요?';

  @override
  String get assign => '연결';

  @override
  String assignBarcodeTo({required Object barcode, required Object product}) {
    return '바코드 $barcode번을 ‘$product’ 제품에 연결합니다.';
  }

  @override
  String assignBarcodeToSize({
    required Object barcode,
    required Object product,
    required Object size,
  }) {
    return '바코드 $barcode번을 ‘$product’ 제품에 연결합니다($size).';
  }

  @override
  String entriesStillWaiting({required num n}) {
    return '아직 대기 중인 기록이 $n건 있습니다';
  }

  @override
  String entriesOfOthers({
    required num n,
    required Object name,
    required Object names,
  }) {
    return '기록한 사람: $names. 로그인하면 $n건이 ‘$name’ 이름으로 전송됩니다.\n\n원하지 않으면 먼저 올바른 이름으로 로그인해 주세요.';
  }

  @override
  String dateBy({required Object date, required Object who}) {
    return '$date, $who 님';
  }

  @override
  String taskDone({required Object name}) {
    return '‘$name’ 작업을 완료했습니다.';
  }

  @override
  String taskDoneNext({required Object date, required Object name}) {
    return '‘$name’ 작업을 완료했습니다. 다음 예정일은 $date입니다.';
  }

  @override
  String taskOpen({required Object name}) {
    return '‘$name’ 작업을 다시 미완료로 바꿨습니다.';
  }

  @override
  String taskOpenDue({required Object date, required Object name}) {
    return '‘$name’ 작업을 다시 미완료로 바꿨습니다. 예정일은 $date입니다.';
  }

  @override
  String daysWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '일');
    return '$_temp0';
  }

  @override
  String weeksWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '주');
    return '$_temp0';
  }

  @override
  String monthsWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '개월');
    return '$_temp0';
  }

  @override
  String yearsWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '년');
    return '$_temp0';
  }

  @override
  String everyDays({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n일마다',
      one: '매일',
    );
    return '$_temp0';
  }

  @override
  String everyWeeks({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n주마다',
      one: '매주',
    );
    return '$_temp0';
  }

  @override
  String everyMonths({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n개월마다',
      one: '매월',
    );
    return '$_temp0';
  }

  @override
  String everyYears({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n년마다',
      one: '매년',
    );
    return '$_temp0';
  }

  @override
  String removedWithStock({required Object stock}) {
    return '삭제됨, $stock';
  }

  @override
  String minimumIs({required Object n}) {
    return '최소 재고 $n';
  }

  @override
  String idealIs({required Object n}) {
    return '적정 재고 $n';
  }

  @override
  String mergeLosesOne({required Object product, required Object what}) {
    return '‘$product’의 $what 설정은 사라집니다.';
  }

  @override
  String mergeLosesBoth({
    required Object ideal,
    required Object minimum,
    required Object product,
  }) {
    return '‘$product’의 $minimum, $ideal 설정은 사라집니다.';
  }

  @override
  String mergeStockLess({required Object after, required Object amount}) {
    return '그 제품은 추가한 것보다 $amount 더 꺼냈습니다. 합친 뒤 재고: $after';
  }

  @override
  String mergeStockMore({
    required Object after,
    required Object amount,
    required num n,
  }) {
    return '$amount 추가되어 합친 뒤 재고는 $after입니다. 6개들이를 1로 세고 있다면 그대로 유지됩니다. 수량은 나중에 ‘수정’에서 바꿀 수 있습니다.';
  }

  @override
  String storeTitle({required Object n, required Object title}) {
    return '$title × $n 재고에 추가';
  }

  @override
  String takeOutTitle({required Object n, required Object title}) {
    return '$title × $n 꺼내기';
  }

  @override
  String fromPackage({required Object package}) {
    return '포장 $package에서';
  }

  @override
  String packageNumber({required Object n}) {
    return '$n번';
  }

  @override
  String stillListed({required Object amount, required Object app}) {
    return '‘재고’에는 아직 $amount 있습니다. 어떤 포장이 없어졌는지 $app에서는 알 수 없습니다.';
  }

  @override
  String get stillListedFix => '‘수정’에서 뺄 수 있습니다.';

  @override
  String get packageNotAvailable => '선택한 포장은 더 이상 고를 수 없습니다.';

  @override
  String get firstAgain => '다시 기한이 가장 가까운 것을 사용합니다.';

  @override
  String openedHalf({required Object error, required Object title}) {
    return '$title × 1: 꺼냈지만 새 소비기한으로 다시 넣지 못했습니다: $error 대기 중인 기록에서 볼 수 있습니다.';
  }

  @override
  String get queuedLater => '휴대전화에 저장했습니다. 나중에 전송합니다.';

  @override
  String get queuedBehindRefused => '휴대전화에 저장했습니다. 거부된 앞 기록 다음에 전송합니다.';

  @override
  String productKnown({required Object n}) {
    return '등록된 제품, 현재 재고: $n';
  }

  @override
  String productRemoved({required Object n}) {
    return '삭제된 제품, 현재 재고: $n';
  }

  @override
  String isAdminNow({required Object name}) {
    return '$name 님은 이제 관리자입니다';
  }

  @override
  String isUserNow({required Object name}) {
    return '$name 님은 이제 일반 사용자입니다';
  }

  @override
  String isUnblocked({required Object name}) {
    return '$name 님의 차단을 해제했습니다';
  }

  @override
  String isBlocked({required Object name}) {
    return '$name 님을 차단했습니다';
  }

  @override
  String get blocked => '차단됨';

  @override
  String get reasonCounted => '다시 셈';

  @override
  String get reasonThrownAway => '버림';

  @override
  String get reasonGivenAway => '나눠 줌';

  @override
  String changeLess({required Object change}) {
    return '$change 줄어듭니다.';
  }

  @override
  String changeMoreListed({required Object change, required Object listed}) {
    return '$change 늘어납니다. ‘재고’에는 아직 $listed 있습니다.';
  }

  @override
  String changeMore({required Object change}) {
    return '$change 늘어납니다(소비기한 없음).';
  }

  @override
  String takenFromThis({required Object amount, required num n}) {
    return '이전에 먼저 꺼낸 수량이 $amount 있습니다. 이 포장에서 꺼냈나요?';
  }

  @override
  String takenFromThese({
    required Object amount,
    required num n,
    required Object quantity,
  }) {
    return '이전에 먼저 꺼낸 수량이 $amount 있습니다. 이 $quantity개에서 꺼냈나요?';
  }

  @override
  String takenMore({required Object amount}) {
    return '‘예’를 선택하면 모두 이미 사용한 것이 되고, 아직 $amount 부족합니다.';
  }

  @override
  String noThereAre({required num n}) {
    return '아니요, $n개 있습니다';
  }

  @override
  String yesLeft({required num n}) {
    return '예, $n개 남았습니다';
  }

  @override
  String perPackage({required Object amount}) {
    return '포장당 $amount';
  }

  @override
  String barcodeSize({required Object barcode, required Object size}) {
    return '바코드 $barcode: $size.';
  }

  @override
  String sizeNotSaved({
    required Object barcode,
    required Object error,
    required Object n,
  }) {
    return '포장당 개수($n)만 아직 저장되지 않았습니다: $error\n위의 바코드 $barcode에서 바꿀 수 있습니다.';
  }

  @override
  String barcodesSame({required Object amount, required Object n}) {
    return '바코드 $n개, 각각 $amount';
  }

  @override
  String barcodesDifferent({
    required Object first,
    required Object last,
    required Object n,
  }) {
    return '바코드 $n개, $first, $last';
  }

  @override
  String barcodeAndMore({required Object barcode, required num n}) {
    return '$barcode 외 $n개';
  }

  @override
  String showProducts({required num n}) {
    return '제품 $n개 보기';
  }

  @override
  String nextDays({required Object n}) {
    return '앞으로 $n일';
  }

  @override
  String lastDays({required Object n}) {
    return '지난 $n일';
  }

  @override
  String olderThanDays({required Object n}) {
    return '$n일보다 전';
  }

  @override
  String get lastStored => '마지막 추가일';

  @override
  String daysLeft({required num n}) {
    return '$n일 남음';
  }

  @override
  String entriesKept({required num n}) {
    return '이 휴대전화에 대기 중인 기록이 $n건 있습니다. 기록은 그대로 유지됩니다.';
  }

  @override
  String entriesNotSentHere({required num n}) {
    return '이 제품의 기록 $n건이 아직 서버에 도착하지 않았습니다.';
  }

  @override
  String entriesNotSent({required num n, required Object product}) {
    return '‘$product’의 기록 $n건이 아직 서버에 도착하지 않았습니다.';
  }

  @override
  String sentWhenReachable({required num n}) {
    return '서버에 연결되면 전송합니다';
  }

  @override
  String entriesElsewhere({required num n}) {
    return '다른 서버 주소의 기록 $n건';
  }

  @override
  String entriesWaiting({required num n}) {
    return '대기 중인 기록 $n건';
  }

  @override
  String get todayInText => '오늘';

  @override
  String picturesWaiting({required num n}) {
    return '제품 사진 $n장을 서버에 연결되면 저장합니다.';
  }

  @override
  String pictureMissing({required Object error, required Object product}) {
    return '‘$product’ 제품을 재고에 추가했지만 사진이 없습니다: $error ‘옵션 → 제품’에서 나중에 추가할 수도 있습니다.';
  }

  @override
  String get vegetarian => '채식';

  @override
  String get vegan => '비건';

  @override
  String get glutenFree => '글루텐 프리';

  @override
  String get lactoseFree => '유당 프리';

  @override
  String get nuts => '견과류';

  @override
  String get peanuts => '땅콩';

  @override
  String get milk => '우유';

  @override
  String get eggs => '달걀';

  @override
  String get soy => '대두';

  @override
  String get fish => '생선';

  @override
  String get crustaceans => '갑각류';

  @override
  String get molluscs => '연체동물(조개, 오징어 등)';

  @override
  String get celery => '셀러리';

  @override
  String get mustard => '겨자';

  @override
  String get sesame => '참깨';

  @override
  String get lupin => '루핀';

  @override
  String get sulphites => '아황산류';

  @override
  String get gluten => '글루텐';

  @override
  String without({required Object what}) {
    return '$what 제외';
  }

  @override
  String get promptNeeds => '다음 조건은 모든 요리에 적용되며 다른 모든 것보다 우선합니다:';

  @override
  String promptDiet({required Object list}) {
    return '식단: $list';
  }

  @override
  String promptAllergies({required Object list}) {
    return '알레르기(미량도 안 됨): $list';
  }

  @override
  String promptOther({required Object text}) {
    return '그 밖에: $text';
  }

  @override
  String get promptSkip => '재고에 있더라도 조건에 맞지 않는 식품은 기한이 가까워도 빼 주세요.';

  @override
  String get promptCheck => '포장의 원재료 목록을 확인해야 하는 제품을 알려 주세요.';

  @override
  String get sessionExpired => '로그인이 만료되었습니다. 다시 로그인해 주세요.';

  @override
  String savedLoginUnreadable({required Object error}) {
    return '저장된 로그인 정보를 읽을 수 없습니다: $error';
  }

  @override
  String get start => '홈';

  @override
  String get scan => '스캔';

  @override
  String get stock => '재고';

  @override
  String get options => '옵션';

  @override
  String packagesNone({required Object amount}) {
    return '$amount, 포장 하나가 안 되는 수량';
  }

  @override
  String get noCamera => '카메라를 찾을 수 없습니다';

  @override
  String get cameraError => '카메라 오류';

  @override
  String get cameraNotStarting => '카메라가 시작되지 않습니다.';

  @override
  String cameraErrorDetails({required Object error}) {
    return '카메라 오류: $error';
  }

  @override
  String get cameraStalled => '카메라 화면이 멈췄습니다.';

  @override
  String get enterAddress => '주소를 입력해 주세요';

  @override
  String get invalidAddress => '올바르지 않은 주소입니다. 예: 192.168.1.10:8000';

  @override
  String get otherServerLogin => '이 주소에는 아직 로그인하지 않았습니다. 다시 로그인해 주세요.';

  @override
  String get noLoginToken => '서버에서 로그인 토큰을 보내지 않았습니다.';

  @override
  String get pleaseLogIn => '다시 로그인해 주세요.';

  @override
  String get adminsOnly => '관리자만 할 수 있습니다.';

  @override
  String checkNoHttps({required Object message}) {
    return '$message\nhttps가 아니면 인터넷에서 다른 사람이 비밀번호를 읽을 수 있습니다.';
  }

  @override
  String get checkNoDatabase => '서버는 실행 중이지만 데이터베이스에 연결할 수 없습니다.';

  @override
  String checkNotOurs({required Object app, required Object status}) {
    return '이 주소에는 $app 서버가 없습니다(HTTP $status).';
  }

  @override
  String get checkOk => '연결되었습니다. 서버와 데이터베이스가 응답합니다.';

  @override
  String get checkLoginValid => '연결되었습니다. 저장된 로그인이 유효합니다.';

  @override
  String get checkLoginExpired => '연결되었지만 저장된 로그인이 만료되었습니다.';

  @override
  String checkLoginUnknown({required Object status}) {
    return '연결되었습니다. 로그인은 확인할 수 없습니다(HTTP $status).';
  }

  @override
  String unexpectedAnswer({required Object app}) {
    return '예상하지 못한 응답입니다. $app 주소가 맞나요?';
  }

  @override
  String serverStillBusy({required Object seconds}) {
    return '$seconds초가 지나도 서버 작업이 끝나지 않았습니다.';
  }

  @override
  String serverNoAnswer({required Object seconds}) {
    return '서버가 응답하지 않습니다($seconds초 기다림).';
  }

  @override
  String get serverOffline => '서버에 연결할 수 없습니다. Wi-Fi나 VPN을 확인해 주세요.';

  @override
  String get tlsFailed => '보안 연결에 실패했습니다(인증서를 확인해 주세요).';

  @override
  String get notAllowed => '이 작업을 할 권한이 없습니다.';

  @override
  String get notFound => '찾을 수 없습니다.';

  @override
  String tooManyAttempts({required num n}) {
    return '시도가 너무 많습니다. $n초 후에 다시 시도해 주세요.';
  }

  @override
  String get tooManyAttemptsLater => '시도가 너무 많습니다. 나중에 다시 시도해 주세요.';

  @override
  String serverError({required Object status}) {
    return '서버 오류(HTTP $status).';
  }

  @override
  String requestFailed({required Object status}) {
    return '요청에 실패했습니다(HTTP $status).';
  }

  @override
  String get taskChanged => '그동안 작업이 바뀌었습니다. 다시 확인해 주세요.';

  @override
  String get photoUnreadable => '휴대전화의 사진을 읽을 수 없습니다.';

  @override
  String get serverChanged => '서버 주소가 바뀌었습니다.';

  @override
  String get queueUnreadable => '휴대전화에 대기 중인 기록을 읽을 수 없습니다.';

  @override
  String get queueNotSaved => '기록을 휴대전화에 저장할 수 없습니다.';

  @override
  String get appError => '앱에서 예상하지 못한 오류가 발생했습니다. 계속되면 기록을 버리고 다시 등록해 주세요.';

  @override
  String get forChosenPackage => '특정 포장을 사용하려면';

  @override
  String get forSettling => '먼저 꺼낸 수량을 정리하려면';

  @override
  String get entryWithoutProduct => '이 기록에는 제품이 없습니다. 기록을 버리고 다시 등록해 주세요.';

  @override
  String get productMissing => '서버에 없는 제품입니다.';

  @override
  String get productRemovedStore =>
      '삭제된 제품입니다. 관리자가 ‘옵션 → 제품’의 메뉴 ‘삭제한 제품’에서 복구할 수 있습니다. 그다음에 재고에 추가할 수 있습니다.';

  @override
  String get noPicture => '사진이 없습니다.';

  @override
  String get noConnection => '연결이 없습니다.';

  @override
  String get notAPicture => '응답이 사진이 아닙니다.';

  @override
  String get forThis => '이 기능을 사용하려면';

  @override
  String get forReducing => '재고를 줄이려면';

  @override
  String imageTypeNotAllowed({required Object app}) {
    return '$app에서는 JPEG, PNG, WebP 형식만 사용할 수 있습니다.';
  }

  @override
  String get photoTooLarge => '사진이 10MB를 초과합니다.';

  @override
  String serverTooOld({
    required Object app,
    required Object version,
    required Object what,
  }) {
    return '$what 서버에 $app $version 이상이 필요합니다.';
  }

  @override
  String get expiry => '기한';

  @override
  String get history => '변경 기록';

  @override
  String get undoTakeOut => '꺼낸 것을 되돌릴까요?';

  @override
  String get putBack => '다시 넣기';

  @override
  String unclearBooking({required Object message}) {
    return '$message 도착했는지 알 수 없습니다. 다시 시도해도 두 번 기록되지 않습니다.';
  }

  @override
  String get noEntries => '아직 기록이 없습니다.';

  @override
  String get noMatch => '결과가 없습니다.';

  @override
  String lastEntries({required Object n}) {
    return '최근 기록 $n건만 표시됩니다.';
  }

  @override
  String get undo => '되돌리기';

  @override
  String get stored => '재고에 추가';

  @override
  String get used => '사용';

  @override
  String get corrected => '수정';

  @override
  String get merged => '합침';

  @override
  String mergedWith({required Object product}) {
    return '‘$product’ 제품과 합침';
  }

  @override
  String get openedReason => '개봉';

  @override
  String get takeOutUndone => '꺼낸 것을 되돌림';

  @override
  String get missingWrittenOff => '재고에 추가할 때 부족분 정리';

  @override
  String get takenBeforeStoring => '재고에 추가하기 전에 이미 꺼냄';

  @override
  String get settledWithNew => '새 포장으로 부족분 정리';

  @override
  String settledToo({required Object reason}) {
    return '$reason, 부족분 정리';
  }

  @override
  String get takenBeforeMerging => '합치기 전에 이미 꺼냄';

  @override
  String get settledByMerging => '합칠 때 부족분 정리';

  @override
  String get takenAfterwards => '그 뒤에 이미 꺼냄';

  @override
  String get settledWithPutBack => '다시 넣은 포장으로 부족분 정리';

  @override
  String bookedBy({
    required Object time,
    required Object what,
    required Object who,
  }) {
    return '$what: $who 님, $time';
  }

  @override
  String bestBeforeOn({required Object date}) {
    return '소비기한 $date';
  }

  @override
  String reasonIs({required Object reason}) {
    return '사유: $reason';
  }

  @override
  String get undone => '되돌림';

  @override
  String get today => '오늘';

  @override
  String get yesterday => '어제';

  @override
  String get promptCopied => '복사했습니다. 원하는 AI에 붙여 넣어 주세요.';

  @override
  String get maintenance => '유지 관리';

  @override
  String get foodTotal => '전체 식품';

  @override
  String get urgentDays => '긴급(3일 이내)';

  @override
  String get soonDays => '곧(4~7일)';

  @override
  String get shoppingList => '장보기 목록';

  @override
  String tasksSoon({required Object n}) {
    return '앞으로 7일 동안 $n건';
  }

  @override
  String get storageLocations => '보관 장소';

  @override
  String get notLoaded => '불러오지 못함';

  @override
  String get recipeIdeas => '요리 아이디어';

  @override
  String get copyStockForAi => '재고를 AI용으로 복사';

  @override
  String usedOne({required Object amount, required Object title}) {
    return '$title $amount 사용';
  }

  @override
  String savedForLater({required Object message}) {
    return '$message. 저장했습니다. 나중에 전송합니다.';
  }

  @override
  String get filterAndSort => '필터 및 정렬';

  @override
  String get noLocation => '보관 장소 없음';

  @override
  String locations({required Object n}) {
    return '보관 장소 $n곳';
  }

  @override
  String filterExpiry({required Object rule}) {
    return '소비기한: $rule';
  }

  @override
  String filterStored({required Object rule}) {
    return '추가일: $rule';
  }

  @override
  String get removeFilter => '필터 해제';

  @override
  String get nothingStored => '아직 재고가 없습니다.';

  @override
  String get useOne => '하나 사용';

  @override
  String storedOn({required Object date}) {
    return '$date에 추가';
  }

  @override
  String get stillWaiting => '대기 중';

  @override
  String get search => '검색';

  @override
  String get chooseProduct => '제품 선택';

  @override
  String get newLocation => '새 보관 장소';

  @override
  String get locationCreated => '보관 장소를 만들었습니다';

  @override
  String get renameLocation => '보관 장소 이름 바꾸기';

  @override
  String get locationRenamed => '보관 장소 이름을 바꿨습니다';

  @override
  String removeLocationQuestion({required Object name}) {
    return '보관 장소 ‘$name’ 항목을 삭제할까요?';
  }

  @override
  String get removeLocationHint => '그곳에 있는 제품은 그대로 유지됩니다.';

  @override
  String get remove => '삭제';

  @override
  String get locationRemoved => '보관 장소를 삭제했습니다';

  @override
  String get add => '추가';

  @override
  String get noLocations => '아직 보관 장소가 없습니다.';

  @override
  String renameItem({required Object name}) {
    return '$name 이름 바꾸기';
  }

  @override
  String removeItem({required Object name}) {
    return '$name 삭제';
  }

  @override
  String unexpectedError({required Object error}) {
    return '예상하지 못한 오류: $error';
  }

  @override
  String get logInAnyway => '그래도 로그인';

  @override
  String get changeAddress => '주소 바꾸기';

  @override
  String get unknownUser => '알 수 없음';

  @override
  String get offlineOnlyOldAddress =>
      '이 주소에는 로그인하지 않았습니다. 연결이 없으면 이전 주소로만 계속할 수 있습니다.';

  @override
  String version({required Object version}) {
    return '버전 $version';
  }

  @override
  String get stillLoggedIn =>
      '아직 로그인되어 있습니다. 서버에 연결되면 여기서 계속할 수 있습니다. 재고에 추가하거나 꺼내는 것은 연결이 없어도 됩니다.';

  @override
  String get reconnect => '다시 연결';

  @override
  String get continueOffline => '연결 없이 계속';

  @override
  String get logInAsOther => '다른 사용자로 로그인';

  @override
  String get username => '사용자 이름';

  @override
  String get enterUsername => '사용자 이름을 입력해 주세요';

  @override
  String get password => '비밀번호';

  @override
  String get hidePassword => '비밀번호 숨기기';

  @override
  String get showPassword => '비밀번호 표시';

  @override
  String get enterPassword => '비밀번호를 입력해 주세요';

  @override
  String get logIn => '로그인';

  @override
  String get enterName => '이름을 입력해 주세요';

  @override
  String upTo({required Object max, required Object min}) {
    return '$min~$max';
  }

  @override
  String get chooseDate => '예정일을 선택해 주세요';

  @override
  String get nextDueDate => '다음 예정일';

  @override
  String get lastDoneOn => '마지막 완료일';

  @override
  String removedMeanwhile({required Object name}) {
    return '그동안 ‘$name’ 작업이 삭제되었습니다.';
  }

  @override
  String created({required Object name}) {
    return '‘$name’ 작업을 만들었습니다.';
  }

  @override
  String savedItem({required Object name}) {
    return '‘$name’ 작업을 저장했습니다.';
  }

  @override
  String unclearSave({required Object message}) {
    return '$message\n도착했는지 알 수 없습니다. 다시 저장해도 됩니다.';
  }

  @override
  String get newTask => '새 작업';

  @override
  String get editTask => '작업 편집';

  @override
  String get name => '이름';

  @override
  String get taskExample => '예: 정수 필터 교체';

  @override
  String get noteOptional => '메모(선택 사항)';

  @override
  String get repeat => '반복';

  @override
  String get repeatHint => '‘완료’를 누르면 다음 예정일이 자동으로 정해집니다.';

  @override
  String get onceHint => '한 번만 하는 작업입니다. ‘완료’를 누르면 끝납니다.';

  @override
  String get lastDoneHint => '선택 사항이며 예정일 계산에만 사용됩니다';

  @override
  String get removeDate => '날짜 지우기';

  @override
  String get noDueDate => '없음(완료된 작업)';

  @override
  String get pleaseChoose => '선택해 주세요';

  @override
  String get calculateDueDate => '간격으로 예정일 계산';

  @override
  String get create => '만들기';

  @override
  String get save => '저장';

  @override
  String get every => '간격';

  @override
  String get done => '완료';

  @override
  String get due => '예정일 됨';

  @override
  String get dueSoon => '곧 예정';

  @override
  String get dueLater => '나중에';

  @override
  String get noTasks => '아직 작업이 없습니다.';

  @override
  String tasksHint({required Object app}) {
    return '‘정수 필터 교체, 4주마다’처럼 정기적으로 하는 작업을 모아 두는 곳입니다. ‘완료’를 누르면 $app에서 다음 예정일을 계산합니다.';
  }

  @override
  String get tasksAdminsOnly => '관리자만 만들 수 있습니다.';

  @override
  String get neverDone => '아직 없음';

  @override
  String get whenDone => '언제 완료했나요?';

  @override
  String takeBackQuestion({required Object date}) {
    return '$date 기록을 취소할까요?';
  }

  @override
  String get takeBackHint => '취소하면 이전 예정일로 돌아갑니다. 그 뒤에 예정일을 직접 바꿨다면 그대로 유지됩니다.';

  @override
  String get takeBack => '기록 취소';

  @override
  String removeTaskQuestion({required Object name}) {
    return '‘$name’ 작업을 삭제할까요?';
  }

  @override
  String get removeTaskHint => '‘유지 관리’에 더 이상 표시되지 않습니다. 기록은 서버에 남습니다.';

  @override
  String removed({required Object name}) {
    return '‘$name’ 작업을 삭제했습니다.';
  }

  @override
  String isBack({required Object name}) {
    return '‘$name’ 작업을 복구했습니다.';
  }

  @override
  String stillRemoved({required Object message, required Object name}) {
    return '‘$name’ 작업은 아직 삭제된 상태입니다. $message';
  }

  @override
  String get task => '작업';

  @override
  String get taskGone => '더 이상 없는 작업입니다.';

  @override
  String get doneState => '완료';

  @override
  String get note => '메모';

  @override
  String get once => '한 번만';

  @override
  String get lastDone => '마지막 완료';

  @override
  String get doneOtherDay => '다른 날에 완료';

  @override
  String get edit => '편집';

  @override
  String get entries => '기록';

  @override
  String get notOffline => '연결이 없으면 볼 수 없습니다.';

  @override
  String get noEntry => '아직 기록이 없습니다.';

  @override
  String lastTaskEntries({required Object n}) {
    return '최근 기록 $n건만 표시됩니다.';
  }

  @override
  String recordedAt({required Object time}) {
    return '입력: $time';
  }

  @override
  String dueSinceDays({required Object n}) {
    return '예정일이 $n일 지남';
  }

  @override
  String get dueSinceYesterday => '예정일이 어제였음';

  @override
  String get dueToday => '오늘이 예정일';

  @override
  String get tomorrow => '내일';

  @override
  String inDays({required Object n}) {
    return '$n일 뒤';
  }

  @override
  String get doneToday => '오늘 완료';

  @override
  String get tryOnlineAgain => '연결된 상태에서 다시 시도해 주세요. 두 번 계산되지 않습니다.';

  @override
  String get unclearTask => '도착했는지 알 수 없습니다. 다시 시도해도 두 번 계산되지 않습니다.';

  @override
  String get merge => '합치기';

  @override
  String mergeWhich({required Object product}) {
    return '어떤 제품을 ‘$product’ 제품에 합칠까요?';
  }

  @override
  String get mergeAfterwards => '그다음에 합칠 수 있습니다.';

  @override
  String get unclearMerge => '성공했는지 알 수 없습니다. 다시 시도해도 두 번 계산되지 않습니다.';

  @override
  String get mergeQuestion => '한 제품으로 합칠까요?';

  @override
  String get cannotUndo => '이 작업은 되돌릴 수 없습니다.';

  @override
  String get stays => '남는 제품';

  @override
  String get goes => '사라지는 제품';

  @override
  String differentUnits({
    required Object source,
    required Object sourceUnit,
    required Object target,
    required Object targetUnit,
  }) {
    return '단위가 서로 다릅니다. ‘$source’ 단위: $sourceUnit, ‘$target’ 단위: $targetUnit. 그래도 숫자는 그대로 더해집니다.';
  }

  @override
  String get mergeRest => '기록과 바코드도 함께 옮겨집니다.';

  @override
  String get cancel => '취소';

  @override
  String get leaveIt => '닫기';

  @override
  String mergeSize({required Object amount, required Object barcode}) {
    return '바코드 $barcode번은 그 제품에서 포장당 $amount로 되어 있습니다. 맞지 않으면 올바른 숫자를 눌러 주세요.';
  }

  @override
  String remembersForBarcode({required Object app}) {
    return '$app에서 이 바코드의 숫자를 기억합니다.';
  }

  @override
  String barcodeSizeAfter({required Object barcode, required Object size}) {
    return '바코드 $barcode: 합친 뒤 $size';
  }

  @override
  String get change => '바꾸기';

  @override
  String get mergeStockSame => '재고는 바뀌지 않습니다.';

  @override
  String get ocrLab => 'OCR 테스트';

  @override
  String get holdDateInFrame => '소비기한을 틀 안에 맞춰 주세요';

  @override
  String get confirmedDate => '확인한 날짜';

  @override
  String get readText => '읽은 글자';

  @override
  String get discardEntryQuestion => '기록을 버릴까요?';

  @override
  String discardEntry({required Object entry}) {
    return '‘$entry’ 기록은 더 이상 전송되지 않습니다.';
  }

  @override
  String get discardTaken => '서버에서는 이미 꺼낸 상태이며, 버리면 새 소비기한으로 다시 들어가지 않습니다.';

  @override
  String get discardMaybeSent => '서버가 이미 받았다면 서버에는 기록이 남습니다.';

  @override
  String get keep => '유지';

  @override
  String get discard => '버리기';

  @override
  String openedTitle({required Object title}) {
    return '$title 개봉';
  }

  @override
  String markedTitle({required Object title}) {
    return '$title 체크함';
  }

  @override
  String unmarkedTitle({required Object title}) {
    return '$title 체크 해제함';
  }

  @override
  String get noDate => '소비기한 없음';

  @override
  String bestBefore({required Object date}) {
    return '소비기한 $date';
  }

  @override
  String alreadyTaken({required num n}) {
    return '이미 꺼낸 수량: $n';
  }

  @override
  String get withOwnPhoto => '직접 찍은 사진 있음';

  @override
  String get withPublicPicture => 'Open Food Facts 사진 있음';

  @override
  String bookedAt({required Object time}) {
    return '기록: $time';
  }

  @override
  String get waitingEntries => '대기 중인 기록';

  @override
  String get allSent => '모두 전송했습니다. 대기 중인 것이 없습니다.';

  @override
  String waitingForAddress({required Object server}) {
    return '주소 $server 대기 중입니다. 이 주소를 다시 설정하면 전송됩니다.';
  }

  @override
  String get sending => '동기화 중…';

  @override
  String get sendNow => '지금 전송';

  @override
  String refused({required Object error}) {
    return '거부됨: $error';
  }

  @override
  String willRetry({required Object error}) {
    return '다시 시도합니다: $error';
  }

  @override
  String get waitsForRefused => '거부된 앞 기록을 기다리는 중';

  @override
  String get takenNotPutBack => '꺼냄, 아직 다시 넣지 않음';

  @override
  String get sendAgain => '다시 전송';

  @override
  String get products => '제품';

  @override
  String get removedProducts => '삭제한 제품';

  @override
  String get noProducts => '아직 제품이 없습니다.';

  @override
  String tooMuchListed({required Object amount}) {
    return '‘재고’에 $amount 더 많이 있습니다. 수정해 주세요.';
  }

  @override
  String locationsNotLoaded({required Object message}) {
    return '보관 장소를 불러오지 못했습니다: $message';
  }

  @override
  String get stockWrongUntilThen => '그때까지 여기의 재고는 정확하지 않습니다.';

  @override
  String correctedChanged({required Object amount}) {
    return '재고를 수정했습니다. 그동안 다른 기록이 있어 현재 재고는 $amount입니다.';
  }

  @override
  String correctedPackages({required Object amount}) {
    return '없어진 포장을 뺐습니다. 남은 재고: $amount';
  }

  @override
  String correctedTo({required Object amount, required Object before}) {
    return '재고를 $before에서 $amount로 수정했습니다.';
  }

  @override
  String stockNotUpdated({required Object error}) {
    return '재고를 업데이트하지 못했습니다: $error';
  }

  @override
  String removeQuestion({required Object name}) {
    return '‘$name’ 제품을 삭제할까요?';
  }

  @override
  String removeStillStored({required Object amount, required num n}) {
    return '아직 재고가 $amount 있습니다. 다 사용할 때까지 ‘재고’에 남아 있습니다.';
  }

  @override
  String get removeProductHint =>
      '제품이 제품 목록에서 사라집니다. 제품 목록 오른쪽 위 메뉴의 ‘삭제한 제품’에서 찾아 복구할 수 있습니다.';

  @override
  String get productsAdminsOnly => '관리자만 제품을 바꿀 수 있습니다.';

  @override
  String get barcodeUnknownThere => 'Open Food Facts에 없는 바코드입니다.';

  @override
  String get brand => '브랜드';

  @override
  String get category => '분류';

  @override
  String get piecesPerPackage => '포장당 개수';

  @override
  String get dataUpToDate => '데이터가 이미 Open Food Facts와 같습니다.';

  @override
  String get acceptedNotSaved => '적용했습니다. ‘저장’을 눌러야 저장됩니다.';

  @override
  String get packageSizeHint => '재고에 추가할 때 이 수량을 제안합니다. 예: 달걀은 10';

  @override
  String get editProduct => '제품 편집';

  @override
  String get removeProduct => '제품 삭제';

  @override
  String currentStock({required Object stock}) {
    return '현재 $stock';
  }

  @override
  String get correct => '수정';

  @override
  String get nameHint => '브랜드는 빼고 입력해 주세요. 이름 앞에 표시됩니다.';

  @override
  String get barcode => '바코드';

  @override
  String get updateData => '데이터 업데이트';

  @override
  String get saveBarcodeFirst => '바코드가 바뀌었습니다. 먼저 저장한 다음 업데이트해 주세요.';

  @override
  String get usualLocation => '평소 보관 장소';

  @override
  String get usualLocationHint => '재고에 추가할 때 제안합니다';

  @override
  String get none => '없음';

  @override
  String get mainBarcode => '기본 바코드';

  @override
  String get minimumStock => '최소 재고';

  @override
  String get minimumOff => '꺼짐: 이 제품은 장보기 목록에 들어가지 않습니다.';

  @override
  String minimumOn({required Object n}) {
    return '재고가 $n보다 적으면 장보기 목록에 들어갑니다.';
  }

  @override
  String get idealStock => '적정 재고';

  @override
  String idealHint({required Object n}) {
    return '재고가 다시 $n이 될 때까지 삽니다.';
  }

  @override
  String get publicData => 'Open Food Facts 데이터';

  @override
  String get beforeEmpty => '지금까지 비어 있음';

  @override
  String before({required Object old}) {
    return '지금까지: $old';
  }

  @override
  String get accept => '적용';

  @override
  String get barcodeTooShort => '바코드가 너무 짧습니다.';

  @override
  String get addBarcode => '바코드 추가';

  @override
  String get holdBarcode => '카메라로 바코드를 비춰 주세요';

  @override
  String get orByHand => '또는 직접 입력';

  @override
  String severalWhich({required Object n}) {
    return '사진에 바코드가 $n개 있습니다. 어느 것인가요?';
  }

  @override
  String get scanAgain => '다시 스캔';

  @override
  String get recipeSuggestions => '요리 추천';

  @override
  String get recipeNeedsHint => '여기서 선택한 내용은 ‘홈’의 ‘요리 아이디어’에서 복사하는 글에 들어갑니다.';

  @override
  String get diet => '식단';

  @override
  String get allergies => '알레르기(사용하지 않음)';

  @override
  String get anythingElse => '더 필요한 것이 있나요?';

  @override
  String get addYourself => '직접 입력';

  @override
  String get otherNeedsExample => '예: 고수 빼기, 설탕 적게';

  @override
  String get aiWarning => 'AI는 틀릴 수 있습니다. 알레르기가 있으면 항상 포장의 원재료 목록을 확인해 주세요.';

  @override
  String isBackShort({required Object name}) {
    return '$name: 복구했습니다';
  }

  @override
  String get noRemovedProducts => '삭제한 제품이 없습니다.';

  @override
  String get restore => '복구';

  @override
  String sentMeanwhile({required Object what}) {
    return '$what. 그동안 전송되었습니다.';
  }

  @override
  String get allWaitingSent => '대기 중인 기록을 모두 전송했습니다.';

  @override
  String confirmedStock({required Object n, required Object what}) {
    return '$what, 현재 재고: $n';
  }

  @override
  String get unknownProduct => '알 수 없는 제품';

  @override
  String get nameNotAvailable => '이름을 불러올 수 없음';

  @override
  String get eanTooShort => 'EAN이 너무 짧습니다.';

  @override
  String get linkToProduct => '기존 제품에 연결';

  @override
  String get cameraNoImage => '카메라에서 사진을 받지 못했습니다. 다시 시도해 주세요.';

  @override
  String photoNotRead({required Object error}) {
    return '사진을 분석할 수 없습니다: $error';
  }

  @override
  String photoFailed({required Object error}) {
    return '사진을 찍지 못했습니다: $error';
  }

  @override
  String get bestBeforeDate => '소비기한';

  @override
  String get missingRestore => '제품 복구';

  @override
  String get missingName => '제품 이름';

  @override
  String get missingDate => '소비기한';

  @override
  String get missingSize => '포장당 개수';

  @override
  String get missingLocations => '서버의 보관 장소';

  @override
  String get missingLocation => '보관 장소';

  @override
  String inputKept({required Object message}) {
    return '$message 입력한 내용은 그대로 있습니다.';
  }

  @override
  String get locationGone => '선택한 보관 장소가 더 이상 없습니다. 확인한 다음 다시 추가해 주세요.';

  @override
  String storedDone({required Object n, required Object title}) {
    return '$title × $n: 재고에 추가했습니다';
  }

  @override
  String takenOutDone({required Object n, required Object title}) {
    return '$title × $n: 꺼냈습니다';
  }

  @override
  String openedDone({required Object date, required Object title}) {
    return '$title: 개봉, $date까지 보관 가능';
  }

  @override
  String get toStart => '홈으로';

  @override
  String get startOver => '처음부터';

  @override
  String get store => '재고에 추가';

  @override
  String get takeOut => '꺼내기';

  @override
  String removedFromList({required Object name}) {
    return '‘$name’ 제품은 제품 목록에서 삭제되었습니다.';
  }

  @override
  String get removedCannotStore => '관리자가 복구해야 재고에 추가할 수 있습니다.';

  @override
  String get removedCanTakeOut => '남아 있는 것은 꺼낼 수 있습니다.';

  @override
  String severalBarcodes({required Object n}) {
    return '사진에 바코드가 $n개 있습니다';
  }

  @override
  String get whichItem => '어떤 제품인가요?';

  @override
  String get searchingName => '이름 찾는 중…';

  @override
  String get holdDate => '소비기한을 틀 가운데에 맞춰 주세요';

  @override
  String get dateNearEdge => '날짜를 가운데로 더 옮겨 주세요';

  @override
  String get dateSideways => '포장이나 휴대전화를 돌려 주세요';

  @override
  String get dateHoldStill => '움직이지 말아 주세요';

  @override
  String get noDateYet =>
      '아직 날짜를 인식하지 못했습니다. 조명을 켜거나, 거리를 바꾸거나, 날짜를 직접 선택해 주세요.';

  @override
  String get takeDatePhoto => '사진에서 읽기';

  @override
  String get byHand => '직접 입력';

  @override
  String get phoneCamera => '카메라 앱';

  @override
  String get withoutDate => '소비기한 없음';

  @override
  String get foundDate => '인식한 날짜';

  @override
  String get monthOnly =>
      '연도와 월만 읽어서 그달의 마지막 날로 정했습니다. 포장에 일도 적혀 있으면 다시 찍어 주세요.';

  @override
  String yearAdded({required Object year}) {
    return '연도를 읽지 못해 $year년으로 정했습니다. 포장에 연도가 적혀 있으면 다시 찍어 주세요.';
  }

  @override
  String get maybeMade => '혹시 제조일인가요? 그렇다면 소비기한을 다시 찍어 주세요.';

  @override
  String get noDateFound => '날짜를 인식하지 못했습니다.';

  @override
  String get retake => '다시 찍기';

  @override
  String get eanByHand => 'EAN 직접 입력';

  @override
  String get searchEan => 'EAN 검색';

  @override
  String get searchAgain => '제품 다시 검색';

  @override
  String get product => '제품';

  @override
  String get productSuggested => '새 제품. Open Food Facts의 제안입니다. 확인해 주세요';

  @override
  String get productNew => '새 제품입니다. 이름을 입력해 주세요';

  @override
  String get productOffline =>
      '브랜드와 이름을 입력해 주세요. 서버에 이미 있는 바코드라면 기존 제품을 사용합니다.';

  @override
  String get productOfflineCheck =>
      '내용을 확인해 주세요. 서버에 이미 있는 바코드라면 기존 제품을 사용합니다.';

  @override
  String get publicSearching => '서버에 연결할 수 없습니다. 앱이 Open Food Facts에서 찾는 중…';

  @override
  String get publicFound => '서버에 연결할 수 없습니다. Open Food Facts에서 직접 가져온 제안입니다.';

  @override
  String get publicUnknown => '서버에 연결할 수 없습니다. Open Food Facts에도 없는 바코드입니다.';

  @override
  String get publicUnreachable =>
      '서버와 Open Food Facts 모두 연결할 수 없습니다. Wi-Fi, VPN 또는 모바일 데이터를 확인해 주세요.';

  @override
  String get retakeDate => '소비기한 다시 찍기';

  @override
  String get storageLocation => '보관 장소';

  @override
  String get noneAvailable => '없음';

  @override
  String get reloadLocations => '보관 장소 다시 불러오기';

  @override
  String get addLocation => '보관 장소 추가';

  @override
  String get productPicture => '제품 사진';

  @override
  String get ownPhoto => '직접 찍은 사진';

  @override
  String get publicPicture => 'Open Food Facts 사진';

  @override
  String get takePhoto => '사진 찍기';

  @override
  String get noPictureChoice => '사진 없음';

  @override
  String get offlineTakeOutOnly => '연결이 없으면 휴대전화에 저장된 제품만 꺼낼 수 있습니다.';

  @override
  String get notInStock => '현재 재고에 없는 제품입니다.';

  @override
  String get nextProduct => '다음 제품';

  @override
  String get takeFirst => '먼저 꺼낼 것';

  @override
  String get takeFromThis => '이 포장에서 꺼내기';

  @override
  String get chooseOtherPackage => '다른 포장 선택';

  @override
  String get packageLess => '− 포장';

  @override
  String get packageMore => '+ 포장';

  @override
  String piecesPerPackageIs({required Object n}) {
    return '포장당 개수: $n';
  }

  @override
  String rememberedSize({required Object size}) {
    return '지금까지 기억한 값: $size.';
  }

  @override
  String sizeInName({required Object amount}) {
    return '이름에 $amount라고 적혀 있습니다. 포장 하나의 내용물인가요?';
  }

  @override
  String acceptNumber({required Object n}) {
    return '$n 적용';
  }

  @override
  String get quantity => '수량';

  @override
  String stillMissing({required Object what}) {
    return '아직 필요한 것: $what';
  }

  @override
  String storePieces({required Object amount}) {
    return '$amount 재고에 추가';
  }

  @override
  String get opened => '개봉함';

  @override
  String get addressSaved => '주소를 저장했습니다';

  @override
  String get loggedIn => '로그인됨';

  @override
  String loggedInAs({required Object name}) {
    return '$name 님으로 로그인됨';
  }

  @override
  String get userNotLoaded => '사용자를 불러오지 못했습니다';

  @override
  String get historyHint => '누가 언제 무엇을 기록했는지';

  @override
  String get users => '사용자';

  @override
  String get usersHint => '만들기, 차단, 비밀번호, 권한';

  @override
  String get settings => '설정';

  @override
  String get productsHint => '지금까지 스캔한 모든 제품(재고가 없어도 포함)';

  @override
  String get recipeNeedsEmpty => '식단과 알레르기 입력';

  @override
  String get maintenanceTasks => '유지 관리 작업';

  @override
  String get maintenanceHint => '필터 교체 같은 작업입니다. 예정일이 된 작업은 ‘홈’에 표시됩니다.';

  @override
  String get server => '서버';

  @override
  String get saveAddress => '주소 저장';

  @override
  String get appearance => '화면';

  @override
  String get themeSystem => '시스템';

  @override
  String get themeLight => '밝게';

  @override
  String get themeDark => '어둡게';

  @override
  String get showOcr => 'OCR 원문 표시';

  @override
  String get showOcrHint => '소비기한을 스캔할 때 읽은 내용을 표시합니다.';

  @override
  String get ocrLabHint => '아무것도 기록하지 않고 소비기한 읽기를 시험합니다.';

  @override
  String get logOutHint => '로그인 화면으로 돌아갑니다.';

  @override
  String get logOutQuestion => '로그아웃할까요?';

  @override
  String get logOut => '로그아웃';

  @override
  String get shoppingEmpty =>
      '살 것이 없습니다. 최소 재고보다 적어진 제품이 여기에 표시됩니다. 최소 재고는 ‘옵션 → 제품’에서 설정합니다.';

  @override
  String get roleAdmin => '관리자';

  @override
  String get roleUser => '사용자';

  @override
  String userCanLogIn({required Object name}) {
    return '$name 님이 이제 로그인할 수 있습니다';
  }

  @override
  String get thisIsYou => '본인입니다. 차단하거나 권한을 바꾸는 것은 다른 관리자만 할 수 있습니다.';

  @override
  String get newPassword => '새 비밀번호';

  @override
  String get newPasswordLogsOut => '모든 기기에서 로그아웃됩니다';

  @override
  String get newPasswordNextLogin => '다음 로그인부터 적용됩니다';

  @override
  String get revokeAdmin => '관리자 권한 해제';

  @override
  String get revokeAdminHint => '재고 추가와 사용은 계속할 수 있습니다';

  @override
  String get makeAdmin => '관리자로 지정';

  @override
  String get makeAdminHint => '사용자와 제품도 관리할 수 있습니다';

  @override
  String get block => '차단';

  @override
  String get blockHint => '즉시 사용할 수 없게 됩니다';

  @override
  String get unblock => '차단 해제';

  @override
  String get unblockHint => '다시 로그인할 수 있습니다';

  @override
  String get ownPasswordSaved => '새 비밀번호를 저장했습니다. 새 비밀번호로 다시 로그인해 주세요.';

  @override
  String passwordSaved({required Object name}) {
    return '$name 님의 새 비밀번호를 저장했습니다';
  }

  @override
  String makeAdminQuestion({required Object name}) {
    return '$name 님을 관리자로 지정할까요?';
  }

  @override
  String get makeAdminWarning =>
      '관리자는 모든 작업을 할 수 있으며, 다른 사용자를 차단하거나 비밀번호를 바꿀 수도 있습니다.';

  @override
  String get giveRights => '권한 주기';

  @override
  String blockQuestion({required Object name}) {
    return '$name 님을 차단할까요?';
  }

  @override
  String get blockWarning =>
      '모든 기기에서 로그아웃됩니다. 기록은 그대로 남고, 차단은 언제든지 해제할 수 있습니다.';

  @override
  String get newUser => '새 사용자';

  @override
  String userYou({required Object name}) {
    return '$name(본인)';
  }

  @override
  String get saveAnyway => '그래도 저장';

  @override
  String unclearPassword({required Object message}) {
    return '$message\n새 비밀번호가 이미 적용되었는지 알 수 없습니다.';
  }

  @override
  String newPasswordFor({required Object name}) {
    return '$name 님의 새 비밀번호';
  }

  @override
  String get ownPasswordHint =>
      '이후 이 휴대전화에서도 새 비밀번호로 다시 로그인해야 합니다. 대기 중인 기록은 유지됩니다.';

  @override
  String passwordHint({required Object name}) {
    return '이후 $name 님은 모든 기기에서 다시 로그인해야 합니다.';
  }

  @override
  String get usernameRules => '3자 이상: 영문자, 숫자, 마침표, _, -';

  @override
  String atLeast({required Object n}) {
    return '$n자 이상';
  }

  @override
  String atLeastSoFar({required Object count, required Object n}) {
    return '$n자 이상, 현재 $count자';
  }

  @override
  String atMost({required Object n}) {
    return '$n자 이하';
  }

  @override
  String get adminHint => '사용자와 제품도 관리할 수 있습니다';

  @override
  String barcodeAt({required Object barcode, required Object position}) {
    return '바코드($position), $barcode';
  }

  @override
  String get cameraDenied => '카메라 권한이 없어 직접 입력만 할 수 있습니다.';

  @override
  String get openSettings => '설정 열기';

  @override
  String get restartCamera => '카메라 다시 시작';

  @override
  String get tapBarcode => '바코드를 누르거나 가운데에 맞춰 주세요';

  @override
  String get tapOrHold => '잠시 그대로 두거나 다른 것을 눌러 주세요';

  @override
  String get zoom => '확대/축소';

  @override
  String get lightOff => '조명 끄기';

  @override
  String get lightOn => '조명 켜기';

  @override
  String get stockReloaded => '재고를 다시 불러왔습니다. 입력한 내용을 다시 확인해 주세요.';

  @override
  String get unclearCorrection =>
      '수정한 내용이 도착했는지 알 수 없습니다. ‘다시 시도’를 눌러도 두 번 기록되지 않습니다.';

  @override
  String stockChange({
    required Object after,
    required Object before,
    required Object n,
  }) {
    return '$before에서 $after로, $n';
  }

  @override
  String get correctStock => '재고 수정';

  @override
  String howMuchReally({required Object name}) {
    return '$name: 실제로 몇 개 있나요?';
  }

  @override
  String sameButListed({required Object app, required Object listed}) {
    return '$app의 수량과 같지만 ‘재고’에는 아직 $listed 있습니다.';
  }

  @override
  String sameStock({required Object app}) {
    return '$app의 수량과 같습니다.';
  }

  @override
  String get reason => '사유';

  @override
  String get tryAgain => '다시 시도';

  @override
  String get whichMissingOne => '어느 것이 없나요?';

  @override
  String whichMissing({required Object n}) {
    return '없어진 $n개는 어느 것인가요?';
  }

  @override
  String chosenOf({required Object all, required Object n}) {
    return '선택: $all개 중 $n개';
  }

  @override
  String get discardChanges => '변경한 내용을 버릴까요?';

  @override
  String get keepEditing => '계속 편집';

  @override
  String get notProtected => '보호되지 않은 연결';

  @override
  String notProtectedText({required Object address}) {
    return '$address 주소는 집 안 네트워크에 있지 않습니다. 사용자 이름과 비밀번호가 암호화되지 않은 채 인터넷으로 전송되어 다른 사람이 읽을 수 있습니다.\n\n서버가 https를 지원하면 주소 앞에 ‘https://’를 붙여 입력해 주세요.';
  }

  @override
  String get whichPackage => '어느 포장에서 꺼내나요?';

  @override
  String get firstToExpire => '기한이 가장 가까운 것';

  @override
  String get standard => '기본값';

  @override
  String get waitingForServer => '서버 대기 중';

  @override
  String remembersForProduct({required Object app}) {
    return '$app에서 이 제품의 숫자를 기억합니다.';
  }

  @override
  String get howManyInPackage => '포장 하나에 몇 개 들어 있나요?';

  @override
  String get otherNumber => '다른 숫자';

  @override
  String get ok => '확인';

  @override
  String get alreadyTakenQuestion => '이미 꺼낸 것이 있나요?';

  @override
  String get yesNothingLeft => '예, 남은 것이 없습니다';

  @override
  String get productOpened => '제품 개봉';

  @override
  String get howLongOpened => '개봉 후 며칠 동안 보관할 수 있나요?';

  @override
  String get cannotKeepLonger => '개봉해도 기한은 늘어나지 않습니다.';

  @override
  String newDate({required Object date}) {
    return '새 소비기한: $date';
  }

  @override
  String get less => '줄이기';

  @override
  String get enterNumber => '숫자 입력';

  @override
  String get more => '늘리기';

  @override
  String sizeFromPublic({required Object amount}) {
    return '$amount(Open Food Facts 기준)';
  }

  @override
  String get otherSize => '기타';

  @override
  String sizeSuggested({required Object n}) {
    return 'Open Food Facts에 따르면 $n개입니다. 올바른 숫자를 눌러 주세요.';
  }

  @override
  String barcodeAlreadyHere({required Object barcode}) {
    return '이 제품에는 바코드 $barcode번이 이미 있습니다.';
  }

  @override
  String addBarcodeHint({required Object barcode}) {
    return '바코드 $barcode번을 이 제품에 연결합니다.';
  }

  @override
  String barcodeAdded({required Object barcode, required Object size}) {
    return '바코드 $barcode번을 추가했습니다. $size.';
  }

  @override
  String sameProduct({required Object message}) {
    return '$message. 같은 제품인가요?';
  }

  @override
  String mergedHere({required Object amount, required Object product}) {
    return '‘$product’ 제품을 이 제품에 합쳤습니다. 재고: $amount';
  }

  @override
  String remembersForOneBarcode({
    required Object app,
    required Object barcode,
  }) {
    return '$app에서 바코드 $barcode번의 숫자를 기억합니다.';
  }

  @override
  String get removeBarcodeQuestion => '바코드를 삭제할까요?';

  @override
  String removeBarcodeHint({required Object barcode}) {
    return '다음에 스캔하면 $barcode번은 다시 등록되지 않은 바코드가 됩니다. 재고는 바뀌지 않습니다.';
  }

  @override
  String barcodeRemoved({required Object barcode}) {
    return '바코드 $barcode번을 삭제했습니다.';
  }

  @override
  String get noBarcodeYet => '아직 없음';

  @override
  String get barcodes => '바코드';

  @override
  String get furtherBarcodes => '추가 바코드';

  @override
  String get noBarcode => '이 제품에는 바코드가 없습니다.';

  @override
  String get mergeWithOther => '다른 제품과 합치기';

  @override
  String changeBarcode({required Object barcode}) {
    return '바코드 $barcode번 바꾸기';
  }

  @override
  String get changeSize => '포장당 개수 바꾸기';

  @override
  String cameraNotOpening({required Object error}) {
    return '카메라를 열 수 없습니다: $error';
  }

  @override
  String photoNotReadable({required Object error}) {
    return '사진을 읽을 수 없습니다: $error';
  }

  @override
  String get searchingPicture => '서버가 Open Food Facts에서 찾는 중…';

  @override
  String get noPublicPicture => 'Open Food Facts에 이 제품의 사진이 없습니다.';

  @override
  String get fetchingPicture => '서버가 사진을 가져오고 있습니다. 최대 20초가 걸립니다.';

  @override
  String get pictureAccepted => '사진을 저장했습니다.';

  @override
  String get takeThisPicture => '이 사진을 사용할까요?';

  @override
  String get pictureReplaced => '현재 사진은 사라집니다.';

  @override
  String get replace => '교체';

  @override
  String get cameraOpening => '카메라를 여는 중…';

  @override
  String get photoUploading => '사진을 올리는 중…';

  @override
  String get photoSaved => '사진을 저장했습니다.';

  @override
  String get removePictureQuestion => '사진을 삭제할까요?';

  @override
  String get removePictureHint => '서버에서 사진이 삭제됩니다.';

  @override
  String get pictureRemoving => '사진을 삭제하는 중…';

  @override
  String get pictureRemoved => '사진을 삭제했습니다.';

  @override
  String get uploadAgain => '사진 다시 올리기';

  @override
  String get removePicture => '사진 삭제';

  @override
  String get cropPicture => '사진 자르기';

  @override
  String get crop => '자르기';

  @override
  String get cropHint => '상품만 보일 때까지 모서리나 가장자리를 끌어 주세요.';

  @override
  String get wholePicture => '전체 사진';

  @override
  String get cropFailed => '사진을 자를 수 없습니다.';

  @override
  String get fetchPicture => 'Open Food Facts에서 사진 가져오기';

  @override
  String get pictureLoading => '사진을 불러오는 중…';

  @override
  String get pictureNotShown =>
      '지금은 사진을 표시할 수 없습니다. 그래도 사용할 수 있으며, 서버가 직접 가져옵니다.';

  @override
  String get loadAgain => '다시 불러오기';

  @override
  String address({required Object app}) {
    return '$app 주소';
  }

  @override
  String get checking => '확인 중…';

  @override
  String get checkConnection => '연결 확인';

  @override
  String get expiryDate => '소비기한';

  @override
  String get sortBy => '정렬 기준';

  @override
  String get reset => '초기화';

  @override
  String get choosePeriod => '기간 선택';

  @override
  String notCurrent({required Object error}) {
    return '최신 정보가 아닙니다: $error';
  }

  @override
  String expiredDays({required Object n}) {
    return '기한이 $n일 지남';
  }

  @override
  String get expiredYesterday => '기한이 어제 끝남';

  @override
  String get expiresToday => '오늘까지';

  @override
  String get openWaiting => '해결하려면 홈에서 대기 중인 기록을 눌러 주세요.';

  @override
  String refusedCount({required num n}) {
    return '$n건 거부됨, 확인해 주세요';
  }

  @override
  String get tapToView => '눌러서 보기';

  @override
  String get sendingFailed => '전송 중에 오류가 발생했습니다. 다시 시도합니다.';

  @override
  String offlineAsOf({required Object time}) {
    return '연결이 없습니다. $time 기준 정보입니다.';
  }

  @override
  String get discardPictures => '사진을 버릴까요?';

  @override
  String get discardPicturesHint => '재고는 그대로 유지되고 사진만 더 이상 전송되지 않습니다.';

  @override
  String get continueWithoutPicture => '사진 없이 계속';

  @override
  String get sendPictureAgain => '사진 다시 전송';

  @override
  String picturesForAddress({required Object server}) {
    return '제품 사진이 주소 $server 대기 중입니다. 이 주소를 다시 설정하면 전송됩니다.';
  }

  @override
  String get discardPicturesButton => '사진 버리기';
}
