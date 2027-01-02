// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'texts.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class TextsEs extends Texts {
  TextsEs([String locale = 'es']) : super(locale);

  @override
  String get languageName => 'Español';

  @override
  String get languageFlag => '🇪🇸';

  @override
  String get language => 'Idioma';

  @override
  String get languageOfPhone => 'Como el teléfono';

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
      other: '$n unidades',
      one: '$n unidad',
    );
    return '$_temp0';
  }

  @override
  String get piecesUnit => 'unidades';

  @override
  String amountOf({required Object amount, required Object part}) {
    return '$part de $amount';
  }

  @override
  String inStockAmount({required Object amount}) {
    return '$amount en existencias';
  }

  @override
  String packages({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n paquetes',
      one: '$n paquete',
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
    return '$packages y $rest = $total';
  }

  @override
  String get left => 'a la izquierda';

  @override
  String get right => 'a la derecha';

  @override
  String get top => 'arriba';

  @override
  String get bottom => 'abajo';

  @override
  String nthFromLeft({required Object n}) {
    return 'n.º $n desde la izquierda';
  }

  @override
  String nthFromTop({required Object n}) {
    return 'n.º $n desde arriba';
  }

  @override
  String mergeUnclear({
    required Object amount,
    required Object source,
    required Object target,
  }) {
    return '«$source» ya no existe. No se puede saber si se unió a «$target». Existencias actuales allí: $amount.';
  }

  @override
  String mergeFailed({required Object source, required Object target}) {
    return '«$source» ya no existe. No se unió a «$target».';
  }

  @override
  String get all => 'Todos';

  @override
  String get expired => 'Caducados';

  @override
  String get urgent => 'Urgentes';

  @override
  String get soon => 'Pronto';

  @override
  String get nothingExpiring => 'Nada caduca en los próximos 14 días.';

  @override
  String get nothingExpired => 'No hay nada caducado.';

  @override
  String get nothingUrgent => 'Nada caduca hoy ni en los próximos 3 días.';

  @override
  String get nothingSoon => 'Nada caduca dentro de 4 a 7 días.';

  @override
  String undoTakeOutBy({required Object amount, required Object title}) {
    return '$title: las existencias aumentan en $amount. La fecha de caducidad y el lugar siguen como estaban.';
  }

  @override
  String undoTakeOutTo({
    required Object amount,
    required Object before,
    required Object title,
  }) {
    return '$title: las existencias pasan de $before a $amount. La fecha de caducidad y el lugar siguen como estaban.';
  }

  @override
  String putBackDone({required Object amount, required Object title}) {
    return '$title: devuelto. Existencias: $amount';
  }

  @override
  String get assignBarcode => 'Asignar código de barras';

  @override
  String get assignBarcodeQuestion => '¿Asignar el código de barras?';

  @override
  String get assign => 'Asignar';

  @override
  String assignBarcodeTo({required Object barcode, required Object product}) {
    return 'El código de barras $barcode pertenecerá entonces a «$product».';
  }

  @override
  String assignBarcodeToSize({
    required Object barcode,
    required Object product,
    required Object size,
  }) {
    return 'El código de barras $barcode pertenecerá entonces a «$product», $size.';
  }

  @override
  String entriesStillWaiting({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n movimientos siguen pendientes',
      one: '$n movimiento sigue pendiente',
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
      other: 'se enviarán',
      one: 'se enviará',
    );
    return 'Registrado por: $names. Después de iniciar sesión, $_temp0 con el nombre «$name».\n\nSi no lo desea, inicie sesión primero con el nombre correcto.';
  }

  @override
  String dateBy({required Object date, required Object who}) {
    return '$date por $who';
  }

  @override
  String taskDone({required Object name}) {
    return '«$name»: hecho.';
  }

  @override
  String taskDoneNext({required Object date, required Object name}) {
    return '«$name»: hecho. Próxima fecha: $date.';
  }

  @override
  String taskOpen({required Object name}) {
    return '«$name» vuelve a estar pendiente.';
  }

  @override
  String taskOpenDue({required Object date, required Object name}) {
    return '«$name» vuelve a estar pendiente, fecha prevista $date.';
  }

  @override
  String daysWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'días',
      one: 'día',
    );
    return '$_temp0';
  }

  @override
  String weeksWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'semanas',
      one: 'semana',
    );
    return '$_temp0';
  }

  @override
  String monthsWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'meses',
      one: 'mes',
    );
    return '$_temp0';
  }

  @override
  String yearsWord({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'años',
      one: 'año',
    );
    return '$_temp0';
  }

  @override
  String everyDays({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'cada $n días',
      one: 'cada día',
    );
    return '$_temp0';
  }

  @override
  String everyWeeks({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'cada $n semanas',
      one: 'cada semana',
    );
    return '$_temp0';
  }

  @override
  String everyMonths({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'cada $n meses',
      one: 'cada mes',
    );
    return '$_temp0';
  }

  @override
  String everyYears({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'cada $n años',
      one: 'cada año',
    );
    return '$_temp0';
  }

  @override
  String removedWithStock({required Object stock}) {
    return 'Eliminado, $stock';
  }

  @override
  String minimumIs({required Object n}) {
    return 'Existencias mínimas $n';
  }

  @override
  String idealIs({required Object n}) {
    return 'Existencias ideales $n';
  }

  @override
  String mergeLosesOne({required Object product, required Object what}) {
    return '$what de «$product»: este valor se pierde.';
  }

  @override
  String mergeLosesBoth({
    required Object ideal,
    required Object minimum,
    required Object product,
  }) {
    return '$minimum y $ideal de «$product»: estos valores se pierden.';
  }

  @override
  String mergeStockLess({required Object after, required Object amount}) {
    return 'Allí se ha sacado más de lo que se añadió: $amount. Existencias después: $after.';
  }

  @override
  String mergeStockMore({
    required Object after,
    required Object amount,
    required num n,
  }) {
    return 'Existencias que se suman: $amount. Existencias después: $after. Si allí un paquete de seis cuenta como 1, seguirá así. Después puede cambiar la cantidad con «Corregir».';
  }

  @override
  String storeTitle({required Object n, required Object title}) {
    return 'Añadir $n × $title';
  }

  @override
  String takeOutTitle({required Object n, required Object title}) {
    return 'Sacar $n × $title';
  }

  @override
  String fromPackage({required Object package}) {
    return 'del paquete $package';
  }

  @override
  String packageNumber({required Object n}) {
    return 'n.º $n';
  }

  @override
  String stillListed({required Object amount, required Object app}) {
    return 'En «Existencias» todavía figuran $amount. $app no sabe qué paquetes faltan.';
  }

  @override
  String get stillListedFix => 'Puede quitarlos con «Corregir».';

  @override
  String get packageNotAvailable => 'El paquete elegido ya no está disponible.';

  @override
  String get firstAgain => 'Ahora vuelve a valer el que caduca primero.';

  @override
  String openedHalf({required Object error, required Object title}) {
    return '1 × $title se ha sacado, pero aún no se ha devuelto con la nueva fecha de caducidad: $error Lo encontrará en los movimientos pendientes.';
  }

  @override
  String get queuedLater => 'Guardado en el teléfono, se enviará más tarde.';

  @override
  String get queuedBehindRefused =>
      'Guardado en el teléfono, se enviará después del movimiento rechazado anterior.';

  @override
  String productKnown({required Object n}) {
    return 'Conocido, existencias actuales: $n';
  }

  @override
  String productRemoved({required Object n}) {
    return 'Eliminado, existencias actuales: $n';
  }

  @override
  String isAdminNow({required Object name}) {
    return '$name ahora es administrador';
  }

  @override
  String isUserNow({required Object name}) {
    return '$name ahora es un usuario normal';
  }

  @override
  String isUnblocked({required Object name}) {
    return '$name está desbloqueado';
  }

  @override
  String isBlocked({required Object name}) {
    return '$name está bloqueado';
  }

  @override
  String get blocked => 'bloqueado';

  @override
  String get reasonCounted => 'Recontado';

  @override
  String get reasonThrownAway => 'Tirado';

  @override
  String get reasonGivenAway => 'Regalado';

  @override
  String changeLess({required Object change}) {
    return '$change menos.';
  }

  @override
  String changeMoreListed({required Object change, required Object listed}) {
    return '$change más. En «Existencias» todavía figuran $listed.';
  }

  @override
  String changeMore({required Object change}) {
    return '$change más, sin fecha de caducidad.';
  }

  @override
  String takenFromThis({required Object amount, required num n}) {
    return 'Cantidad que ya se había sacado antes: $amount. ¿Era de este paquete?';
  }

  @override
  String takenFromThese({
    required Object amount,
    required num n,
    required Object quantity,
  }) {
    return 'Cantidad que ya se había sacado antes: $amount. ¿Era de estas $quantity?';
  }

  @override
  String takenMore({required Object amount}) {
    return 'Con «Sí», todo esto ya está usado y todavía faltan $amount.';
  }

  @override
  String noThereAre({required num n}) {
    return 'No, hay $n';
  }

  @override
  String yesLeft({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Sí, quedan $n',
      one: 'Sí, queda $n',
    );
    return '$_temp0';
  }

  @override
  String perPackage({required Object amount}) {
    return '$amount por paquete';
  }

  @override
  String barcodeSize({required Object barcode, required Object size}) {
    return 'Código de barras $barcode: $size.';
  }

  @override
  String sizeNotSaved({
    required Object barcode,
    required Object error,
    required Object n,
  }) {
    return 'Solo falta guardar el tamaño del paquete ($n): $error\nPuede cambiarlo arriba, en el código de barras $barcode.';
  }

  @override
  String barcodesSame({required Object amount, required Object n}) {
    return '$n códigos de barras con $amount cada uno';
  }

  @override
  String barcodesDifferent({
    required Object first,
    required Object last,
    required Object n,
  }) {
    return '$n códigos de barras con $first y $last';
  }

  @override
  String barcodeAndMore({required Object barcode, required num n}) {
    return '$barcode y $n más';
  }

  @override
  String showProducts({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Mostrar $n productos',
      one: 'Mostrar $n producto',
    );
    return '$_temp0';
  }

  @override
  String nextDays({required Object n}) {
    return 'Próximos $n días';
  }

  @override
  String lastDays({required Object n}) {
    return 'Últimos $n días';
  }

  @override
  String olderThanDays({required Object n}) {
    return 'Hace más de $n días';
  }

  @override
  String get lastStored => 'Añadido por última vez';

  @override
  String daysLeft({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'quedan $n días',
      one: 'queda $n día',
    );
    return '$_temp0';
  }

  @override
  String entriesKept({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n movimientos siguen pendientes en este teléfono. Se conservan.',
      one: '$n movimiento sigue pendiente en este teléfono. Se conserva.',
    );
    return '$_temp0';
  }

  @override
  String entriesNotSentHere({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n movimientos de este producto todavía no han llegado',
      one: '$n movimiento de este producto todavía no ha llegado',
    );
    return '$_temp0 al servidor.';
  }

  @override
  String entriesNotSent({required num n, required Object product}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n movimientos de «$product» todavía no han llegado',
      one: '$n movimiento de «$product» todavía no ha llegado',
    );
    return '$_temp0 al servidor.';
  }

  @override
  String sentWhenReachable({required num n}) {
    return 'Se enviará en cuanto el servidor esté accesible';
  }

  @override
  String entriesElsewhere({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n movimientos',
      one: '$n movimiento',
    );
    return '$_temp0 para otra dirección del servidor';
  }

  @override
  String entriesWaiting({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n movimientos pendientes',
      one: '$n movimiento pendiente',
    );
    return '$_temp0';
  }

  @override
  String get todayInText => 'hoy';

  @override
  String picturesWaiting({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other:
          '$n imágenes de productos se guardarán en cuanto el servidor esté accesible.',
      one:
          '$n imagen de producto se guardará en cuanto el servidor esté accesible.',
    );
    return '$_temp0';
  }

  @override
  String pictureMissing({required Object error, required Object product}) {
    return '«$product» se ha añadido, pero falta la imagen: $error También puede añadirla más tarde, en «Opciones → Productos».';
  }

  @override
  String get vegetarian => 'Vegetariano';

  @override
  String get vegan => 'Vegano';

  @override
  String get glutenFree => 'Sin gluten';

  @override
  String get lactoseFree => 'Sin lactosa';

  @override
  String get nuts => 'Frutos de cáscara';

  @override
  String get peanuts => 'Cacahuetes';

  @override
  String get milk => 'Leche';

  @override
  String get eggs => 'Huevos';

  @override
  String get soy => 'Soja';

  @override
  String get fish => 'Pescado';

  @override
  String get crustaceans => 'Crustáceos';

  @override
  String get molluscs => 'Moluscos';

  @override
  String get celery => 'Apio';

  @override
  String get mustard => 'Mostaza';

  @override
  String get sesame => 'Sésamo';

  @override
  String get lupin => 'Altramuces';

  @override
  String get sulphites => 'Sulfitos';

  @override
  String get gluten => 'Gluten';

  @override
  String without({required Object what}) {
    return 'sin $what';
  }

  @override
  String get promptNeeds =>
      'Esto vale para cada receta y tiene prioridad sobre todo lo demás:';

  @override
  String promptDiet({required Object list}) {
    return 'Alimentación: $list';
  }

  @override
  String promptAllergies({required Object list}) {
    return 'Alergias, tampoco se admiten trazas: $list';
  }

  @override
  String promptOther({required Object text}) {
    return 'Además: $text';
  }

  @override
  String get promptSkip =>
      'Deja fuera los alimentos que tengo en casa y no encajan, aunque caduquen pronto.';

  @override
  String get promptCheck =>
      'Nombra los productos cuya lista de ingredientes debo comprobar en el envase.';

  @override
  String get sessionExpired =>
      'Su sesión ha caducado. Vuelva a iniciar sesión.';

  @override
  String savedLoginUnreadable({required Object error}) {
    return 'No se puede leer la sesión guardada: $error';
  }

  @override
  String get start => 'Inicio';

  @override
  String get scan => 'Escanear';

  @override
  String get stock => 'Existencias';

  @override
  String get options => 'Opciones';

  @override
  String packagesNone({required Object amount}) {
    return '$amount, ningún paquete entero';
  }

  @override
  String get noCamera => 'No se ha encontrado ninguna cámara';

  @override
  String get cameraError => 'Error de la cámara';

  @override
  String get cameraNotStarting => 'La cámara no se inicia.';

  @override
  String cameraErrorDetails({required Object error}) {
    return 'Error de la cámara: $error';
  }

  @override
  String get cameraStalled => 'La cámara ha dejado de enviar imágenes.';

  @override
  String get enterAddress => 'Introduzca una dirección';

  @override
  String get invalidAddress => 'Dirección no válida, p. ej. 192.168.1.10:8000';

  @override
  String get otherServerLogin =>
      'Todavía no ha iniciado sesión en esta dirección. Vuelva a iniciar sesión.';

  @override
  String get noLoginToken =>
      'El servidor no ha enviado ningún token de sesión.';

  @override
  String get pleaseLogIn => 'Vuelva a iniciar sesión.';

  @override
  String get adminsOnly => 'Solo pueden hacerlo los administradores.';

  @override
  String checkNoHttps({required Object message}) {
    return '$message\nSin https, otras personas en Internet podrían leer la contraseña.';
  }

  @override
  String get checkNoDatabase =>
      'El servidor funciona, pero no accede a su base de datos.';

  @override
  String checkNotOurs({required Object app, required Object status}) {
    return 'En esta dirección no responde ningún $app (HTTP $status).';
  }

  @override
  String get checkOk => 'Conectado. El servidor y la base de datos responden.';

  @override
  String get checkLoginValid => 'Conectado. La sesión guardada es válida.';

  @override
  String get checkLoginExpired =>
      'Conectado, pero la sesión guardada ha caducado.';

  @override
  String checkLoginUnknown({required Object status}) {
    return 'Conectado. No se ha podido comprobar la sesión (HTTP $status).';
  }

  @override
  String unexpectedAnswer({required Object app}) {
    return 'Respuesta inesperada. ¿Es esta la dirección de $app?';
  }

  @override
  String serverStillBusy({required Object seconds}) {
    return 'El servidor no ha terminado después de $seconds s.';
  }

  @override
  String serverNoAnswer({required Object seconds}) {
    return 'El servidor no responde (espera de $seconds s).';
  }

  @override
  String get serverOffline =>
      'Servidor no accesible. Compruebe el wifi o la VPN.';

  @override
  String get tlsFailed =>
      'Ha fallado la conexión segura (compruebe el certificado).';

  @override
  String get notAllowed => 'No tiene permiso para esto.';

  @override
  String get notFound => 'No encontrado.';

  @override
  String tooManyAttempts({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n segundos',
      one: '$n segundo',
    );
    return 'Demasiados intentos. Vuelva a intentarlo dentro de $_temp0.';
  }

  @override
  String get tooManyAttemptsLater =>
      'Demasiados intentos. Vuelva a intentarlo más tarde.';

  @override
  String serverError({required Object status}) {
    return 'Error del servidor (HTTP $status).';
  }

  @override
  String requestFailed({required Object status}) {
    return 'La solicitud ha fallado (HTTP $status).';
  }

  @override
  String get taskChanged =>
      'La tarea ha cambiado mientras tanto. Vuelva a revisarla.';

  @override
  String get photoUnreadable => 'No se puede leer la foto del teléfono.';

  @override
  String get serverChanged => 'Se ha cambiado la dirección del servidor.';

  @override
  String get queueUnreadable =>
      'No se pueden leer los movimientos pendientes del teléfono.';

  @override
  String get queueNotSaved =>
      'No se ha podido guardar el movimiento en el teléfono.';

  @override
  String get appError =>
      'Error inesperado en la aplicación. Si continúa, descarte el movimiento y regístrelo de nuevo.';

  @override
  String get forChosenPackage => 'Para elegir un paquete concreto';

  @override
  String get forSettling => 'Para compensar lo que ya se ha sacado';

  @override
  String get entryWithoutProduct =>
      'A este movimiento le falta el producto. Descártelo y regístrelo de nuevo.';

  @override
  String get productMissing => 'Este producto no existe en el servidor.';

  @override
  String get productRemovedStore =>
      'Este producto se ha eliminado. Un administrador puede recuperarlo en «Opciones → Productos», en el menú «Productos eliminados». Después se podrá añadir.';

  @override
  String get noPicture => 'Sin imagen.';

  @override
  String get noConnection => 'Sin conexión.';

  @override
  String get notAPicture => 'La respuesta no es una imagen.';

  @override
  String get forThis => 'Para esto';

  @override
  String get forReducing => 'Para reducir las existencias';

  @override
  String imageTypeNotAllowed({required Object app}) {
    return '$app solo admite JPEG, PNG y WebP.';
  }

  @override
  String get photoTooLarge => 'La foto supera los 10 MB.';

  @override
  String serverTooOld({
    required Object app,
    required Object version,
    required Object what,
  }) {
    return '$what, el servidor necesita $app $version o posterior.';
  }

  @override
  String get expiry => 'Caducidad';

  @override
  String get history => 'Historial';

  @override
  String get undoTakeOut => '¿Deshacer lo que se ha sacado?';

  @override
  String get putBack => 'Devolver';

  @override
  String unclearBooking({required Object message}) {
    return '$message No se puede saber si ha llegado. Un segundo intento no cuenta doble.';
  }

  @override
  String get noEntries => 'Todavía no hay movimientos.';

  @override
  String get noMatch => 'Sin resultados.';

  @override
  String lastEntries({required Object n}) {
    return 'Solo se muestran los últimos $n movimientos.';
  }

  @override
  String get undo => 'Deshacer';

  @override
  String get stored => 'Añadido';

  @override
  String get used => 'Usado';

  @override
  String get corrected => 'Corregido';

  @override
  String get merged => 'Unido';

  @override
  String mergedWith({required Object product}) {
    return 'Unido con «$product»';
  }

  @override
  String get openedReason => 'abierto';

  @override
  String get takeOutUndone => 'Se ha deshecho la salida';

  @override
  String get missingWrittenOff => 'cantidad que falta saldada al añadir';

  @override
  String get takenBeforeStoring => 'ya sacado antes de añadir';

  @override
  String get settledWithNew =>
      'cantidad que falta compensada con el paquete nuevo';

  @override
  String settledToo({required Object reason}) {
    return '$reason, cantidad que falta compensada';
  }

  @override
  String get takenBeforeMerging => 'ya sacado antes de unir';

  @override
  String get settledByMerging => 'cantidad que falta compensada al unir';

  @override
  String get takenAfterwards => 'ya sacado después';

  @override
  String get settledWithPutBack =>
      'cantidad que falta compensada con el paquete devuelto';

  @override
  String bookedBy({
    required Object time,
    required Object what,
    required Object who,
  }) {
    return '$what por $who, $time';
  }

  @override
  String bestBeforeOn({required Object date}) {
    return 'Caducidad $date';
  }

  @override
  String reasonIs({required Object reason}) {
    return 'Motivo: $reason';
  }

  @override
  String get undone => 'Deshecho';

  @override
  String get today => 'Hoy';

  @override
  String get yesterday => 'Ayer';

  @override
  String get promptCopied => 'Copiado. Péguelo ahora en la IA que prefiera.';

  @override
  String get maintenance => 'Mantenimiento';

  @override
  String get foodTotal => 'Todos los alimentos';

  @override
  String get urgentDays => 'Urgentes (hasta 3 días)';

  @override
  String get soonDays => 'Pronto (de 4 a 7 días)';

  @override
  String get shoppingList => 'Lista de la compra';

  @override
  String tasksSoon({required Object n}) {
    return '$n en los próximos 7 días';
  }

  @override
  String get storageLocations => 'Lugares';

  @override
  String get notLoaded => 'No cargado';

  @override
  String get recipeIdeas => 'Ideas de recetas';

  @override
  String get copyStockForAi => 'Copiar las existencias para la IA';

  @override
  String usedOne({required Object amount, required Object title}) {
    return '$amount $title: usado';
  }

  @override
  String savedForLater({required Object message}) {
    return '$message. Guardado, se enviará más tarde.';
  }

  @override
  String get filterAndSort => 'Filtrar y ordenar';

  @override
  String get noLocation => 'Sin lugar';

  @override
  String locations({required Object n}) {
    return '$n lugares';
  }

  @override
  String filterExpiry({required Object rule}) {
    return 'Caducidad: $rule';
  }

  @override
  String filterStored({required Object rule}) {
    return 'Añadido: $rule';
  }

  @override
  String get removeFilter => 'Quitar el filtro';

  @override
  String get nothingStored => 'Todavía no hay existencias.';

  @override
  String get useOne => 'Usar 1';

  @override
  String storedOn({required Object date}) {
    return 'añadido el $date';
  }

  @override
  String get stillWaiting => 'aún pendiente';

  @override
  String get search => 'Buscar';

  @override
  String get chooseProduct => 'Elegir producto';

  @override
  String get newLocation => 'Lugar nuevo';

  @override
  String get locationCreated => 'Lugar creado';

  @override
  String get renameLocation => 'Cambiar el nombre del lugar';

  @override
  String get locationRenamed => 'Nombre del lugar cambiado';

  @override
  String removeLocationQuestion({required Object name}) {
    return '¿Eliminar el lugar «$name»?';
  }

  @override
  String get removeLocationHint => 'Los productos guardados allí se conservan.';

  @override
  String get remove => 'Eliminar';

  @override
  String get locationRemoved => 'Lugar eliminado';

  @override
  String get add => 'Añadir';

  @override
  String get noLocations => 'Todavía no hay lugares.';

  @override
  String renameItem({required Object name}) {
    return 'Cambiar el nombre de $name';
  }

  @override
  String removeItem({required Object name}) {
    return 'Eliminar $name';
  }

  @override
  String unexpectedError({required Object error}) {
    return 'Error inesperado: $error';
  }

  @override
  String get logInAnyway => 'Iniciar sesión igualmente';

  @override
  String get changeAddress => 'Cambiar la dirección';

  @override
  String get unknownUser => 'desconocido';

  @override
  String get offlineOnlyOldAddress =>
      'No ha iniciado sesión en esta dirección. Sin conexión solo puede continuar con la anterior.';

  @override
  String version({required Object version}) {
    return 'Versión $version';
  }

  @override
  String get stillLoggedIn =>
      'Su sesión sigue abierta. En cuanto el servidor esté accesible, podrá continuar aquí. Añadir y sacar también funcionan sin conexión.';

  @override
  String get reconnect => 'Volver a conectar';

  @override
  String get continueOffline => 'Continuar sin conexión';

  @override
  String get logInAsOther => 'Iniciar sesión con otro usuario';

  @override
  String get username => 'Nombre de usuario';

  @override
  String get enterUsername => 'Introduzca un nombre de usuario';

  @override
  String get password => 'Contraseña';

  @override
  String get hidePassword => 'Ocultar la contraseña';

  @override
  String get showPassword => 'Mostrar la contraseña';

  @override
  String get enterPassword => 'Introduzca una contraseña';

  @override
  String get logIn => 'Iniciar sesión';

  @override
  String get enterName => 'Introduzca un nombre';

  @override
  String upTo({required Object max, required Object min}) {
    return 'De $min a $max';
  }

  @override
  String get chooseDate => 'Elija una fecha';

  @override
  String get nextDueDate => 'Próxima fecha';

  @override
  String get lastDoneOn => 'Hecho por última vez el';

  @override
  String removedMeanwhile({required Object name}) {
    return '«$name» se ha eliminado mientras tanto.';
  }

  @override
  String created({required Object name}) {
    return '«$name» creado.';
  }

  @override
  String savedItem({required Object name}) {
    return '«$name» guardado.';
  }

  @override
  String unclearSave({required Object message}) {
    return '$message\nNo se puede saber si ha llegado. Puede guardar de nuevo.';
  }

  @override
  String get newTask => 'Tarea nueva';

  @override
  String get editTask => 'Editar tarea';

  @override
  String get name => 'Nombre';

  @override
  String get taskExample => 'p. ej. cambiar el filtro de agua';

  @override
  String get noteOptional => 'Nota (opcional)';

  @override
  String get repeat => 'Repetir';

  @override
  String get repeatHint => 'Después de «Hecho», la próxima fecha se pone sola.';

  @override
  String get onceHint => 'Tarea única, después de «Hecho» queda terminada.';

  @override
  String get lastDoneHint => 'Opcional, solo sirve para calcular la fecha';

  @override
  String get removeDate => 'Quitar la fecha';

  @override
  String get noDueDate => 'Ninguna, la tarea está hecha';

  @override
  String get pleaseChoose => 'Elija una opción';

  @override
  String get calculateDueDate => 'Calcular la fecha según el intervalo';

  @override
  String get create => 'Crear';

  @override
  String get save => 'Guardar';

  @override
  String get every => 'Cada';

  @override
  String get done => 'Hecho';

  @override
  String get due => 'Pendiente';

  @override
  String get dueSoon => 'Próximamente';

  @override
  String get dueLater => 'Más adelante';

  @override
  String get noTasks => 'Todavía no hay tareas.';

  @override
  String tasksHint({required Object app}) {
    return 'Aquí aparece lo que hay que hacer con regularidad, por ejemplo «cambiar el filtro de agua, cada 4 semanas». Después de «Hecho», $app calcula la próxima fecha.';
  }

  @override
  String get tasksAdminsOnly => 'Solo los administradores pueden crearlas.';

  @override
  String get neverDone => 'nunca';

  @override
  String get whenDone => '¿Cuándo se hizo?';

  @override
  String takeBackQuestion({required Object date}) {
    return '¿Deshacer la entrada del $date?';
  }

  @override
  String get takeBackHint =>
      'Después vuelve a valer la fecha prevista anterior. Si desde entonces se ha cambiado a mano, se queda como está.';

  @override
  String get takeBack => 'Deshacer la entrada';

  @override
  String removeTaskQuestion({required Object name}) {
    return '¿Eliminar la tarea «$name»?';
  }

  @override
  String get removeTaskHint =>
      'Ya no aparecerá en «Mantenimiento». Su historial se conserva en el servidor.';

  @override
  String removed({required Object name}) {
    return '«$name» eliminado.';
  }

  @override
  String isBack({required Object name}) {
    return '«$name» vuelve a estar disponible.';
  }

  @override
  String stillRemoved({required Object message, required Object name}) {
    return '«$name» sigue eliminado. $message';
  }

  @override
  String get task => 'Tarea';

  @override
  String get taskGone => 'Esta tarea ya no existe.';

  @override
  String get doneState => 'hecho';

  @override
  String get note => 'Nota';

  @override
  String get once => 'una sola vez';

  @override
  String get lastDone => 'Última vez';

  @override
  String get doneOtherDay => 'Hecho otro día';

  @override
  String get edit => 'Editar';

  @override
  String get entries => 'Historial';

  @override
  String get notOffline => 'No disponible sin conexión.';

  @override
  String get noEntry => 'Todavía no hay entradas.';

  @override
  String lastTaskEntries({required Object n}) {
    return 'Solo se muestran las últimas $n entradas.';
  }

  @override
  String recordedAt({required Object time}) {
    return 'Introducido: $time';
  }

  @override
  String dueSinceDays({required Object n}) {
    return 'pendiente desde hace $n días';
  }

  @override
  String get dueSinceYesterday => 'pendiente desde ayer';

  @override
  String get dueToday => 'pendiente para hoy';

  @override
  String get tomorrow => 'mañana';

  @override
  String inDays({required Object n}) {
    return 'dentro de $n días';
  }

  @override
  String get doneToday => 'Hecho hoy';

  @override
  String get tryOnlineAgain =>
      'Vuelva a intentarlo con conexión, no cuenta doble.';

  @override
  String get unclearTask =>
      'No se puede saber si ha llegado. Un segundo intento no cuenta doble.';

  @override
  String get merge => 'Unir';

  @override
  String mergeWhich({required Object product}) {
    return '¿Qué producto pertenece a «$product» y debe unirse a él?';
  }

  @override
  String get mergeAfterwards => 'Solo después se podrá unir.';

  @override
  String get unclearMerge =>
      'No se puede saber si ha funcionado. Un segundo intento no cuenta nada dos veces.';

  @override
  String get mergeQuestion => '¿Convertirlos en un solo producto?';

  @override
  String get cannotUndo => 'Esto no se puede deshacer.';

  @override
  String get stays => 'Se queda';

  @override
  String get goes => 'Desaparece';

  @override
  String differentUnits({
    required Object source,
    required Object sourceUnit,
    required Object target,
    required Object targetUnit,
  }) {
    return 'Atención, unidades diferentes: «$source» cuenta en $sourceUnit, «$target» en $targetUnit. Aun así, los números simplemente se suman.';
  }

  @override
  String get mergeRest =>
      'También se pasan el historial y los códigos de barras.';

  @override
  String get cancel => 'Cancelar';

  @override
  String get leaveIt => 'Cancelar';

  @override
  String mergeSize({required Object amount, required Object barcode}) {
    return 'Allí el código de barras $barcode figura con $amount por paquete. Si no es correcto, toque el número adecuado.';
  }

  @override
  String remembersForBarcode({required Object app}) {
    return '$app recuerda el número para este código de barras.';
  }

  @override
  String barcodeSizeAfter({required Object barcode, required Object size}) {
    return 'Código de barras $barcode: después $size';
  }

  @override
  String get change => 'Cambiar';

  @override
  String get mergeStockSame => 'Las existencias no cambian.';

  @override
  String get ocrLab => 'Laboratorio de OCR';

  @override
  String get holdDateInFrame => 'Coloque la fecha de caducidad en el recuadro';

  @override
  String get confirmedDate => 'Fecha confirmada';

  @override
  String get readText => 'Texto leído';

  @override
  String get discardEntryQuestion => '¿Descartar el movimiento?';

  @override
  String discardEntry({required Object entry}) {
    return '«$entry» ya no se enviará.';
  }

  @override
  String get discardTaken =>
      'En el servidor ya se ha sacado y entonces no se devolverá con la nueva fecha de caducidad.';

  @override
  String get discardMaybeSent =>
      'Si el servidor ya lo ha recibido, allí queda registrado.';

  @override
  String get keep => 'Conservar';

  @override
  String get discard => 'Descartar';

  @override
  String openedTitle({required Object title}) {
    return '$title: abierto';
  }

  @override
  String markedTitle({required Object title}) {
    return '$title: marcado';
  }

  @override
  String unmarkedTitle({required Object title}) {
    return '$title: de nuevo por comprar';
  }

  @override
  String get noDate => 'sin fecha de caducidad';

  @override
  String bestBefore({required Object date}) {
    return 'caducidad $date';
  }

  @override
  String alreadyTaken({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n de ellas ya sacadas',
      one: '$n de ellas ya sacada',
    );
    return '$_temp0';
  }

  @override
  String get withOwnPhoto => 'con foto propia';

  @override
  String get withPublicPicture => 'con imagen de Open Food Facts';

  @override
  String bookedAt({required Object time}) {
    return 'registrado: $time';
  }

  @override
  String get waitingEntries => 'Movimientos pendientes';

  @override
  String get allSent => 'Todo enviado, no queda nada pendiente.';

  @override
  String waitingForAddress({required Object server}) {
    return 'Pendiente de la dirección $server. Solo se enviará cuando vuelva a estar configurada.';
  }

  @override
  String get sending => 'Sincronizando…';

  @override
  String get sendNow => 'Enviar ahora';

  @override
  String refused({required Object error}) {
    return 'Rechazado: $error';
  }

  @override
  String willRetry({required Object error}) {
    return 'Se volverá a intentar: $error';
  }

  @override
  String get waitsForRefused => 'Espera al movimiento rechazado anterior';

  @override
  String get takenNotPutBack => 'Sacado, aún no devuelto';

  @override
  String get sendAgain => 'Enviar de nuevo';

  @override
  String get products => 'Productos';

  @override
  String get removedProducts => 'Productos eliminados';

  @override
  String get noProducts => 'Todavía no hay productos.';

  @override
  String tooMuchListed({required Object amount}) {
    return 'En «Existencias» figuran $amount de más. Corríjalo.';
  }

  @override
  String locationsNotLoaded({required Object message}) {
    return 'Lugares no cargados: $message';
  }

  @override
  String get stockWrongUntilThen =>
      'Hasta entonces, las existencias que se muestran aquí no son correctas.';

  @override
  String correctedChanged({required Object amount}) {
    return 'Existencias corregidas. Mientras tanto se registró otro movimiento, ahora son $amount.';
  }

  @override
  String correctedPackages({required Object amount}) {
    return 'Se han quitado los paquetes que faltan. Quedan $amount.';
  }

  @override
  String correctedTo({required Object amount, required Object before}) {
    return 'Existencias corregidas: de $before a $amount.';
  }

  @override
  String stockNotUpdated({required Object error}) {
    return 'Existencias no actualizadas: $error';
  }

  @override
  String removeQuestion({required Object name}) {
    return '¿Eliminar «$name»?';
  }

  @override
  String removeStillStored({required Object amount, required num n}) {
    return 'Atención, todavía en existencias: $amount. Esta cantidad sigue en «Existencias» hasta que se use.';
  }

  @override
  String get removeProductHint =>
      'El producto desaparece de la lista de productos. Lo encontrará en el menú de arriba a la derecha de esa lista, en «Productos eliminados», y allí podrá recuperarlo.';

  @override
  String get productsAdminsOnly =>
      'Solo los administradores pueden cambiar productos.';

  @override
  String get barcodeUnknownThere =>
      'Open Food Facts no conoce este código de barras.';

  @override
  String get brand => 'Marca';

  @override
  String get category => 'Categoría';

  @override
  String get piecesPerPackage => 'Unidades por paquete';

  @override
  String get dataUpToDate => 'Los datos ya coinciden con Open Food Facts.';

  @override
  String get acceptedNotSaved =>
      'Aceptado. Toque también «Guardar» para conservar los cambios.';

  @override
  String get packageSizeHint =>
      'Esta cantidad se propone al añadir, p. ej. 10 para los huevos.';

  @override
  String get editProduct => 'Editar producto';

  @override
  String get removeProduct => 'Eliminar producto';

  @override
  String currentStock({required Object stock}) {
    return 'Actualmente $stock';
  }

  @override
  String get correct => 'Corregir';

  @override
  String get nameHint => 'Sin la marca. Se muestra siempre delante del nombre.';

  @override
  String get barcode => 'Código de barras';

  @override
  String get updateData => 'Actualizar los datos';

  @override
  String get saveBarcodeFirst =>
      'El código de barras ha cambiado. Primero guarde y después actualice.';

  @override
  String get usualLocation => 'Lugar habitual';

  @override
  String get usualLocationHint => 'Se propone al añadir';

  @override
  String get none => 'Ninguno';

  @override
  String get mainBarcode => 'Código de barras principal';

  @override
  String get minimumStock => 'Existencias mínimas';

  @override
  String get minimumOff =>
      'Desactivado: el producto nunca pasa a la lista de la compra.';

  @override
  String minimumOn({required Object n}) {
    return 'Si hay menos de $n, pasa a la lista de la compra.';
  }

  @override
  String get idealStock => 'Existencias ideales';

  @override
  String idealHint({required Object n}) {
    return 'Se compra hasta que vuelva a haber $n.';
  }

  @override
  String get publicData => 'Datos de Open Food Facts';

  @override
  String get beforeEmpty => 'Hasta ahora vacío';

  @override
  String before({required Object old}) {
    return 'Hasta ahora: $old';
  }

  @override
  String get accept => 'Aceptar';

  @override
  String get barcodeTooShort => 'El código de barras es demasiado corto.';

  @override
  String get addBarcode => 'Añadir código de barras';

  @override
  String get holdBarcode => 'Enfoque el código de barras';

  @override
  String get orByHand => 'O introdúzcalo a mano';

  @override
  String severalWhich({required Object n}) {
    return '$n códigos de barras en la imagen. ¿Cuál es el correcto?';
  }

  @override
  String get scanAgain => 'Escanear de nuevo';

  @override
  String get recipeSuggestions => 'Sugerencias de recetas';

  @override
  String get recipeNeedsHint =>
      'Lo que elija aquí aparece en el texto que copia en «Inicio», en «Ideas de recetas».';

  @override
  String get diet => 'Alimentación';

  @override
  String get allergies => 'Alergias, no usar';

  @override
  String get anythingElse => '¿Falta algo?';

  @override
  String get addYourself => 'Añadir a mano';

  @override
  String get otherNeedsExample => 'p. ej. sin cilantro, poco azúcar';

  @override
  String get aiWarning =>
      'Una IA puede equivocarse. En caso de alergia, compruebe siempre la lista de ingredientes en el envase.';

  @override
  String isBackShort({required Object name}) {
    return '$name vuelve a estar disponible';
  }

  @override
  String get noRemovedProducts => 'No hay productos eliminados.';

  @override
  String get restore => 'Recuperar';

  @override
  String sentMeanwhile({required Object what}) {
    return '$what. Enviado mientras tanto.';
  }

  @override
  String get allWaitingSent =>
      'Se han enviado todos los movimientos pendientes.';

  @override
  String confirmedStock({required Object n, required Object what}) {
    return '$what, existencias actuales: $n';
  }

  @override
  String get unknownProduct => 'Producto desconocido';

  @override
  String get nameNotAvailable => 'Nombre no disponible';

  @override
  String get eanTooShort => 'El EAN es demasiado corto.';

  @override
  String get linkToProduct => 'Pertenece a un producto existente';

  @override
  String get cameraNoImage =>
      'La cámara no ha entregado ninguna imagen. Vuelva a intentarlo.';

  @override
  String photoNotRead({required Object error}) {
    return 'No se ha podido analizar la foto: $error';
  }

  @override
  String photoFailed({required Object error}) {
    return 'La foto no ha salido bien: $error';
  }

  @override
  String get bestBeforeDate => 'Fecha de caducidad';

  @override
  String get missingRestore => 'recuperar el producto';

  @override
  String get missingName => 'nombre del producto';

  @override
  String get missingDate => 'fecha de caducidad';

  @override
  String get missingSize => 'unidades por paquete';

  @override
  String get missingLocations => 'lugares del servidor';

  @override
  String get missingLocation => 'lugar';

  @override
  String inputKept({required Object message}) {
    return '$message Los datos introducidos siguen ahí.';
  }

  @override
  String get locationGone =>
      'El lugar elegido ya no existe. Compruébelo y vuelva a añadir.';

  @override
  String storedDone({required Object n, required Object title}) {
    return '$n × $title: añadido';
  }

  @override
  String takenOutDone({required Object n, required Object title}) {
    return '$n × $title: sacado';
  }

  @override
  String openedDone({required Object date, required Object title}) {
    return '$title: abierto, se conserva hasta el $date';
  }

  @override
  String get toStart => 'Ir al inicio';

  @override
  String get startOver => 'Reiniciar';

  @override
  String get store => 'Añadir';

  @override
  String get takeOut => 'Sacar';

  @override
  String removedFromList({required Object name}) {
    return '«$name» se ha eliminado de la lista de productos.';
  }

  @override
  String get removedCannotStore =>
      'Solo se podrá añadir cuando un administrador lo recupere.';

  @override
  String get removedCanTakeOut => 'Puede sacar lo que queda.';

  @override
  String severalBarcodes({required Object n}) {
    return '$n códigos de barras en la imagen';
  }

  @override
  String get whichItem => '¿Qué artículo es?';

  @override
  String get searchingName => 'Buscando el nombre…';

  @override
  String get holdDate =>
      'Coloque la fecha de caducidad en el centro del recuadro';

  @override
  String get dateNearEdge => 'Acerque la fecha al centro';

  @override
  String get dateSideways => 'Gire el paquete o el teléfono';

  @override
  String get dateHoldStill => 'No se mueva';

  @override
  String get noDateYet =>
      'Todavía no se ha reconocido ninguna fecha. Encienda la luz, cambie la distancia o elija la fecha a mano.';

  @override
  String get takeDatePhoto => 'Leer de la foto';

  @override
  String get byHand => 'A mano';

  @override
  String get phoneCamera => 'Cámara del teléfono';

  @override
  String get withoutDate => 'Sin fecha de caducidad';

  @override
  String get foundDate => 'Fecha reconocida';

  @override
  String get monthOnly =>
      'Solo se han leído el mes y el año, por eso vale el último día. ¿El paquete indica también un día? Entonces repita la foto.';

  @override
  String yearAdded({required Object year}) {
    return 'No se ha leído ningún año, por eso se ha añadido $year. ¿El paquete indica un año? Entonces repita la foto.';
  }

  @override
  String get maybeMade =>
      '¿Es quizá la fecha de fabricación? Entonces fotografíe la fecha de caducidad.';

  @override
  String get noDateFound => 'No se ha reconocido ninguna fecha.';

  @override
  String get retake => 'Repetir la foto';

  @override
  String get eanByHand => 'Introducir el EAN a mano';

  @override
  String get searchEan => 'Buscar el EAN';

  @override
  String get searchAgain => 'Buscar de nuevo el producto';

  @override
  String get product => 'Producto';

  @override
  String get productSuggested =>
      'Nuevo. Propuesta de Open Food Facts, compruébela';

  @override
  String get productNew => 'Producto nuevo, introduzca un nombre';

  @override
  String get productOffline =>
      'Introduzca la marca y el nombre. Si el servidor ya conoce el código de barras, vale el producto existente.';

  @override
  String get productOfflineCheck =>
      'Compruébelo. Si el servidor ya conoce el código de barras, vale el producto existente.';

  @override
  String get publicSearching =>
      'Sin conexión con el servidor. La aplicación busca en Open Food Facts…';

  @override
  String get publicFound =>
      'Sin conexión con el servidor. La propuesta viene directamente de Open Food Facts.';

  @override
  String get publicUnknown =>
      'Sin conexión con el servidor. Open Food Facts no conoce este código de barras.';

  @override
  String get publicUnreachable =>
      'No se puede acceder ni al servidor ni a Open Food Facts. Compruebe el wifi, la VPN o los datos móviles.';

  @override
  String get retakeDate => 'Leer de nuevo la fecha de caducidad';

  @override
  String get storageLocation => 'Lugar';

  @override
  String get noneAvailable => 'Ninguno disponible';

  @override
  String get reloadLocations => 'Volver a cargar los lugares';

  @override
  String get addLocation => 'Añadir lugar';

  @override
  String get productPicture => 'Imagen del producto';

  @override
  String get ownPhoto => 'Foto propia';

  @override
  String get publicPicture => 'Imagen de Open Food Facts';

  @override
  String get takePhoto => 'Hacer una foto';

  @override
  String get noPictureChoice => 'Sin imagen';

  @override
  String get offlineTakeOutOnly =>
      'Sin conexión solo se pueden sacar artículos que el teléfono ya conoce.';

  @override
  String get notInStock => 'Actualmente no hay existencias de este producto.';

  @override
  String get nextProduct => 'Siguiente producto';

  @override
  String get takeFirst => 'Sacar primero';

  @override
  String get takeFromThis => 'Sacar de este paquete';

  @override
  String get chooseOtherPackage => 'Elegir otro paquete';

  @override
  String get packageLess => '− paquete';

  @override
  String get packageMore => '+ paquete';

  @override
  String piecesPerPackageIs({required Object n}) {
    return 'Unidades por paquete: $n';
  }

  @override
  String rememberedSize({required Object size}) {
    return 'Recordado hasta ahora: $size.';
  }

  @override
  String sizeInName({required Object amount}) {
    return 'El nombre indica $amount. ¿Es el contenido de un paquete?';
  }

  @override
  String acceptNumber({required Object n}) {
    return 'Aceptar $n';
  }

  @override
  String get quantity => 'Cantidad';

  @override
  String stillMissing({required Object what}) {
    return 'Todavía falta: $what';
  }

  @override
  String storePieces({required Object amount}) {
    return 'Añadir $amount';
  }

  @override
  String get opened => 'Abierto';

  @override
  String get addressSaved => 'Dirección guardada';

  @override
  String get loggedIn => 'Sesión iniciada';

  @override
  String loggedInAs({required Object name}) {
    return 'Sesión iniciada como $name';
  }

  @override
  String get userNotLoaded => 'Usuario no cargado';

  @override
  String get historyHint => 'Quién registró qué y cuándo';

  @override
  String get users => 'Usuarios';

  @override
  String get usersHint => 'Crear, bloquear, contraseña y derechos';

  @override
  String get settings => 'Ajustes';

  @override
  String get productsHint =>
      'Todo lo que se ha escaneado alguna vez, también sin existencias';

  @override
  String get recipeNeedsEmpty => 'Indicar alimentación y alergias';

  @override
  String get maintenanceTasks => 'Tareas de mantenimiento';

  @override
  String get maintenanceHint =>
      'Por ejemplo, cambiar filtros. Lo pendiente aparece en «Inicio».';

  @override
  String get server => 'Servidor';

  @override
  String get saveAddress => 'Guardar la dirección';

  @override
  String get appearance => 'Aspecto';

  @override
  String get themeSystem => 'Sistema';

  @override
  String get themeLight => 'Claro';

  @override
  String get themeDark => 'Oscuro';

  @override
  String get showOcr => 'Mostrar el texto OCR sin procesar';

  @override
  String get showOcrHint =>
      'Muestra lo que se lee al escanear la fecha de caducidad.';

  @override
  String get ocrLabHint =>
      'Probar la lectura de fechas de caducidad sin registrar nada.';

  @override
  String get logOutHint => 'Volverá a la página de inicio de sesión.';

  @override
  String get logOutQuestion => '¿Cerrar sesión?';

  @override
  String get logOut => 'Cerrar sesión';

  @override
  String get shoppingEmpty =>
      'No hay nada que comprar. Los productos aparecen aquí en cuanto bajan de sus existencias mínimas. Las existencias mínimas se ajustan en «Opciones → Productos».';

  @override
  String get roleAdmin => 'Administrador';

  @override
  String get roleUser => 'Usuario';

  @override
  String userCanLogIn({required Object name}) {
    return '$name ya puede iniciar sesión';
  }

  @override
  String get thisIsYou =>
      'Es usted. Solo otro administrador puede bloquearle o cambiar sus derechos.';

  @override
  String get newPassword => 'Contraseña nueva';

  @override
  String get newPasswordLogsOut => 'Cierra la sesión en todos los dispositivos';

  @override
  String get newPasswordNextLogin =>
      'Vale a partir del próximo inicio de sesión';

  @override
  String get revokeAdmin => 'Quitar derechos de administrador';

  @override
  String get revokeAdminHint => 'Puede seguir añadiendo y usando productos';

  @override
  String get makeAdmin => 'Hacer administrador';

  @override
  String get makeAdminHint => 'Podrá gestionar también usuarios y productos';

  @override
  String get block => 'Bloquear';

  @override
  String get blockHint => 'Pierde el acceso de inmediato';

  @override
  String get unblock => 'Desbloquear';

  @override
  String get unblockHint => 'Podrá volver a iniciar sesión';

  @override
  String get ownPasswordSaved =>
      'Contraseña nueva guardada. Vuelva a iniciar sesión con ella.';

  @override
  String passwordSaved({required Object name}) {
    return 'Contraseña nueva guardada para $name';
  }

  @override
  String makeAdminQuestion({required Object name}) {
    return '¿Hacer administrador a $name?';
  }

  @override
  String get makeAdminWarning =>
      'Los administradores pueden hacerlo todo, también bloquear a otros usuarios y cambiar su contraseña.';

  @override
  String get giveRights => 'Dar derechos';

  @override
  String blockQuestion({required Object name}) {
    return '¿Bloquear a $name?';
  }

  @override
  String get blockWarning =>
      'La sesión se cierra en todos los dispositivos. Lo registrado se conserva y se puede desbloquear en cualquier momento.';

  @override
  String get newUser => 'Usuario nuevo';

  @override
  String userYou({required Object name}) {
    return '$name (usted)';
  }

  @override
  String get saveAnyway => 'Guardar igualmente';

  @override
  String unclearPassword({required Object message}) {
    return '$message\nNo se puede saber si la contraseña nueva ya es válida.';
  }

  @override
  String newPasswordFor({required Object name}) {
    return 'Contraseña nueva para $name';
  }

  @override
  String get ownPasswordHint =>
      'Después tendrá que volver a iniciar sesión con la contraseña nueva, también en este teléfono. Los movimientos pendientes se conservan.';

  @override
  String passwordHint({required Object name}) {
    return 'Después, $name tendrá que volver a iniciar sesión en todos los dispositivos.';
  }

  @override
  String get usernameRules =>
      'Al menos 3 caracteres: letras sin acentos ni ñ, cifras, punto, _ y -';

  @override
  String atLeast({required Object n}) {
    return 'Al menos $n caracteres';
  }

  @override
  String atLeastSoFar({required Object count, required Object n}) {
    return 'Al menos $n caracteres, $count hasta ahora';
  }

  @override
  String atMost({required Object n}) {
    return 'Como máximo $n caracteres';
  }

  @override
  String get adminHint => 'También puede gestionar usuarios y productos';

  @override
  String barcodeAt({required Object barcode, required Object position}) {
    return 'Código de barras $position, $barcode';
  }

  @override
  String get cameraDenied =>
      'Sin permiso para la cámara solo se puede introducir a mano.';

  @override
  String get openSettings => 'Abrir los ajustes';

  @override
  String get restartCamera => 'Reiniciar la cámara';

  @override
  String get tapBarcode => 'Toque un código de barras o colóquelo en el centro';

  @override
  String get tapOrHold => 'Espere un momento o toque otro';

  @override
  String get zoom => 'Zoom';

  @override
  String get lightOff => 'Apagar la luz';

  @override
  String get lightOn => 'Encender la luz';

  @override
  String get stockReloaded =>
      'Las existencias se han vuelto a cargar. Revise de nuevo los datos.';

  @override
  String get unclearCorrection =>
      'No se puede saber si la corrección ha llegado. «Reintentar» no la cuenta dos veces.';

  @override
  String stockChange({
    required Object after,
    required Object before,
    required Object n,
  }) {
    return 'De $before a $after, es decir, $n';
  }

  @override
  String get correctStock => 'Corregir existencias';

  @override
  String howMuchReally({required Object name}) {
    return '¿Cuánto $name hay en realidad?';
  }

  @override
  String sameButListed({required Object app, required Object listed}) {
    return 'Es la cantidad que ya figura en $app, pero en «Existencias» todavía figuran $listed.';
  }

  @override
  String sameStock({required Object app}) {
    return 'Es la cantidad que ya figura en $app.';
  }

  @override
  String get reason => 'Motivo';

  @override
  String get tryAgain => 'Reintentar';

  @override
  String get whichMissingOne => '¿Cuál falta?';

  @override
  String whichMissing({required Object n}) {
    return '¿Cuáles faltan ($n)?';
  }

  @override
  String chosenOf({required Object all, required Object n}) {
    return 'Seleccionado: $n de $all';
  }

  @override
  String get discardChanges => '¿Descartar los cambios?';

  @override
  String get keepEditing => 'Seguir editando';

  @override
  String get notProtected => 'La conexión no está protegida';

  @override
  String notProtectedText({required Object address}) {
    return '$address no está en su red doméstica. El nombre de usuario y la contraseña pasan por Internet sin cifrar y otras personas podrían leerlos.\n\nSi el servidor admite https, introduzca la dirección con «https://» al principio.';
  }

  @override
  String get whichPackage => '¿De qué paquete?';

  @override
  String get firstToExpire => 'El que caduca primero';

  @override
  String get standard => 'Predeterminado';

  @override
  String get waitingForServer => 'pendiente del servidor';

  @override
  String remembersForProduct({required Object app}) {
    return '$app recuerda el número para este producto.';
  }

  @override
  String get howManyInPackage => '¿Cuántas unidades hay en un paquete?';

  @override
  String get otherNumber => 'Otro número';

  @override
  String get ok => 'OK';

  @override
  String get alreadyTakenQuestion => '¿Ya se ha sacado algo?';

  @override
  String get yesNothingLeft => 'Sí, no queda nada';

  @override
  String get productOpened => 'Producto abierto';

  @override
  String get howLongOpened =>
      '¿Cuántos días se conserva el producto después de abrirlo?';

  @override
  String get cannotKeepLonger => 'Abrir un producto no alarga su conservación.';

  @override
  String newDate({required Object date}) {
    return 'Nueva fecha de caducidad: $date';
  }

  @override
  String get less => 'Menos';

  @override
  String get enterNumber => 'Introducir un número';

  @override
  String get more => 'Más';

  @override
  String sizeFromPublic({required Object amount}) {
    return '$amount, según Open Food Facts';
  }

  @override
  String get otherSize => 'Otro';

  @override
  String sizeSuggested({required Object n}) {
    return 'Según Open Food Facts: $n. Toque el número correcto.';
  }

  @override
  String barcodeAlreadyHere({required Object barcode}) {
    return 'Este producto ya tiene el código de barras $barcode.';
  }

  @override
  String addBarcodeHint({required Object barcode}) {
    return 'El código de barras $barcode pertenecerá entonces a este producto.';
  }

  @override
  String barcodeAdded({required Object barcode, required Object size}) {
    return 'Código de barras $barcode añadido, $size.';
  }

  @override
  String sameProduct({required Object message}) {
    return '$message. ¿Es el mismo producto?';
  }

  @override
  String mergedHere({required Object amount, required Object product}) {
    return '«$product» ahora forma parte de este producto. Existencias: $amount.';
  }

  @override
  String remembersForOneBarcode({
    required Object app,
    required Object barcode,
  }) {
    return '$app recuerda el número para el código de barras $barcode.';
  }

  @override
  String get removeBarcodeQuestion => '¿Eliminar el código de barras?';

  @override
  String removeBarcodeHint({required Object barcode}) {
    return 'La próxima vez que se escanee, $barcode volverá a ser desconocido. Las existencias no cambian.';
  }

  @override
  String barcodeRemoved({required Object barcode}) {
    return 'Código de barras $barcode eliminado.';
  }

  @override
  String get noBarcodeYet => 'Todavía ninguno';

  @override
  String get barcodes => 'Códigos de barras';

  @override
  String get furtherBarcodes => 'Adicionales';

  @override
  String get noBarcode => 'Este producto no tiene código de barras.';

  @override
  String get mergeWithOther => 'Unir con otro producto';

  @override
  String changeBarcode({required Object barcode}) {
    return 'Cambiar el código de barras $barcode';
  }

  @override
  String get changeSize => 'Cambiar el tamaño del paquete';

  @override
  String cameraNotOpening({required Object error}) {
    return 'No se puede abrir la cámara: $error';
  }

  @override
  String photoNotReadable({required Object error}) {
    return 'No se puede leer la foto: $error';
  }

  @override
  String get searchingPicture => 'El servidor busca en Open Food Facts…';

  @override
  String get noPublicPicture =>
      'Open Food Facts no tiene ninguna imagen de este producto.';

  @override
  String get fetchingPicture =>
      'El servidor está descargando la imagen. Tarda hasta 20 segundos.';

  @override
  String get pictureAccepted => 'Imagen guardada.';

  @override
  String get takeThisPicture => '¿Usar esta imagen?';

  @override
  String get pictureReplaced => 'La imagen actual se perderá.';

  @override
  String get replace => 'Sustituir';

  @override
  String get cameraOpening => 'Abriendo la cámara…';

  @override
  String get photoUploading => 'Subiendo la foto…';

  @override
  String get photoSaved => 'Foto guardada.';

  @override
  String get removePictureQuestion => '¿Eliminar la imagen?';

  @override
  String get removePictureHint => 'La imagen se borrará del servidor.';

  @override
  String get pictureRemoving => 'Eliminando la imagen…';

  @override
  String get pictureRemoved => 'Imagen eliminada.';

  @override
  String get uploadAgain => 'Subir de nuevo la foto';

  @override
  String get removePicture => 'Eliminar la imagen';

  @override
  String get cropPicture => 'Recortar la imagen';

  @override
  String get crop => 'Recortar';

  @override
  String get cropHint =>
      'Arrastre las esquinas o los bordes hasta que solo se vea el producto.';

  @override
  String get wholePicture => 'Imagen completa';

  @override
  String get cropFailed => 'No se puede recortar la imagen.';

  @override
  String get fetchPicture => 'Obtener imagen de Open Food Facts';

  @override
  String get pictureLoading => 'Cargando la imagen…';

  @override
  String get pictureNotShown =>
      'Ahora mismo no se puede mostrar la imagen. Puede usarla igualmente, el servidor la descarga por su cuenta.';

  @override
  String get loadAgain => 'Cargar de nuevo';

  @override
  String address({required Object app}) {
    return 'Dirección de $app';
  }

  @override
  String get checking => 'Comprobando…';

  @override
  String get checkConnection => 'Comprobar la conexión';

  @override
  String get expiryDate => 'Fecha de caducidad';

  @override
  String get sortBy => 'Ordenar por';

  @override
  String get reset => 'Restablecer';

  @override
  String get choosePeriod => 'Elegir periodo';

  @override
  String notCurrent({required Object error}) {
    return 'No está actualizado: $error';
  }

  @override
  String expiredDays({required Object n}) {
    return 'caducado hace $n días';
  }

  @override
  String get expiredYesterday => 'caducó ayer';

  @override
  String get expiresToday => 'caduca hoy';

  @override
  String get openWaiting =>
      'Toque los movimientos pendientes en la página de inicio para resolverlo.';

  @override
  String refusedCount({required num n}) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n movimientos rechazados, revíselos',
      one: '$n movimiento rechazado, revíselo',
    );
    return '$_temp0';
  }

  @override
  String get tapToView => 'Toque para ver';

  @override
  String get sendingFailed =>
      'Se ha producido un error al enviar. Se volverá a intentar.';

  @override
  String offlineAsOf({required Object time}) {
    return 'Sin conexión. Datos: $time.';
  }

  @override
  String get discardPictures => '¿Descartar las imágenes?';

  @override
  String get discardPicturesHint =>
      'Las existencias se conservan, solo las imágenes ya no se enviarán.';

  @override
  String get continueWithoutPicture => 'Continuar sin imagen';

  @override
  String get sendPictureAgain => 'Enviar de nuevo la imagen';

  @override
  String picturesForAddress({required Object server}) {
    return 'Hay imágenes de productos pendientes de la dirección $server. Solo se enviarán cuando vuelva a estar configurada.';
  }

  @override
  String get discardPicturesButton => 'Descartar las imágenes';
}
