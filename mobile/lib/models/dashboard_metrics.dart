import 'package:json_annotation/json_annotation.dart';

part 'dashboard_metrics.g.dart';

@JsonSerializable()
class ExpiringMetrics {
  final int expired;
  final int urgent;
  final int soon;
  final int upcoming;

  ExpiringMetrics({
    required this.expired,
    required this.urgent,
    required this.soon,
    required this.upcoming,
  });

  factory ExpiringMetrics.fromJson(Map<String, dynamic> json) => _$ExpiringMetricsFromJson(json);
  Map<String, dynamic> toJson() => _$ExpiringMetricsToJson(this);
}

/// Fällige Wartungsaufgaben, und wie viele es in den nächsten 7 Tagen werden.
@JsonSerializable()
class MaintenanceMetrics {
  final int due;
  final int soon;

  MaintenanceMetrics({required this.due, required this.soon});

  factory MaintenanceMetrics.fromJson(Map<String, dynamic> json) => _$MaintenanceMetricsFromJson(json);
  Map<String, dynamic> toJson() => _$MaintenanceMetricsToJson(this);
}

@JsonSerializable()
class DashboardMetrics {
  @JsonKey(name: 'inventory_units')
  final int inventoryUnits;
  final ExpiringMetrics expiring;
  @JsonKey(name: 'shopping_items')
  final int shoppingItems;

  /// Null bei einem Server vor 1.0.6.
  final MaintenanceMetrics? maintenance;

  DashboardMetrics({
    required this.inventoryUnits,
    required this.expiring,
    required this.shoppingItems,
    this.maintenance,
  });

  factory DashboardMetrics.fromJson(Map<String, dynamic> json) => _$DashboardMetricsFromJson(json);
  Map<String, dynamic> toJson() => _$DashboardMetricsToJson(this);
}
