import 'package:json_annotation/json_annotation.dart';

part 'storage_location.g.dart';

@JsonSerializable()
class StorageLocation {
  final int id;
  final String name;
  final int? parentId;
  final String? description;
  final bool active;

  StorageLocation({
    required this.id,
    required this.name,
    this.parentId,
    this.description,
    required this.active,
  });

  factory StorageLocation.fromJson(Map<String, dynamic> json) => _$StorageLocationFromJson(json);
  Map<String, dynamic> toJson() => _$StorageLocationToJson(this);
}
