import 'package:flutter_test/flutter_test.dart';

import 'package:ticklo/features/scanner/domain/attendee.dart';
import 'package:ticklo/features/scanner/domain/recent_entry.dart';
import 'package:ticklo/features/scanner/domain/scan_counts.dart';
import 'package:ticklo/features/scanner/domain/scan_doors.dart';
import 'package:ticklo/features/scanner/domain/scan_event.dart';
import 'package:ticklo/features/scanner/domain/scan_guard.dart';
import 'package:ticklo/features/scanner/domain/scan_result.dart';
import 'package:ticklo/features/scanner/domain/scan_view.dart';

final now = DateTime.utc(2026, 12, 14, 14); // 7:00 PM PKT

Map<String, dynamic> session(String id, {int startH = 0, int endH = 2}) => {
  'id': id,
  'name': 'Session $id',
  'kind': 'workshop',
  'starts_at': now.add(Duration(hours: startH)).toIso8601String(),
  'ends_at': now.add(Duration(hours: endH)).toIso8601String(),
  'venue': 'Hall B',
};

void main() {
  group('describeScan (same wording as web/lib/scan/results.ts)', () {
    test('entry OK with student card', () {
      final v = describeScan(
        ScanResult.fromJson({
          'result': 'ok',
          'holder_name': 'Ali',
          'ticket_type': 'VIP',
          'requires_student_card': true,
        }),
      );
      expect(v.ok, isTrue);
      expect(v.title, 'Entry OK');
      expect(v.name, 'Ali');
      expect(v.checkStudentCard, isTrue);
    });
    test('session OK names the session', () {
      expect(describeScan(ScanResult.fromJson({'result': 'ok', 'session': 'Robotics'})).title, 'OK: Robotics');
    });
    test('already used shows the time in PKT', () {
      final v = describeScan(ScanResult.fromJson({'result': 'already_used', 'checked_in_at': now.toIso8601String()}));
      expect(v.ok, isFalse);
      expect(v.title, 'Already used at 7:00 PM');
      expect(v.subtitle, 'This ticket was checked in before.');
    });
    test('printed ticket: serial next to the type, copy warning', () {
      final v = describeScan(
        ScanResult.fromJson({'result': 'already_used', 'ticket_type': 'General', 'serial': 'A-0042'}),
      );
      expect(v.ticketType, 'General · Printed A-0042');
      expect(v.subtitle, contains('may be a copy'));
    });
    test('returned and voided paper tickets', () {
      expect(
        describeScan(ScanResult.fromJson({'result': 'cancelled', 'serial': 'A-1', 'returned': true})).subtitle,
        contains('returned unsold'),
      );
      expect(describeScan(ScanResult.fromJson({'result': 'cancelled', 'serial': 'A-1'})).subtitle, contains('voided'));
    });
    test('other results', () {
      expect(describeScan(ScanResult.fromJson({'result': 'wrong_event'})).title, 'Not valid here');
      expect(describeScan(ScanResult.fromJson({'result': 'not_sold', 'serial': 'B-7'})).title, 'Not sold');
      expect(describeScan(ScanResult.fromJson({'result': 'wrong_session'})).title, 'Not for this session');
      expect(describeScan(ScanResult.fromJson({'result': 'not_allowed'})).title, 'Not allowed');
      expect(describeScan(ScanResult.fromJson({'result': 'not_found'})).title, 'Invalid');
      expect(describeScan(ScanResult.fromJson(const {})).ok, isFalse);
    });
    test('no answer from the server never shows green', () {
      expect(ScanView.offline.ok, isFalse);
      expect(ScanView.couldNotCheck.ok, isFalse);
      expect(ScanView.serverOutdated.ok, isFalse);
    });
  });

  group('ScanDoors', () {
    test('only the main gate opens straight away', () {
      expect(ScanDoors.fromJson({'event_entry': true, 'sessions': <Object>[]}).onlyDoor, (sessionId: null));
    });
    test('only one session opens straight away', () {
      final d = ScanDoors.fromJson({
        'event_entry': false,
        'sessions': [session('s1')],
      });
      expect(d.onlyDoor, (sessionId: 's1'));
    });
    test('a choice means the picker', () {
      final d = ScanDoors.fromJson({
        'event_entry': true,
        'sessions': [session('s1')],
      });
      expect(d.onlyDoor, isNull);
      expect(d.count, 2);
    });
    test('nothing allowed', () => expect(ScanDoors.fromJson(null).isEmpty, isTrue));
    test('ended sessions go last, others by start time', () {
      final d = ScanDoors.fromJson({
        'event_entry': true,
        'sessions': [
          session('ended', startH: -5, endH: -3),
          session('later', startH: 3, endH: 4),
          session('now', startH: -1, endH: 1),
        ],
      });
      expect(d.sortedSessions(now).map((s) => s.id), ['now', 'later', 'ended']);
      expect(d.session('now')!.isHappening(now), isTrue);
      expect(d.session('later')!.isHappening(now), isFalse);
    });
  });

  group('ScanGuard (one scan at a time, same code ignored for 5 s)', () {
    test('busy until released, then same code waits for the cooldown', () {
      var t = now;
      final g = ScanGuard(clock: () => t);
      expect(g.tryStart('A'), isTrue);
      expect(g.tryStart('B'), isFalse, reason: 'busy');
      g.release();
      t = t.add(const Duration(seconds: 2));
      expect(g.tryStart('A'), isFalse, reason: 'same code within 5 s');
      expect(g.tryStart('B'), isTrue);
      g.release();
      t = t.add(const Duration(seconds: 4));
      expect(g.tryStart('A'), isTrue, reason: 'after 6 s');
    });
    test('a failed check can be retried at once', () {
      final g = ScanGuard(clock: () => now);
      expect(g.tryStart('A'), isTrue);
      g
        ..forget('A')
        ..release();
      expect(g.tryStart('A'), isTrue);
    });
    test('after an undo every code works again', () {
      final g = ScanGuard(clock: () => now);
      expect(g.tryStart('A'), isTrue);
      g
        ..release()
        ..forgetAll();
      expect(g.tryStart('A'), isTrue);
    });
  });

  group('RecentEntry (D-093)', () {
    RecentEntry e(String id, {int secondsAgo = 0}) => RecentEntry(
      ticketId: id,
      name: id,
      at: now.subtract(Duration(seconds: secondsAgo)),
    );

    test('volunteers can undo within 2 minutes, organizers any time', () {
      expect(e('a', secondsAgo: 60).canUndo(organizer: false, now: now), isTrue);
      expect(e('a', secondsAgo: 121).canUndo(organizer: false, now: now), isFalse);
      expect(e('a', secondsAgo: 3600).canUndo(organizer: true, now: now), isTrue);
    });
    test('newest first, no duplicates, at most 5', () {
      var list = <RecentEntry>[];
      for (final id in ['1', '2', '3', '4', '5', '6', '3']) {
        list = RecentEntry.add(list, e(id));
      }
      expect(list.map((x) => x.ticketId), ['3', '6', '5', '4', '2']);
    });
  });

  group('Attendee (Find by name)', () {
    final a = Attendee.fromRow({
      'ticket_id': 't1',
      'code': 'TK-AB12',
      'holder_name': 'Ayesha Malik',
      'ticket_type': 'General',
      'status': 'valid',
      'checked_in_at': null,
      'serial': 'A-0042',
      'phone_last4': '4321',
    }, forSession: false);

    test('search by name, code, serial, exact phone digits', () {
      expect(a.matches('ayesha'), isTrue);
      expect(a.matches('tk-ab'), isTrue);
      expect(a.matches('a-004'), isTrue);
      expect(a.matches('4321'), isTrue);
      expect(a.matches('432'), isFalse, reason: 'phone digits must match exactly');
      expect(a.matches('zzz'), isFalse);
      expect(a.matches('  '), isTrue);
    });
    test('session list: used means checked in to this session', () {
      final row = {'ticket_id': 't2', 'status': 'checked_in', 'checked_in_at': null};
      expect(Attendee.fromRow(row, forSession: true).isUsed, isFalse);
      expect(Attendee.fromRow({...row, 'checked_in_at': now.toIso8601String()}, forSession: true).isUsed, isTrue);
      expect(Attendee.fromRow(row, forSession: false).isUsed, isTrue);
    });
  });

  test('ScanEvent: organizer access', () {
    final row = {
      'event_id': 'e1',
      'event_name': 'Aurex',
      'org_name': 'ACM',
      'venue': null,
      'starts_at': now.toIso8601String(),
      'ends_at': now.toIso8601String(),
      'access': 'organizer',
      'sessions_only': false,
    };
    expect(ScanEvent.fromRow(row).isOrganizer, isTrue);
    expect(ScanEvent.fromRow({...row, 'access': 'scanner'}).isOrganizer, isFalse);
  });

  test('ScanCounts percent', () {
    expect(ScanCounts.fromJson({'checked_in': 123, 'total_tickets': 400})!.percent, 31);
    expect(ScanCounts.fromJson({'checked_in': 0, 'total_tickets': 0})!.percent, 0);
    expect(ScanCounts.fromJson('nope'), isNull);
  });
}
