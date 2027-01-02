import 'dart:math';
import 'dart:typed_data';

import 'brand.dart';

/// Eine Buchung oder ein Haken auf der Einkaufsliste, den der Server noch nicht bestätigt hat.
///
/// Einlagern hat nur [addId], Auslagern nur [takeId]. „Geöffnet“ hat beide:
/// erst entnehmen, dann mit neuem MHD zurückbuchen. Diese IDs gehen als
/// `client_operation_id` an den Server und ändern sich nie, deshalb darf eine
/// Buchung beliebig oft gesendet werden.
class PendingBooking {
  /// Die Buchung gehört zu diesem Server und geht nie an einen anderen.
  final String server;
  final DateTime createdAt;
  final String? takeId, addId;

  /// null, solange das Produkt auf dem Server noch fehlt. Dann zählt [barcode].
  int? productId;

  /// Der gescannte. Ein Produkt kann mehrere haben, siehe [packageSize].
  final String? barcode;
  final String name;
  final String? brand, category;
  final int quantity;

  /// Beim Einlagern gewählt: so viele Stück sind in einer Packung. Der Server
  /// merkt es sich ab 1.0.7 bei [barcode], davor beim Produkt. null ändert nichts.
  int? packageSize;

  /// Aus genau dieser Packung entnehmen, sonst aus der zuerst ablaufenden.
  final int? inventoryId;
  final String? packageText; // für die Anzeige
  final DateTime? expirationDate;

  /// So viel vom Eingelagerten war vorher schon entnommen und steckt noch als
  /// Minus im Bestand. 0 heißt „nicht aus dieser Packung“, null „nicht gefragt“.
  final int? alreadyTaken;
  final int? locationId;
  final String? locationName; // für die Anzeige

  /// Bild zum neuen Produkt: entweder holt es der Server bei Open Food Facts,
  /// oder es ist ein eigenes Foto. [photo] nennt dessen Datei, [photoBytes] gibt
  /// es nur, bis die Buchung gespeichert ist. Siehe `ImageQueue`.
  final bool publicImage;
  final Uint8List? photoBytes;
  String? photo;

  /// Nur beim Haken auf der Einkaufsliste: der neue Stand, zum Beispiel `purchased`. Am
  /// Bestand ändert er nichts.
  final String? listStatus;

  /// Nur beim Haken: wann dieses Handy danach etwas gesendet hat, das schon vorher eingelagert war.
  DateTime? storedAt;

  /// Wer gebucht hat, null wenn die App ohne Verbindung gestartet wurde.
  String? user;

  /// Die Entnahme ist bestätigt, nur das Zurückbuchen fehlt noch.
  bool taken;

  /// Vom Server bestätigt, und der Bestand, den er dabei genannt hat. Beides
  /// wird nicht gespeichert, danach ist die Buchung erledigt.
  bool sent = false;
  int? stock;

  /// Vom Server abgelehnt. Wird erst nach „Erneut senden“ wieder geschickt.
  bool rejected;

  /// Grund, aus dem der letzte Versuch gescheitert ist.
  String? error;

  PendingBooking({
    required this.server,
    required this.createdAt,
    this.takeId,
    this.addId,
    this.productId,
    this.barcode,
    required this.name,
    this.brand,
    this.category,
    required this.quantity,
    this.packageSize,
    this.inventoryId,
    this.packageText,
    this.expirationDate,
    this.alreadyTaken,
    this.locationId,
    this.locationName,
    this.publicImage = false,
    this.photoBytes,
    this.photo,
    this.listStatus,
    this.storedAt,
    this.user,
    this.taken = false,
    this.rejected = false,
    this.error,
  }) : assert((takeId != null || addId != null) != (listStatus != null)),
       assert(inventoryId == null || takeId != null),
       assert(packageSize == null || addId != null),
       assert(alreadyTaken == null || addId != null && alreadyTaken <= quantity);

  /// Auf der Einkaufsliste abgehakt, oder den Haken zurückgenommen.
  PendingBooking.mark({
    required this.server,
    required this.createdAt,
    required int this.productId,
    required this.name,
    this.brand,
    required String this.listStatus,
  })  : takeId = null,
        addId = null,
        barcode = null,
        category = null,
        quantity = 0,
        inventoryId = null,
        packageText = null,
        expirationDate = null,
        alreadyTaken = null,
        locationId = null,
        locationName = null,
        publicImage = false,
        photoBytes = null,
        taken = false,
        rejected = false;

  bool get isMark => listStatus != null;
  bool get isOpening => takeId != null && addId != null;
  String get title => brandedName(name, brand);

  /// Der Bestand [stock] nach dieser Buchung. Gehört ein Minus nicht zum
  /// Eingelagerten, bucht der Server es vorher aus.
  int applyTo(int stock) =>
      (alreadyTaken == 0 ? max(0, stock) : stock) +
      (addId == null ? 0 : quantity) -
      (takeId == null || taken ? 0 : quantity);

  /// Produktnummer im angezeigten Bestand. Ein Produkt, das der Server noch
  /// nicht kennt, bekommt vorläufig seinen Barcode mit Minus davor.
  int get stockId => productId ?? -(int.tryParse(barcode ?? '') ?? 1);

  bool sameProduct(PendingBooking other) =>
      (productId != null && productId == other.productId) || (barcode != null && barcode == other.barcode);

  /// Ob sie zum Produkt [id] gehört, egal mit welchem seiner [barcodes] gebucht wurde.
  bool isFor(int? id, List<String> barcodes) => (id != null && productId == id) || barcodes.contains(barcode);

  factory PendingBooking.fromJson(Map<String, dynamic> json) => PendingBooking(
    server: json['server'] as String,
    createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    takeId: json['take_id'] as String?,
    addId: json['add_id'] as String?,
    productId: json['product_id'] as int?,
    barcode: json['barcode'] as String?,
    name: json['name'] as String,
    brand: json['brand'] as String?,
    category: json['category'] as String?,
    quantity: json['quantity'] as int,
    packageSize: json['package_size'] as int?,
    inventoryId: json['inventory_id'] as int?,
    packageText: json['package_text'] as String?,
    expirationDate: json['expiration_date'] == null ? null : DateTime.parse(json['expiration_date'] as String),
    alreadyTaken: json['already_taken'] as int?,
    locationId: json['location_id'] as int?,
    locationName: json['location_name'] as String?,
    publicImage: json['public_image'] as bool? ?? false,
    photo: json['photo'] as String?,
    listStatus: json['list_status'] as String?,
    storedAt: json['stored_at'] == null ? null : DateTime.parse(json['stored_at'] as String).toLocal(),
    user: json['user'] as String?,
    taken: json['taken'] as bool? ?? false,
    rejected: json['rejected'] as bool? ?? false,
    error: json['error'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'server': server,
    // In Weltzeit, damit sie auch nach einer Reise stimmt. Bis 0.6.0 stand hier die Ortszeit.
    'created_at': createdAt.toUtc().toIso8601String(),
    'take_id': takeId,
    'add_id': addId,
    'product_id': productId,
    'barcode': barcode,
    'name': name,
    'brand': brand,
    'category': category,
    'quantity': quantity,
    'package_size': packageSize,
    'inventory_id': inventoryId,
    'package_text': packageText,
    'expiration_date': expirationDate?.toIso8601String(),
    'already_taken': alreadyTaken,
    'location_id': locationId,
    'location_name': locationName,
    'public_image': publicImage,
    'photo': photo,
    'list_status': listStatus,
    'stored_at': storedAt?.toUtc().toIso8601String(),
    'user': user,
    'taken': taken,
    'rejected': rejected,
    'error': error,
  };
}
