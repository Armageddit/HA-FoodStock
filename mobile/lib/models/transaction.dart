/// Eine Buchung aus `GET /transactions`.
class Transaction {
  final int id;
  final int productId;
  final String productName; // ohne Marke
  final String username;
  final String event; // added, consumed, corrected
  final int quantityDelta;
  final String? reason;
  final DateTime createdAt; // Ortszeit
  final DateTime? expirationDate; // der Packung, ab 1.0.4

  const Transaction({
    required this.id,
    required this.productId,
    required this.productName,
    required this.username,
    required this.event,
    required this.quantityDelta,
    this.reason,
    required this.createdAt,
    this.expirationDate,
  });

  /// Das Backend verschachtelt: `{"Transaction": {…}, "name": …, "username": …}`.
  factory Transaction.fromJson(Map<String, dynamic> json) {
    final booking = json['Transaction'] as Map<String, dynamic>;
    return Transaction(
      id: booking['id'] as int,
      productId: booking['product_id'] as int,
      productName: json['name'] as String,
      username: json['username'] as String,
      event: booking['event'] as String,
      quantityDelta: booking['quantity_delta'] as int,
      reason: booking['reason'] as String?,
      createdAt: localTime(booking['created_at'] as String),
      expirationDate: DateTime.tryParse(json['expiration_date'] as String? ?? ''),
    );
  }
}

/// Zeitangabe des Servers in Ortszeit. Fehlt die Zeitzone (SQLite), ist UTC gemeint.
DateTime localTime(String text) {
  final time = DateTime.parse(text);
  return (time.isUtc ? time : DateTime.parse('${text}Z')).toLocal();
}
