// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'product.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Product _$ProductFromJson(Map<String, dynamic> json) => Product(
  id: (json['id'] as num).toInt(),
  barcode: json['barcode'] as String?,
  name: json['name'] as String,
  manufacturer: json['manufacturer'] as String?,
  category: json['category'] as String?,
  unit: json['unit'] as String,
  imagePath: json['image_path'] as String?,
  updatedAt: json['updated_at'] as String?,
  defaultStorageLocationId: (json['default_storage_location_id'] as num?)
      ?.toInt(),
  minimumStock: (json['minimum_stock'] as num).toInt(),
  idealStock: (json['ideal_stock'] as num?)?.toInt(),
  active: json['active'] as bool,
  stock: (json['stock'] as num).toInt(),
  surplus: (json['surplus'] as num?)?.toInt(),
  packageSize: (json['package_size'] as num?)?.toInt(),
  extraBarcodes: (json['extra_barcodes'] as List<dynamic>?)
      ?.map((e) => ProductBarcode.fromJson(e as Map<String, dynamic>))
      .toList(),
);

Map<String, dynamic> _$ProductToJson(Product instance) => <String, dynamic>{
  'id': instance.id,
  'barcode': instance.barcode,
  'name': instance.name,
  'manufacturer': instance.manufacturer,
  'category': instance.category,
  'unit': instance.unit,
  'image_path': instance.imagePath,
  'updated_at': instance.updatedAt,
  'default_storage_location_id': instance.defaultStorageLocationId,
  'minimum_stock': instance.minimumStock,
  'ideal_stock': instance.idealStock,
  'active': instance.active,
  'stock': instance.stock,
  'surplus': instance.surplus,
  'package_size': instance.packageSize,
  'extra_barcodes': instance.extraBarcodes?.map((e) => e.toJson()).toList(),
};
