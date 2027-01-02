/// Prüfziffer von EAN-8, UPC-A und EAN-13.
bool hasValidEanChecksum(String code) {
  if (!RegExp(r'^(\d{8}|\d{12}|\d{13})$').hasMatch(code)) return false;
  var sum = 0;
  for (var i = 0; i < code.length - 1; i++) {
    final digit = code.codeUnitAt(code.length - 2 - i) - 48;
    sum += i.isEven ? digit * 3 : digit;
  }
  return (10 - sum % 10) % 10 == code.codeUnitAt(code.length - 1) - 48;
}
