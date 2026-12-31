class Transaction {
  final int id;
  final int productId;
  final int? inventoryId;
  final int userId;
  final String event;
  final int quantityDelta;
  final String? reason;
  final String? clientOperationId;
  final String createdAt;

  Transaction({
    required this.id,
    required this.productId,
    this.inventoryId,
    required this.userId,
    required this.event,
    required this.quantityDelta,
    this.reason,
    this.clientOperationId,
    required this.createdAt,
  });

  factory Transaction.fromJson(Map<String, dynamic> json) => Transaction(
    id: json['id'] as int,
    productId: json['product_id'] as int,
    inventoryId: json['inventory_id'] as int?,
    userId: json['user_id'] as int,
    event: json['event'] as String,
    quantityDelta: json['quantity_delta'] as int,
    reason: json['reason'] as String?,
    clientOperationId: json['client_operation_id'] as String?,
    createdAt: json['created_at'] as String,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'product_id': productId,
    'inventory_id': inventoryId,
    'user_id': userId,
    'event': event,
    'quantity_delta': quantityDelta,
    'reason': reason,
    'client_operation_id': clientOperationId,
    'created_at': createdAt,
  };
}
