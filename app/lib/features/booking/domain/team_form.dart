import 'package:ticklo/features/booking/domain/form_field_def.dart';
import 'package:ticklo/features/booking/domain/ticket_form.dart';

/// A competition's registration form (D-068): fields asked for every member
/// and fields asked once for the team. Same shape as RegistrationForm on the web.
class TeamForm {
  const TeamForm({required this.member, required this.team});

  final List<FormFieldDef> member;
  final List<FormFieldDef> team;

  List<FormFieldDef> get visibleMember => member.where((f) => !f.hidden).toList();
  List<FormFieldDef> get visibleTeam => team.where((f) => !f.hidden).toList();

  factory TeamForm.fromJson(Map<String, dynamic> json) {
    List<FormFieldDef> list(Object? v) =>
        v is List ? [for (final f in v) FormFieldDef.fromJson(f as Map<String, dynamic>)] : const [];
    final member = list(json['member']);
    return TeamForm(
      member: member.isEmpty ? [FormFieldDef.builtinField('name', 'short_text', 'Full name', 'required')] : member,
      team: list(json['team']),
    );
  }
}

/// What is sent for a member: built-in keys on the member, the rest in answers
/// (web: memberPayload).
Map<String, Object> memberPayload(List<FormFieldDef> fields, Answers answers) {
  final shown = answersPayload(fields, answers);
  final out = <String, Object>{'answers': <String, Object>{}};
  for (final entry in shown.entries) {
    if (FormFieldDef.builtinIds.contains(entry.key)) {
      out[entry.key] = entry.value;
    } else {
      (out['answers']! as Map<String, Object>)[entry.key] = entry.value;
    }
  }
  out['name'] ??= (answers['name'] as String?)?.trim() ?? '';
  return out;
}

/// A stored member back to flat answers (for "Change members").
Answers memberToAnswers(Map<String, dynamic> m) {
  final a = <String, Object>{
    for (final e in (m['answers'] as Map<String, dynamic>? ?? const {}).entries)
      if (e.value != null) e.key: e.value is List ? (e.value as List).cast<String>() : '${e.value}',
  };
  for (final k in FormFieldDef.builtinIds) {
    if (m[k] is String) a[k] = m[k] as String;
  }
  return a;
}

/// Team name rule (web: teamNameProblem): 2 to 80 characters with a letter or digit.
String? teamNameProblem(String raw) {
  final v = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (v.length < 2) return 'Give your team a name';
  if (v.length > 80) return 'At most 80 characters';
  if (!RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(v)) return 'Use letters or numbers';
  return null;
}

/// Field errors: team name (`team`), member fields (`m{i}-{field}`), team
/// fields (`t-{field}`), and the same person twice (web: checkRegistration).
Map<String, String> checkTeam(TeamForm form, List<Answers> members, Answers team, String? teamName) {
  final errs = <String, String>{};
  if (teamName != null) {
    final p = teamNameProblem(teamName);
    if (p != null) errs['team'] = p;
  }
  for (var i = 0; i < members.length; i++) {
    for (final e in checkAnswers(form.member, members[i]).entries) {
      errs['m$i-${e.key}'] = e.value;
    }
  }
  for (final e in checkAnswers(form.team, team).entries) {
    errs['t-${e.key}'] = e.value;
  }
  // The same person twice: same mobile, email, roll no (same university) or CNIC.
  final seen = <String, int>{};
  for (var i = 0; i < members.length; i++) {
    final p = memberPayload(form.member, members[i]);
    final keys = <String, String>{
      if (p['phone'] is String) 'phone': 'phone:${p['phone']}',
      if (p['email'] is String) 'email': 'email:${p['email']}',
      if (p['roll_no'] is String) 'roll_no': 'roll:${(p['roll_no']! as String).toLowerCase()}:${p['university'] ?? ''}',
      for (final f in form.member.where((f) => f.type == 'cnic'))
        if ((p['answers']! as Map)[f.id] is String) f.id: 'cnic:${(p['answers']! as Map)[f.id]}',
    };
    for (final entry in keys.entries) {
      final first = seen[entry.value];
      if (first != null && first != i) {
        errs['m$i-${entry.key}'] = 'Same as member ${first + 1}';
      } else {
        seen[entry.value] = i;
      }
    }
  }
  return errs;
}
