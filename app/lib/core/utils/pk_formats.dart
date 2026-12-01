// Pakistani mobile numbers and CNICs, the same rules as web/lib/phone.ts and
// web/lib/cnic.ts (D-073, D-095). The server checks them again.

const phoneHint = 'Enter a Pakistani mobile number, e.g. 0300 1234567 or +92 300 1234567';
const cnicHint = 'Enter a CNIC number, e.g. 35202-1234567-1';

String get pkPhoneHint => phoneHint;
String get pkCnicHint => cnicHint;

/// 0300 1234567, +92 300 1234567, 92300…, 0092300… -> +923001234567; null if not a PK mobile.
String? normalizePhone(String input) {
  final raw = input.trim().replaceAll(RegExp(r'[\s\-().]'), '');
  if (!RegExp(r'^\+?\d+$').hasMatch(raw)) return null;
  String? digits;
  if (RegExp(r'^03\d{9}$').hasMatch(raw)) {
    digits = raw.substring(1);
  } else if (RegExp(r'^\+923\d{9}$').hasMatch(raw)) {
    digits = raw.substring(3);
  } else if (RegExp(r'^923\d{9}$').hasMatch(raw)) {
    digits = raw.substring(2);
  } else if (RegExp(r'^00923\d{9}$').hasMatch(raw)) {
    digits = raw.substring(4);
  }
  return digits == null ? null : '+92$digits';
}

/// +923001234567 -> 0300 1234567
String formatPhone(String? phone) {
  if (phone == null || phone.isEmpty) return '';
  final m = RegExp(r'^\+92(3\d{2})(\d{7})$').firstMatch(phone);
  return m == null ? phone : '0${m.group(1)} ${m.group(2)}';
}

/// 3520212345671 or 35202-1234567-1 -> 35202-1234567-1; null when it is not a CNIC.
String? normalizeCnic(String input) {
  final raw = input.trim().replaceAll(RegExp(r'\s'), '');
  if (!RegExp(r'^[1-9]\d{12}$').hasMatch(raw) && !RegExp(r'^[1-9]\d{4}-\d{7}-\d$').hasMatch(raw)) return null;
  final d = raw.replaceAll('-', '');
  return '${d.substring(0, 5)}-${d.substring(5, 12)}-${d.substring(12)}';
}
