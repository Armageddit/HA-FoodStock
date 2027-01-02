import 'product_barcode.dart';

/// Ein Text von Open Food Facts, so wie ihn auch das Backend annimmt. Dort kann jeder etwas
/// eintragen: Nach [max] Zeichen ist Schluss, und Zeilenumbrüche, Steuerzeichen und halbe Emojis
/// werden zu einem Leerzeichen. null, wenn es kein Text ist.
String? publicText(Object? value, {int max = 255}) => value is! String
    ? null
    : (value.length > max ? value.substring(0, max) : value)
        .replaceAll(RegExp(r'[\s\p{Cc}\p{Cs}]+', unicode: true), ' ')
        .trim();

class ScanResult {
  final bool found;
  final String? source; // "local" | "openfoodfacts" | null
  final ProductSuggestion? product;
  final ProductSuggestion? suggestion;

  /// Packungsgröße, die im Namen von [product] steht, solange dort keine eingetragen ist.
  final int? packageSizeHint;

  /// Stück in der Packung mit genau dem gescannten Barcode. null bei Servern bis
  /// 1.0.6 und solange das Produkt unbekannt ist.
  final int? packageSize;

  ScanResult({
    required this.found,
    this.source,
    this.product,
    this.suggestion,
    this.packageSizeHint,
    this.packageSize,
  });

  factory ScanResult.fromJson(Map<String, dynamic> json) => ScanResult(
    found: json['found'] as bool,
    source: json['source'] as String?,
    product: json['product'] != null
        ? ProductSuggestion.fromJson(json['product'] as Map<String, dynamic>)
        : null,
    suggestion: switch (json['suggestion']) {
      final Map<String, dynamic> found => ProductSuggestion.fromJson(
          {...found, for (final key in const ['name', 'manufacturer', 'category']) key: publicText(found[key])}),
      _ => null,
    },
    packageSizeHint: json['package_size_hint'] as int?,
    packageSize: json['package_size'] as int?,
  );

  Map<String, dynamic> toJson() => {
    'found': found,
    'source': source,
    'product': product?.toJson(),
    'suggestion': suggestion?.toJson(),
    'package_size_hint': packageSizeHint,
    'package_size': packageSize,
  };
}

class ProductSuggestion with HasBarcodes {
  final int? id;
  @override
  final String? barcode;
  final String? name;
  final String? manufacturer;
  final String? category;
  final String? remoteImageUrl;
  final String? imagePath, updatedAt;
  final int? defaultStorageLocationId;
  final int stock;

  /// Wie bei `Product`: so viel steht mehr unter „Bestand“, als [stock] sagt.
  final int? surplus;

  /// Wie bei `Product`: Stück in einer Packung. Bei einem Vorschlag von Open Food
  /// Facts nur das, was dort steht.
  @override
  final int? packageSize;

  @override
  final List<ProductBarcode>? extraBarcodes;

  /// false, wenn das Produkt aus der Produktliste entfernt wurde.
  final bool active;

  ProductSuggestion({
    this.id,
    this.barcode,
    this.name,
    this.manufacturer,
    this.category,
    this.remoteImageUrl,
    this.imagePath,
    this.updatedAt,
    this.defaultStorageLocationId,
    this.stock = 0,
    this.surplus,
    this.packageSize,
    this.extraBarcodes,
    this.active = true,
  });

  /// Wie bei `Product`: ändert sich mit dem Bild, null heißt keins.
  String? get imageVersion => imagePath == null ? null : updatedAt ?? '';

  factory ProductSuggestion.fromJson(Map<String, dynamic> json) => ProductSuggestion(
    id: json['id'] as int?,
    barcode: json['barcode'] as String?,
    name: json['name'] as String?,
    manufacturer: json['manufacturer'] as String?,
    category: json['category'] as String?,
    remoteImageUrl: json['remote_image_url'] as String?,
    imagePath: json['image_path'] as String?,
    updatedAt: json['updated_at'] as String?,
    defaultStorageLocationId: json['default_storage_location_id'] as int?,
    stock: json['stock'] as int? ?? 0,
    surplus: json['surplus'] as int?,
    packageSize: json['package_size'] as int?,
    extraBarcodes: (json['extra_barcodes'] as List<dynamic>?)
        ?.map((e) => ProductBarcode.fromJson(e as Map<String, dynamic>))
        .toList(),
    active: json['active'] as bool? ?? true,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'barcode': barcode,
    'name': name,
    'manufacturer': manufacturer,
    'category': category,
    'remote_image_url': remoteImageUrl,
    'image_path': imagePath,
    'updated_at': updatedAt,
    'default_storage_location_id': defaultStorageLocationId,
    'stock': stock,
    'surplus': surplus,
    'package_size': packageSize,
    'extra_barcodes': extraBarcodes?.map((e) => e.toJson()).toList(),
    'active': active,
  };
}
