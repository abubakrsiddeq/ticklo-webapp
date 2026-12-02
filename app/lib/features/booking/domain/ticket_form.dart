import 'package:ticklo/core/utils/pk_formats.dart';
import 'package:ticklo/core/utils/validators.dart';
import 'package:ticklo/features/booking/domain/form_field_def.dart';

// Ticket forms (D-064, D-069), mirroring web/lib/registration-form.ts. The app checks
// answers for friendly messages; Postgres (validate_form_answers) checks them again.

/// A text answer, or a list for checkbox questions.
typedef Answers = Map<String, Object>;

/// The event's ticket form: `events.ticket_form`, or the older name / university
/// settings when there is none (web: ticketFieldsOf + legacyTicketFields).
List<FormFieldDef> ticketFieldsOf(Object? ticketForm, {String? names, String? university}) {
  if (ticketForm is List && ticketForm.isNotEmpty) {
    return [for (final f in ticketForm) FormFieldDef.fromJson(f as Map<String, dynamic>)];
  }
  return [
    FormFieldDef.builtinField('name', 'short_text', 'Name of the person', names),
    FormFieldDef.builtinField('university', 'short_text', 'University', university),
    FormFieldDef.builtinField('phone', 'phone', 'Mobile number', 'off'),
    FormFieldDef.builtinField('email', 'email', 'Email', 'off'),
    FormFieldDef.builtinField('roll_no', 'short_text', 'Roll / student ID', 'off'),
  ];
}

/// A session's older settings as a form (web: legacyTicketFields with questions).
List<FormFieldDef> legacySessionFields({String? names, String? university, Object? questions}) {
  final qs = questions is List ? questions.whereType<Map<String, dynamic>>() : const <Map<String, dynamic>>[];
  return [
    ...ticketFieldsOf(null, names: names, university: university),
    for (final q in qs)
      FormFieldDef(
        id: q['id'] as String? ?? '',
        type: q['type'] == 'text' ? 'short_text' : (q['type'] as String? ?? 'short_text'),
        label: q['label'] as String? ?? '',
        required: q['required'] == true,
        hidden: false,
        options: q['type'] == 'select' ? [for (final o in q['options'] as List? ?? const []) '$o'] : const [],
      ),
  ];
}

int _rank(FormFieldDef? f) => f == null || f.hidden ? 0 : (f.required ? 2 : 1);

/// The strictest version of each built-in detail across several forms, visible
/// ones only (web: mergeBuiltins). A pass asks what its strictest session asks.
List<FormFieldDef> mergeBuiltins(List<List<FormFieldDef>> lists) => [
  for (final id in FormFieldDef.builtinIds)
    ?() {
      FormFieldDef? best;
      for (final list in lists) {
        for (final f in list.where((f) => f.id == id)) {
          if (_rank(f) > _rank(best)) best = f;
        }
      }
      return best == null || best.hidden ? null : best;
    }(),
];

/// The built-in details asked on each ticket, in the website's order, visible ones only
/// (web: mergeBuiltins with the event's one form).
List<FormFieldDef> builtinFieldsOf(List<FormFieldDef> fields) => [
  for (final id in FormFieldDef.builtinIds)
    for (final f in fields.where((f) => f.id == id).take(1))
      if (!f.hidden) f,
];

/// The organizer's own questions (not built-in, not hidden).
List<FormFieldDef> customFieldsOf(List<FormFieldDef> fields) =>
    fields.where((f) => !f.builtin && !f.isBuiltinId && !f.hidden).toList();

bool isShown(FormFieldDef f, Answers answers) {
  if (f.hidden) return false;
  if (f.showIfField == null) return true;
  final v = answers[f.showIfField];
  return v is List ? v.contains(f.showIfEquals) : v == f.showIfEquals;
}

bool _isRealDate(String v) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(v);
  if (m == null) return false;
  final y = int.parse(m.group(1)!), mo = int.parse(m.group(2)!), d = int.parse(m.group(3)!);
  final dt = DateTime.utc(y, mo, d);
  return y >= 1900 && y <= 2100 && dt.year == y && dt.month == mo && dt.day == d;
}

/// Field errors for one set of answers (web: checkAnswers).
Map<String, String> checkAnswers(List<FormFieldDef> fields, Answers answers) {
  final e = <String, String>{};
  for (final f in fields) {
    if (!isShown(f, answers)) continue;
    final raw = answers[f.id];
    if (f.type == 'multi') {
      final list = raw is List ? raw.map((x) => '$x'.trim()).where((x) => x.isNotEmpty).toList() : <String>[];
      if (list.isEmpty) {
        if (f.required) e[f.id] = 'Choose at least one';
      } else if (list.any((x) => !f.options.contains(x))) {
        e[f.id] = 'Choose from the list';
      }
      continue;
    }
    final v = (raw is String ? raw : '').trim();
    if (v.isEmpty) {
      if (f.required) e[f.id] = 'Required';
      continue;
    }
    if (hasControlChars(v)) {
      e[f.id] = 'Remove the special characters';
      continue;
    }
    final max = switch (f.id) {
      'name' => 80,
      'roll_no' => 40,
      'university' => 120,
      _ =>
        f.type == 'long_text'
            ? (f.max?.toInt() ?? 2000).clamp(0, 2000)
            : f.type == 'short_text'
            ? (f.max?.toInt() ?? 200).clamp(0, 300)
            : 300,
    };
    final isText = f.type == 'short_text' || f.type == 'long_text';
    if (isText && v.length > max) {
      e[f.id] = 'At most $max characters';
    } else if (isText && f.min != null && f.min! > 0 && v.length < f.min!) {
      e[f.id] = 'At least ${f.min} characters';
    }
    if (f.id == 'name') {
      final problem = personNameProblem(v, max: 80);
      if (problem != null) e[f.id] = problem;
    }
    if (f.id == 'roll_no' && !RegExp(r'^[\p{L}\p{N}][\p{L}\p{N} ./_-]*$', unicode: true).hasMatch(v)) {
      e[f.id] = 'Letters, numbers, - / . only';
    }
    if (f.id == 'university' && !RegExp(r'\p{L}', unicode: true).hasMatch(v)) e[f.id] = 'Enter the university name';
    switch (f.type) {
      case 'number':
        final n = num.tryParse(v);
        if (!RegExp(r'^-?\d{1,12}(\.\d{1,4})?$').hasMatch(v) || n == null) {
          e[f.id] = 'Enter a number';
        } else if ((f.min != null && n < f.min!) || (f.max != null && n > f.max!)) {
          e[f.id] = 'Between ${f.min ?? '…'} and ${f.max ?? '…'}';
        }
      case 'email':
        if (!isEmail(v, max: 120)) e[f.id] = 'Enter a valid email, e.g. name@gmail.com';
      case 'phone':
        if (normalizePhone(v) == null) e[f.id] = pkPhoneHint;
      case 'cnic':
        if (normalizeCnic(v) == null) e[f.id] = pkCnicHint;
      case 'url':
        if (!isWebLink(normalizeLink(v))) e[f.id] = 'Enter a full link, e.g. https://github.com/yourname';
      case 'date':
        if (!_isRealDate(v)) e[f.id] = 'Pick a valid date';
      case 'select':
        if (!f.options.contains(v)) e[f.id] = 'Choose from the list';
      case 'yes_no':
        if (v != 'yes' && v != 'no') e[f.id] = 'Choose Yes or No';
      case 'file':
        e[f.id] = 'Upload files on the website';
    }
  }
  return e;
}

String _clean(FormFieldDef f, String v) {
  final t = v.trim();
  return switch (f.type) {
    'phone' => normalizePhone(t) ?? t,
    'cnic' => normalizeCnic(t) ?? t,
    'email' => t.toLowerCase(),
    'url' => normalizeLink(t),
    _ => t,
  };
}

/// What is sent for the shown, filled-in answers (web: teamPayload).
Map<String, Object> answersPayload(List<FormFieldDef> fields, Answers answers) {
  final out = <String, Object>{};
  for (final f in fields) {
    if (!isShown(f, answers)) continue;
    final v = answers[f.id];
    if (v == null || (v is String && v.trim().isEmpty) || (v is List && v.isEmpty)) continue;
    out[f.id] = v is String ? _clean(f, v) : v;
  }
  return out;
}
