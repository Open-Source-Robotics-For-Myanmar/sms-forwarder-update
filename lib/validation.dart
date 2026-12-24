bool validPhone(String value) {
  final clean = value.trim();
  if (!RegExp(r'^\+?[0-9][0-9 -]*$').hasMatch(clean)) return false;
  final digits = clean.replaceAll(RegExp(r'[^0-9]'), '');
  return digits.length >= 7 && digits.length <= 15;
}

String normalizeSmsPhone(String value) {
  var digits = value.trim().replaceAll(RegExp(r'[^\d+]'), '');
  if (digits.isEmpty) return '';

  if (digits.startsWith('+')) return digits;
  if (digits.startsWith('0')) return digits;
  if (digits.startsWith('95') && digits.length >= 10) return '+$digits';
  if (digits.startsWith('9') && digits.length >= 9) return '0$digits';
  return digits;
}

String detectMobileOperator(String value) {
  var digits = value.trim().replaceAll(RegExp(r'[^\d+]'), '');
  if (digits.startsWith('+95')) {
    digits = '0${digits.substring(3)}';
  } else if (digits.startsWith('95') && digits.length >= 11) {
    digits = '0${digits.substring(2)}';
  }
  if (!digits.startsWith('09') || digits.length < 9) return 'Other';

  final prefix = digits.substring(0, 4);
  if (prefix == '0970' ||
      prefix == '0971' ||
      prefix == '0972' ||
      prefix == '0973' ||
      prefix == '0974' ||
      prefix == '0975' ||
      prefix == '0976' ||
      prefix == '0977' ||
      prefix == '0978' ||
      prefix == '0979') {
    return 'ATOM';
  }
  if (prefix == '0969') return 'Mytel';
  if (prefix.startsWith('096') &&
      prefix.compareTo('0961') >= 0 &&
      prefix.compareTo('0968') <= 0) {
    return 'U9';
  }
  if (const {
    '092',
    '093',
    '094',
    '095',
    '098',
    '099',
  }.contains(digits.substring(0, 3))) {
    return 'MPT';
  }
  return 'Other';
}
