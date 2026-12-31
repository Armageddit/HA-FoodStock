// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'shopping_item.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ShoppingItem _$ShoppingItemFromJson(Map<String, dynamic> json) => ShoppingItem(
  productId: (json['product_id'] as num).toInt(),
  name: json['name'] as String,
  manufacturer: json['manufacturer'] as String?,
  unit: json['unit'] as String,
  quantity: (json['quantity'] as num).toInt(),
  status: json['status'] as String,
);

Map<String, dynamic> _$ShoppingItemToJson(ShoppingItem instance) =>
    <String, dynamic>{
      'product_id': instance.productId,
      'name': instance.name,
      'manufacturer': instance.manufacturer,
      'unit': instance.unit,
      'quantity': instance.quantity,
      'status': instance.status,
    };
