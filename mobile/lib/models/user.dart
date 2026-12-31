import 'package:json_annotation/json_annotation.dart';

part 'user.g.dart';

@JsonSerializable(fieldRename: FieldRename.snake)
class User {
  final int id;
  final String username;
  final String role; // "user" | "admin"
  final bool active;
  final DateTime createdAt;

  User({
    required this.id,
    required this.username,
    required this.role,
    required this.active,
    required this.createdAt,
  });

  factory User.fromJson(Map<String, dynamic> json) => _$UserFromJson(json);
  Map<String, dynamic> toJson() => _$UserToJson(this);
}
