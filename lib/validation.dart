bool validPhone(String value) {
  final clean = value.trim();
  if (!RegExp(r'^\+?[0-9][0-9 -]*$').hasMatch(clean)) return false;
  final digits = clean.replaceAll(RegExp(r'[^0-9]'), '');
  return digits.length >= 7 && digits.length <= 15;
}
