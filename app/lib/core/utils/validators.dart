// Form checks that match web/lib/validation (auth.ts, common.ts), so the app
// and the website accept and refuse the same things. The server checks again.

/// name@domain.tld only (same pattern as the website and the database, D-073).
final _email = RegExp(r"^(?!\.)(?!.*\.\.)[A-Za-z0-9_'+.-]*[A-Za-z0-9_+-]@([A-Za-z0-9][A-Za-z0-9-]*\.)+[A-Za-z]{2,}$");

bool isEmail(String v, {int max = 254}) => v.length <= max && _email.hasMatch(v);

String? validateEmail(String? v) {
  final value = (v ?? '').trim();
  if (value.isEmpty) return 'Enter your email';
  if (!isEmail(value)) return 'Enter a valid email address, e.g. name@gmail.com';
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

/// Control characters (except tab / newline) have no place in names or answers.
bool hasControlChars(String v) => RegExp(r'[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]').hasMatch(v);

/// A person's name: letters in any script (Urdu too), spaces and . ' - only.
final _personName = RegExp(r"^[\p{L}\p{M}][\p{L}\p{M} .'’-]*$", unicode: true);

/// Problem with a person's name, or null (web: personNameProblem).
String? personNameProblem(String raw, {int min = 2, int max = 100}) {
  final v = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (v.length < min) return 'Enter the full name (at least $min letters)';
  if (v.length > max) return 'Name must be at most $max characters';
  if (!_personName.hasMatch(v)) return 'Use letters only (no numbers or symbols)';
  return null;
}

String? validateFullName(String? v) => personNameProblem(v ?? '');

/// "github.com/me" -> "https://github.com/me" (a link typed without http).
String normalizeLink(String v) {
  final t = v.trim();
  return t.isNotEmpty && !RegExp(r'^[a-z][a-z0-9+.-]*:', caseSensitive: false).hasMatch(t) ? 'https://$t' : t;
}

/// A web link: http(s), a real domain, no spaces or login part (web: isWebLink).
bool isWebLink(String v, {int max = 300}) {
  if (v.isEmpty || v.length > max || RegExp(r'\s').hasMatch(v)) return false;
  final uri = Uri.tryParse(v);
  if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) return false;
  if (uri.userInfo.isNotEmpty) return false;
  return RegExp(r'^([a-z0-9]([a-z0-9-]*[a-z0-9])?\.)+[a-z]{2,}$', caseSensitive: false).hasMatch(uri.host);
}
