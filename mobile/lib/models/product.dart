import 'package:json_annotation/json_annotation.dart';

part 'product.g.dart';

@JsonSerializable(fieldRename: FieldRename.snake)
class Product {
  final int id;
  final String? barcode;
  final String name;
  final String? manufacturer;
  final String? category;
  final String unit;
  final String? imagePath;
  final String? updatedAt; // Text vom Server, nur zum Vergleichen
  final int? defaultStorageLocationId;
  final int minimumStock;
  final int? idealStock;
  final bool active;
  final int stock; // derived from backend

  /// So viel steht mehr unter „Bestand“, als [stock] sagt. null bei Servern bis 1.0.3.
  final int? surplus;

  /// Stück in einer Packung, bei Eiern z. B. 10. null bei Servern bis 1.0.4.
  final int? packageSize;

  Product({
    required this.id,
    this.barcode,
    required this.name,
    this.manufacturer,
    this.category,
    required this.unit,
    this.imagePath,
    this.updatedAt,
    this.defaultStorageLocationId,
    required this.minimumStock,
    this.idealStock,
    required this.active,
    required this.stock,
    this.surplus,
    this.packageSize,
  });

  /// Ändert sich mit dem Bild. null heißt, dass es keins gibt.
  String? get imageVersion => imagePath == null ? null : updatedAt ?? '';

  factory Product.fromJson(Map<String, dynamic> json) => _$ProductFromJson(json);
  Map<String, dynamic> toJson() => _$ProductToJson(this);
}
