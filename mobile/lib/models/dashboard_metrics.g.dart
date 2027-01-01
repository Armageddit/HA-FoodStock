// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dashboard_metrics.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ExpiringMetrics _$ExpiringMetricsFromJson(Map<String, dynamic> json) =>
    ExpiringMetrics(
      expired: (json['expired'] as num).toInt(),
      urgent: (json['urgent'] as num).toInt(),
      soon: (json['soon'] as num).toInt(),
      upcoming: (json['upcoming'] as num).toInt(),
    );

Map<String, dynamic> _$ExpiringMetricsToJson(ExpiringMetrics instance) =>
    <String, dynamic>{
      'expired': instance.expired,
      'urgent': instance.urgent,
      'soon': instance.soon,
      'upcoming': instance.upcoming,
    };

MaintenanceMetrics _$MaintenanceMetricsFromJson(Map<String, dynamic> json) =>
    MaintenanceMetrics(
      due: (json['due'] as num).toInt(),
      soon: (json['soon'] as num).toInt(),
    );

Map<String, dynamic> _$MaintenanceMetricsToJson(MaintenanceMetrics instance) =>
    <String, dynamic>{'due': instance.due, 'soon': instance.soon};

DashboardMetrics _$DashboardMetricsFromJson(Map<String, dynamic> json) =>
    DashboardMetrics(
      inventoryUnits: (json['inventory_units'] as num).toInt(),
      expiring: ExpiringMetrics.fromJson(
        json['expiring'] as Map<String, dynamic>,
      ),
      shoppingItems: (json['shopping_items'] as num).toInt(),
      maintenance: json['maintenance'] == null
          ? null
          : MaintenanceMetrics.fromJson(
              json['maintenance'] as Map<String, dynamic>,
            ),
    );

Map<String, dynamic> _$DashboardMetricsToJson(DashboardMetrics instance) =>
    <String, dynamic>{
      'inventory_units': instance.inventoryUnits,
      'expiring': instance.expiring,
      'shopping_items': instance.shoppingItems,
      'maintenance': instance.maintenance,
    };
