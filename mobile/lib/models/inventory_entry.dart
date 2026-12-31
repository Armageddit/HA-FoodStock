import 'package:json_annotation/json_annotation.dart';

part 'inventory_entry.g.dart';

@JsonSerializable()
class InventoryEntry {
  final int id;
  final int productId;
  final int quantity;
  final String? expirationDate; // ISO date
  final int? storageLocationId;
  final String status; // active, consumed, missing, deleted
  final String? imagePath;
  final int addedBy;
  final String addedAt;
  final String? consumedAt;

  InventoryEntry({
    required this.id,
    required this.productId,
    required this.quantity,
    this.expirationDate,
    this.storageLocationId,
    required this.status,
    this.imagePath,
    required this.addedBy,
    required this.addedAt,
    this.consumedAt,
  });

  factory InventoryEntry.fromJson(Map<String, dynamic> json) => _$InventoryEntryFromJson(json);
  Map<String, dynamic> toJson() => _$InventoryEntryToJson(this);
}
