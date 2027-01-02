import 'package:json_annotation/json_annotation.dart';

import 'transaction.dart' show localTime;

part 'inventory_entry.g.dart';

/// Eine Charge aus `GET /inventory`.
@JsonSerializable(fieldRename: FieldRename.snake)
class InventoryEntry {
  final int id;
  final int productId;
  final String productName;
  final String? manufacturer; // Marke, ab Backend 1.0.3
  final String unit;
  final int quantity;
  final DateTime? expirationDate;
  final int? storageLocationId;
  final String status; // active, consumed, missing, deleted
  final String? addedAt; // Text vom Server, ab 1.0.5

  InventoryEntry({
    required this.id,
    required this.productId,
    required this.productName,
    this.manufacturer,
    required this.unit,
    required this.quantity,
    this.expirationDate,
    this.storageLocationId,
    required this.status,
    this.addedAt,
  });

  /// Wann die Packung eingelagert wurde, in Ortszeit.
  late final DateTime? added = addedAt == null ? null : localTime(addedAt!);

  /// false bei einer Packung, deren Einlagern noch auf den Server wartet. Erst
  /// er vergibt die Nummer, mit der man sie gezielt auslagern kann.
  bool get isStored => id > 0;

  factory InventoryEntry.fromJson(Map<String, dynamic> json) => _$InventoryEntryFromJson(json);
  Map<String, dynamic> toJson() => _$InventoryEntryToJson(this);
}
