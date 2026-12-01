import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/features/scanner/domain/scan_result.dart';

/// The full-screen green / red result the volunteer sees (SCN-04).
class ScanView {
  const ScanView({
    required this.ok,
    required this.title,
    this.subtitle,
    this.name,
    this.ticketType,
    this.checkStudentCard = false,
  });

  final bool ok;
  final String title;
  final String? subtitle;
  final String? name;
  final String? ticketType;
  final bool checkStudentCard;

  ScanView withSubtitle(String text) => ScanView(
    ok: ok,
    title: title,
    subtitle: text,
    name: name,
    ticketType: ticketType,
    checkStudentCard: checkStudentCard,
  );

  /// The phone could not reach the server. Online-only scanner (D-104):
  /// nobody is let in without the server's answer.
  static const offline = ScanView(
    ok: false,
    title: 'No internet',
    subtitle: 'Scan nahi ho rahe. Wait for the connection, then scan again.',
  );

  static const couldNotCheck = ScanView(ok: false, title: 'Could not check', subtitle: 'Network problem, scan again.');

  static const serverOutdated = ScanView(
    ok: false,
    title: 'Not ready yet',
    subtitle: 'Session scanning needs a TickLO server update. Use the website scanner for now.',
  );
}

String? _typeWithSerial(ScanResult r) {
  if (r.serial == null) return r.ticketType;
  return [if (r.ticketType?.isNotEmpty == true) r.ticketType!, 'Printed ${r.serial}'].join(' · ');
}

/// SCN-04 wording, the same as describeScan in web/lib/scan/results.ts.
ScanView describeScan(ScanResult r) {
  switch (r.result) {
    case 'ok':
      return ScanView(
        ok: true,
        title: r.session != null ? 'OK: ${r.session}' : 'Entry OK',
        name: r.holderName,
        ticketType: _typeWithSerial(r),
        checkStudentCard: r.requiresStudentCard,
      );
    case 'wrong_session':
      return ScanView(
        ok: false,
        title: 'Not for this session',
        name: r.holderName,
        ticketType: _typeWithSerial(r),
        subtitle: 'This ticket does not open ${r.session ?? 'this session'}.',
      );
    case 'already_used':
      return ScanView(
        ok: false,
        title: 'Already used${r.checkedInAt != null ? ' at ${formatTime(r.checkedInAt!)}' : ''}',
        name: r.holderName,
        ticketType: _typeWithSerial(r),
        subtitle: r.session != null
            ? 'Already checked in to ${r.session}.'
            : r.serial != null
            ? 'This paper ticket was scanned before. It may be a copy.'
            : 'This ticket was checked in before.',
      );
    case 'expired_code':
      return const ScanView(
        ok: false,
        title: 'Not valid here',
        subtitle: 'QR code expired. Ask for the live ticket screen, not a screenshot.',
      );
    case 'wrong_event':
      return const ScanView(ok: false, title: 'Not valid here', subtitle: 'This ticket is for a different event.');
    case 'cancelled':
      return ScanView(
        ok: false,
        title: 'Invalid',
        subtitle: r.serial != null
            ? r.returned
                  ? 'Paper ticket ${r.serial} was returned unsold. It is not valid.'
                  : 'Paper ticket ${r.serial} was voided (lost or stolen).'
            : 'This ticket is cancelled.',
      );
    case 'not_sold':
      return ScanView(
        ok: false,
        title: 'Not sold',
        subtitle: 'Paper ticket ${r.serial ?? ''} was never sold. Send the guest to the ticket desk or seller.',
      );
    case 'not_allowed':
      return ScanView(
        ok: false,
        title: 'Not allowed',
        subtitle: r.session != null
            ? "You can't scan this session."
            : 'You are not a gate volunteer for this event right now.',
      );
    default:
      return const ScanView(ok: false, title: 'Invalid', subtitle: 'Not a TickLO ticket, or the code is damaged.');
  }
}
