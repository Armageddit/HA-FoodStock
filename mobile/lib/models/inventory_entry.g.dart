// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'inventory_entry.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

InventoryEntry _$InventoryEntryFromJson(Map<String, dynamic> json) =>
    InventoryEntry(
      id: (json['id'] as num).toInt(),
      productId: (json['product_id'] as num).toInt(),
      productName: json['product_name'] as String,
      manufacturer: json['manufacturer'] as String?,
      unit: json['unit'] as String,
      quantity: (json['quantity'] as num).toInt(),
      expirationDate: json['expiration_date'] == null
          ? null
          : DateTime.parse(json['expiration_date'] as String),
      storageLocationId: (json['storage_location_id'] as num?)?.toInt(),
      status: json['status'] as String,
      addedAt: json['added_at'] as String?,
    );

Map<String, dynamic> _$InventoryEntryToJson(InventoryEntry instance) =>
    <String, dynamic>{
      'id': instance.id,
      'product_id': instance.productId,
      'product_name': instance.productName,
      'manufacturer': instance.manufacturer,
      'unit': instance.unit,
      'quantity': instance.quantity,
      'expiration_date': instance.expirationDate?.toIso8601String(),
      'storage_location_id': instance.storageLocationId,
      'status': instance.status,
      'added_at': instance.addedAt,
    };
