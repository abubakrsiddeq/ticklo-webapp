import 'dart:convert';

/// A sanity check (not a security check) on a QR token from the server:
/// `T2.<ticket id, 16 bytes base64url>.<signature, 16 bytes base64url>`
/// (supabase/functions/_shared/qr-token.ts). It makes sure the app never shows
/// a broken QR or one for a different ticket. Only the server can verify the
/// signature, the app never holds the signing key (SECURITY.md).
bool isQrTokenForTicket(String token, String ticketId) {
  final m = RegExp(r'^T2\.([A-Za-z0-9_-]{22})\.([A-Za-z0-9_-]{22})$').firstMatch(token);
  if (m == null) return false;
  try {
    final bytes = base64Url.decode(base64Url.normalize(m.group(1)!));
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return hex == ticketId.replaceAll('-', '').toLowerCase();
  } on FormatException {
    return false;
  }
}
