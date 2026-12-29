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
  if (!RegExp(r'^\+?[0-9][0-9 -]*$').hasMatch(value.trim())) return '';
  var digits = value.trim().replaceAll(RegExp(r'[^0-9+]'), '');
  if (detectPhoneCountry(value) == 'Foreign') return 'Other';

  if (digits.startsWith('+95')) {
    digits = '0${digits.substring(3)}';
  } else if (digits.startsWith('0095')) {
    digits = '0${digits.substring(4)}';
  } else if (digits.startsWith('95') && digits.length >= 11) {
    digits = '0${digits.substring(2)}';
  }
  if (!digits.startsWith('09') || digits.length < 9 || digits.length > 11) {
    return '';
  }

  final prefix = digits.substring(0, 3);
  if (prefix == '097') {
    return 'ATOM';
  }
  if (prefix == '096') return 'Mytel';
  if (prefix == '099') return 'U9';
  if (const {'092', '093', '094', '095', '098'}.contains(prefix)) {
    return 'MPT';
  }
  return '';
}

String detectPhoneCountry(String value) {
  final clean = value.trim();
  if (!RegExp(r'^\+?[0-9][0-9 -]*$').hasMatch(clean)) return '';
  final digits = clean.replaceAll(RegExp(r'[^0-9+]'), '');
  if (digits.isEmpty) return '';

  final isMyanmarCountryCode =
      digits.startsWith('+95') ||
      digits.startsWith('0095') ||
      (digits.startsWith('95') && digits.length >= 11);
  if (isMyanmarCountryCode) {
    final nationalNumber = digits.startsWith('+')
        ? digits.substring(3)
        : digits.startsWith('00')
        ? digits.substring(4)
        : digits.substring(2);
    return nationalNumber.length >= 8 && nationalNumber.length <= 10
        ? 'Myanmar'
        : '';
  }
  if (digits.startsWith('09') && digits.length >= 9 && digits.length <= 11) {
    return 'Myanmar';
  }

  final international = digits.startsWith('+')
      ? digits.substring(1)
      : digits.startsWith('00')
      ? digits.substring(2)
      : '';
  if (international.length >= 7 && international.length <= 15) {
    return 'Foreign';
  }
  return '';
}
