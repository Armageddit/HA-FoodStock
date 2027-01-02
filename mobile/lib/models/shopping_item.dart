import 'package:json_annotation/json_annotation.dart';

part 'shopping_item.g.dart';

@JsonSerializable(fieldRename: FieldRename.snake)
class ShoppingItem {
  final int productId;
  final String name;
  final String? manufacturer; // Marke, ab Backend 1.0.3
  final String unit;
  final int quantity;
  final String status; // needed, on_list, purchased, stocked

  ShoppingItem({
    required this.productId,
    required this.name,
    this.manufacturer,
    required this.unit,
    required this.quantity,
    required this.status,
  });

  /// Abgehakt. Der Server zählt auf „Start“ nur, was noch offen ist.
  static bool isDone(String status) => status == 'purchased' || status == 'stocked';

  factory ShoppingItem.fromJson(Map<String, dynamic> json) => _$ShoppingItemFromJson(json);
  Map<String, dynamic> toJson() => _$ShoppingItemToJson(this);
}
