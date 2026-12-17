import 'store.dart';
import 'validation.dart';

/// Country is based only on the explicit country field, never the phone.
bool matchesStudent(Entry student, {String? joinedClass, String? country, String? phoneType, String? operatorLabel}) {
  if (joinedClass != null && ![student.class1, student.class2, student.class3, ...student.classes].any((c) => c.trim().toLowerCase() == joinedClass.toLowerCase())) return false;
  final operator = student.operatorLabel.trim();
  if (operatorLabel == 'Unknown' && (operator.isNotEmpty && operator.toLowerCase() != 'blank')) return false;
  if (operatorLabel != null && operatorLabel != 'Unknown' && operator.toLowerCase() != operatorLabel.toLowerCase()) return false;
  final value = student.country.trim().toLowerCase();
  if (country == 'Unknown' && value.isNotEmpty) return false;
  if (country == 'Myanmar' && value != 'myanmar') return false;
  if (country == 'Foreign' && (value.isEmpty || value == 'myanmar')) return false;
  final phones = [student.value.trim(), student.phone2.trim()].where((p) => p.isNotEmpty).toList();
  if (phoneType == 'No phone' && (phones.isNotEmpty || student.sourcePhone.trim().isNotEmpty)) return false;
  if (phoneType == 'Unconfirmed source phone' && student.sourcePhone.trim().isEmpty) return false;
  if (phoneType == 'Has phone' && !phones.any(validPhone)) return false;
  if (phoneType == 'Invalid phone' && !phones.any((p) => !validPhone(p))) return false;
  return true;
}
