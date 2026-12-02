import 'package:flutter_test/flutter_test.dart';

import 'package:ticklo/features/booking/domain/form_field_def.dart';
import 'package:ticklo/features/booking/domain/team_entry.dart';
import 'package:ticklo/features/booking/domain/team_form.dart';

void main() {
  final form = TeamForm.fromJson({
    'member': [
      {'id': 'name', 'type': 'short_text', 'label': 'Name', 'required': true, 'builtin': true},
      {'id': 'phone', 'type': 'phone', 'label': 'Mobile', 'required': true, 'builtin': true},
      {'id': 'github', 'type': 'url', 'label': 'GitHub', 'required': false},
    ],
    'team': [
      {'id': 'idea', 'type': 'long_text', 'label': 'Idea', 'required': true},
    ],
  });

  test('memberPayload puts built-ins on the member and the rest in answers', () {
    final p = memberPayload(form.member, {'name': ' Ali Khan ', 'phone': '0300 1234567', 'github': 'github.com/ali'});
    expect(p['name'], 'Ali Khan');
    expect(p['phone'], '+923001234567');
    expect(p['answers'], {'github': 'https://github.com/ali'});
  });

  test('memberToAnswers turns a stored member back into answers', () {
    expect(
      memberToAnswers({
        'name': 'Ali',
        'phone': '+923001234567',
        'answers': {'github': 'https://x.dev'},
      }),
      {'github': 'https://x.dev', 'name': 'Ali', 'phone': '+923001234567'},
    );
  });

  test('checkTeam: team name, required fields and the same person twice', () {
    final errs = checkTeam(
      form,
      [
        {'name': 'Ali Khan', 'phone': '03001234567'},
        {'name': 'Sara Ahmed', 'phone': '+92 300 1234567'},
      ],
      {},
      'x',
    );
    expect(errs['team'], isNotNull);
    expect(errs['t-idea'], 'Required');
    expect(errs['m1-phone'], 'Same as member 1');
  });

  test('a form without members asks the name', () {
    expect(TeamForm.fromJson(const {}).member.single.id, 'name');
    expect(FormFieldDef.builtinIds, contains('name'));
  });

  test('team entry stages', () {
    TeamEntry entry({String status = 'pending', String? order, int fee = 150000}) => TeamEntry.fromRow({
      'id': 'r1',
      'team_name': 'Neural Sparks',
      'member_count': 3,
      'status': status,
      'session_id': 's1',
      'session_name': 'AI Hackathon',
      'session_starts_at': DateTime.now().add(const Duration(days: 3)).toIso8601String(),
      'event_id': 'e1',
      'order_status': order,
      'fee_paisa': fee,
      'fee_mode': 'per_member',
    });
    final now = DateTime.now();
    expect(entry().stage(now), 'applied');
    expect(entry(status: 'approved').stage(now), 'pay_now');
    expect(entry(status: 'approved').totalFee, 450000);
    expect(entry(status: 'approved', order: 'approved').stage(now), 'paid');
    expect(entry(status: 'rejected').stage(now), 'declined');
    expect(entry(status: 'approved', fee: 0).stage(now), 'paid');
  });
}
