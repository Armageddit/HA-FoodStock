// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'shopping_item.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ShoppingItem _$ShoppingItemFromJson(Map<String, dynamic> json) => ShoppingItem(
  productId: (json['productId'] as num).toInt(),
  name: json['name'] as String,
  unit: json['unit'] as String,
  quantity: (json['quantity'] as num).toInt(),
  status: json['status'] as String,
);

Map<String, dynamic> _$ShoppingItemToJson(ShoppingItem instance) =>
    <String, dynamic>{
      'productId': instance.productId,
      'name': instance.name,
      'unit': instance.unit,
      'quantity': instance.quantity,
      'status': instance.status,
    };
