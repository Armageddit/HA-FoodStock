class ConsumeResult {
  final String status; // "consumed" | "already_applied"
  final int stock;

  ConsumeResult({required this.status, required this.stock});

  factory ConsumeResult.fromJson(Map<String, dynamic> json) => ConsumeResult(
    status: json['status'] as String,
    stock: json['stock'] as int,
  );

  Map<String, dynamic> toJson() => {'status': status, 'stock': stock};
}

class CorrectResult {
  final String status; // "corrected" | "already_applied"
  final int stock;

  CorrectResult({required this.status, required this.stock});

  factory CorrectResult.fromJson(Map<String, dynamic> json) => CorrectResult(
    status: json['status'] as String,
    stock: json['stock'] as int,
  );

  Map<String, dynamic> toJson() => {'status': status, 'stock': stock};
}
