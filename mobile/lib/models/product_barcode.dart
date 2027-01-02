/// Ein Barcode und wie viele Stück in der Packung sind, auf der er steht.
class ProductBarcode {
  final String barcode;
  final int packageSize;
  const ProductBarcode(this.barcode, this.packageSize);

  factory ProductBarcode.fromJson(Map<String, dynamic> json) =>
      ProductBarcode(json['barcode'] as String, json['package_size'] as int);

  Map<String, dynamic> toJson() => {'barcode': barcode, 'package_size': packageSize};
}

/// Was `Product` und `ProductSuggestion` über ihre Barcodes wissen.
mixin HasBarcodes {
  /// Der Hauptbarcode. Er kann fehlen, auch wenn es weitere gibt.
  String? get barcode;
  int? get packageSize;

  /// Weitere Barcodes, zum Beispiel der vom Sechserpack. null bei Servern bis 1.0.6.
  List<ProductBarcode>? get extraBarcodes;

  /// Alle, der Hauptbarcode zuerst.
  List<String> get barcodes => [
        if (barcode case final main? when main.isNotEmpty) main,
        for (final extra in extraBarcodes ?? const <ProductBarcode>[]) extra.barcode,
      ];

  /// Stück in der Packung mit dem Barcode [code]. Ist er hier unbekannt, zählt der Hauptbarcode.
  int? sizeOf(String code) =>
      extraBarcodes?.where((e) => e.barcode == code).firstOrNull?.packageSize ?? packageSize;
}
