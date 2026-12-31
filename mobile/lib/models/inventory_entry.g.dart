// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'inventory_entry.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

InventoryEntry _$InventoryEntryFromJson(Map<String, dynamic> json) =>
    InventoryEntry(
      id: (json['id'] as num).toInt(),
      productId: (json['productId'] as num).toInt(),
      quantity: (json['quantity'] as num).toInt(),
      expirationDate: json['expirationDate'] as String?,
      storageLocationId: (json['storageLocationId'] as num?)?.toInt(),
      status: json['status'] as String,
      imagePath: json['imagePath'] as String?,
      addedBy: (json['addedBy'] as num).toInt(),
      addedAt: json['addedAt'] as String,
      consumedAt: json['consumedAt'] as String?,
    );

Map<String, dynamic> _$InventoryEntryToJson(InventoryEntry instance) =>
    <String, dynamic>{
      'id': instance.id,
      'productId': instance.productId,
      'quantity': instance.quantity,
      'expirationDate': instance.expirationDate,
      'storageLocationId': instance.storageLocationId,
      'status': instance.status,
      'imagePath': instance.imagePath,
      'addedBy': instance.addedBy,
      'addedAt': instance.addedAt,
      'consumedAt': instance.consumedAt,
    };
