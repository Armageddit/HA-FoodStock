class ScanResult {
  final bool found;
  final String? source; // "local" | "openfoodfacts" | null
  final ProductSuggestion? product;
  final ProductSuggestion? suggestion;

  ScanResult({
    required this.found,
    this.source,
    this.product,
    this.suggestion,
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
  );

  Map<String, dynamic> toJson() => {
    'found': found,
    'source': source,
    'product': product?.toJson(),
    'suggestion': suggestion?.toJson(),
  };
}

class ProductSuggestion {
  final int? id;
  final String? barcode;
  final String? name;
  final String? manufacturer;
  final String? category;
  final String? remoteImageUrl;

  ProductSuggestion({
    this.id,
    this.barcode,
    this.name,
    this.manufacturer,
    this.category,
    this.remoteImageUrl,
  });

  factory ProductSuggestion.fromJson(Map<String, dynamic> json) => ProductSuggestion(
    id: json['id'] as int?,
    barcode: json['barcode'] as String?,
    name: json['name'] as String?,
    manufacturer: json['manufacturer'] as String?,
    category: json['category'] as String?,
    remoteImageUrl: json['remote_image_url'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'barcode': barcode,
    'name': name,
    'manufacturer': manufacturer,
    'category': category,
    'remote_image_url': remoteImageUrl,
  };
}
