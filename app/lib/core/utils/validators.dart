// Form checks that match web/lib/validation/auth.ts, so the app and the
// website accept and refuse the same things.

final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

String? validateEmail(String? v) {
  final value = (v ?? '').trim();
  if (value.isEmpty) return 'Enter your email';
  if (value.length > 254 || !_email.hasMatch(value)) return 'Enter a valid email';
  return null;
}

String? validateLoginPassword(String? v) {
  if ((v ?? '').isEmpty) return 'Enter your password';
  return null;
}

/// New passwords: 8 to 72 characters with at least one letter and one number.
String? validateNewPassword(String? v, {String? email}) {
  final value = v ?? '';
  if (value.length < 8) return 'Use at least 8 characters';
  if (value.length > 72) return 'Use at most 72 characters';
  if (value.trim().length != value.length) return 'Remove spaces from the start and end';
  if (!RegExp(r'\p{L}', unicode: true).hasMatch(value) || !RegExp(r'\d').hasMatch(value)) {
    return 'Use at least one letter and one number';
  }
  if (email != null && value.toLowerCase() == email.trim().toLowerCase()) {
    return "Don't use your email as the password";
  }
  return null;
}

String? validateFullName(String? v) {
  final value = (v ?? '').trim();
  if (value.length < 2) return 'Enter your full name';
  if (value.length > 100) return 'Use at most 100 characters';
  return null;
}
