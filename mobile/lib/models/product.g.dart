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
  imagePath: json['imagePath'] as String?,
  defaultStorageLocationId: (json['defaultStorageLocationId'] as num?)?.toInt(),
  minimumStock: (json['minimumStock'] as num).toInt(),
  idealStock: (json['idealStock'] as num?)?.toInt(),
  active: json['active'] as bool,
  stock: (json['stock'] as num).toInt(),
);

Map<String, dynamic> _$ProductToJson(Product instance) => <String, dynamic>{
  'id': instance.id,
  'barcode': instance.barcode,
  'name': instance.name,
  'manufacturer': instance.manufacturer,
  'category': instance.category,
  'unit': instance.unit,
  'imagePath': instance.imagePath,
  'defaultStorageLocationId': instance.defaultStorageLocationId,
  'minimumStock': instance.minimumStock,
  'idealStock': instance.idealStock,
  'active': instance.active,
  'stock': instance.stock,
};
