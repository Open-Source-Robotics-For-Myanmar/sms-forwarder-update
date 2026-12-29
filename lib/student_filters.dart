import 'store.dart';
import 'validation.dart';

bool matchesStudent(
  Entry student, {
  String? joinedClass,
  String? country,
  String? phoneType,
  String? operatorLabel,
}) {
  if (joinedClass != null &&
      ![
        student.class1,
        student.class2,
        student.class3,
        ...student.classes,
      ].any((c) => c.trim().toLowerCase() == joinedClass.toLowerCase())) {
    return false;
  }
  final operator = student.operatorLabel.trim();
  if (operatorLabel == 'Unknown' &&
      (operator.isNotEmpty && operator.toLowerCase() != 'blank')) {
    return false;
  }
  if (operatorLabel != null &&
      operatorLabel != 'Unknown' &&
      operator.toLowerCase() != operatorLabel.toLowerCase()) {
    return false;
  }
  final phones = [
    student.value.trim(),
    student.phone2.trim(),
  ].where((p) => p.isNotEmpty).toList();
  final phoneCountries = [
    ...phones.map(detectPhoneCountry),
    detectPhoneCountry(student.sourcePhone),
  ].where((v) => v.isNotEmpty).toSet();
  final explicitCountry = student.country.trim().toLowerCase();
  final detectedCountry = phoneCountries.contains('Foreign')
      ? 'foreign'
      : phoneCountries.contains('Myanmar')
      ? 'myanmar'
      : explicitCountry;
  if (country == 'Unknown' && detectedCountry.isNotEmpty) {
    return false;
  }
  if (country == 'Myanmar' && detectedCountry != 'myanmar') {
    return false;
  }
  if (country == 'Foreign' &&
      (detectedCountry.isEmpty || detectedCountry == 'myanmar')) {
    return false;
  }
  if (phoneType == 'No phone' &&
      (phones.isNotEmpty || student.sourcePhone.trim().isNotEmpty)) {
    return false;
  }
  if (phoneType == 'Unconfirmed source phone' &&
      student.sourcePhone.trim().isEmpty) {
    return false;
  }
  if (phoneType == 'Has phone' && !phones.any(validPhone)) {
    return false;
  }
  if (phoneType == 'Invalid phone' && !phones.any((p) => !validPhone(p))) {
    return false;
  }
  return true;
}
