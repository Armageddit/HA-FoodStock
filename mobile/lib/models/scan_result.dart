class ScanResult {
  final bool found;
  final String? source; // "local" | "openfoodfacts" | null
  final ProductSuggestion? product;
  final ProductSuggestion? suggestion;

  /// Packungsgröße, die im Namen von [product] steht, solange dort keine eingetragen ist.
  final int? packageSizeHint;

  ScanResult({
    required this.found,
    this.source,
    this.product,
    this.suggestion,
    this.packageSizeHint,
  });

  factory ScanResult.fromJson(Map<String, dynamic> json) => ScanResult(
    found: json['found'] as bool,
    source: json['source'] as String?,
    product: json['product'] != null
        ? ProductSuggestion.fromJson(json['product'] as Map<String, dynamic>)
        : null,
    suggestion: json['suggestion'] != null
        ? ProductSuggestion.fromJson(json['suggestion'] as Map<String, dynamic>)
        : null,
    packageSizeHint: json['package_size_hint'] as int?,
  );

  Map<String, dynamic> toJson() => {
    'found': found,
    'source': source,
    'product': product?.toJson(),
    'suggestion': suggestion?.toJson(),
    'package_size_hint': packageSizeHint,
  };
}

class ProductSuggestion {
  final int? id;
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
  final int? packageSize;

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
    'active': active,
  };
}
