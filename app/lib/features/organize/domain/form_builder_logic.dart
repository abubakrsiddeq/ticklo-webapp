import 'dart:math';

import 'package:ticklo/features/booking/domain/form_field_def.dart';
import 'package:ticklo/features/booking/domain/ticket_form.dart';

// D-068, D-069, D-099: the organizer's form builder rules, the same as
// web/lib/registration-form.ts (Postgres checks every form again).

/// Field types the builder offers (FIELD_TYPES on the website).
const fieldTypes = <(String, String)>[
  ('short_text', 'Short text'),
  ('long_text', 'Paragraph'),
  ('number', 'Number'),
  ('select', 'Dropdown (one choice)'),
  ('multi', 'Checkboxes (many choices)'),
  ('yes_no', 'Yes / No'),
  ('email', 'Email'),
  ('phone', 'Mobile number'),
  ('cnic', 'CNIC (XXXXX-XXXXXXX-X)'),
  ('url', 'Link (GitHub, portfolio…)'),
  ('date', 'Date'),
  ('file', 'File upload (PDF or image)'),
];

String fieldTypeLabel(String type) =>
    fieldTypes.firstWhere((t) => t.$1 == type, orElse: () => (type, type)).$2;

const maxFields = 25;

final _rand = Random.secure();

/// A new field id like the website's (`f_` and 8 letters or digits).
String newFieldId() {
  const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
  return 'f_${List.generate(8, (_) => chars[_rand.nextInt(chars.length)]).join()}';
}

/// CNIC, gender, religion, address and similar: shown with a privacy note.
bool looksSensitive(String label, String type) =>
    type == 'cnic' ||
    RegExp(r'cnic|nic\b|id card number|gender|religion|address|ghar|blood', caseSensitive: false).hasMatch(label);

/// A ticket form (single and competition events, festival sessions).
List<FormFieldDef> defaultTicketFields() => ticketFieldsOf(null);

/// A competition's registration form before the organizer changes it (DEFAULT_FORM).
const defaultMemberFields = <FormFieldDef>[
  FormFieldDef(id: 'name', type: 'short_text', label: 'Full name', required: true, hidden: false, builtin: true),
  FormFieldDef(id: 'phone', type: 'phone', label: 'Mobile number', required: true, hidden: false, builtin: true),
  FormFieldDef(id: 'university', type: 'short_text', label: 'University', required: true, hidden: false, builtin: true),
  FormFieldDef(id: 'email', type: 'email', label: 'Email', required: false, hidden: false, builtin: true),
  FormFieldDef(id: 'roll_no', type: 'short_text', label: 'Roll / student ID', required: false, hidden: false, builtin: true),
  FormFieldDef(id: 'department', type: 'short_text', label: 'Department / semester', required: false, hidden: true),
];

/// Member and team questions (a competition), or only member questions (a ticket form).
class EditableForm {
  const EditableForm({required this.member, this.team = const []});
  final List<FormFieldDef> member;
  final List<FormFieldDef> team;

  /// A session's saved form, or the default for a competition (asForm).
  factory EditableForm.competition(Object? form) {
    final m = form is Map ? form['member'] : null;
    final t = form is Map ? form['team'] : null;
    List<FormFieldDef> read(Object? v) => [
      for (final x in v is List ? v : const []) FormFieldDef.fromJson(Map<String, dynamic>.from(x as Map)),
    ];
    final member = read(m);
    return EditableForm(member: member.isEmpty ? defaultMemberFields : member, team: read(t));
  }

  Map<String, Object?> toJson() => {
    'member': [for (final f in member) f.toJson()],
    'team': [for (final f in team) f.toJson()],
  };

  EditableForm copyWith({List<FormFieldDef>? member, List<FormFieldDef>? team}) =>
      EditableForm(member: member ?? this.member, team: team ?? this.team);
}

/// Problems with the form itself, before it is sent (checkForm).
String? checkForm(EditableForm form, {required bool ticket}) {
  final all = [...form.member, ...form.team];
  if (all.length > maxFields) return 'A form can have at most $maxFields fields.';
  final ids = <String>{};
  for (final scope in [form.member, form.team]) {
    final seen = <FormFieldDef>[];
    for (final f in scope) {
      if (f.label.trim().isEmpty) return 'Every field needs a label.';
      if (!ids.add(f.id)) return 'Two fields have the same id.';
      if ((f.type == 'select' || f.type == 'multi') && f.options.where((o) => o.trim().isNotEmpty).isEmpty) {
        return '"${f.label}" needs at least one option.';
      }
      if (f.showIfField != null) {
        final target = seen.where((x) => x.id == f.showIfField).firstOrNull;
        if (target == null || !['select', 'multi', 'yes_no'].contains(target.type) || (f.showIfEquals ?? '').isEmpty) {
          return '"${f.label}" can only depend on an earlier choice question.';
        }
      }
      seen.add(f);
    }
  }
  if (!ticket && !form.member.any((f) => f.id == 'name' && f.required && !f.hidden)) {
    return 'Full name is always asked.';
  }
  return null;
}

/// A field with a new type. A built-in detail becomes the organizer's own
/// question (new id), because built-ins fill the ticket's own columns (withType).
FormFieldDef withType(FormFieldDef f, String type, {bool locked = false}) {
  final opts = type == 'select' || type == 'multi' ? (f.options.isNotEmpty ? f.options : ['Option 1']) : <String>[];
  if (!f.builtin) return f.copyWith(type: type, options: opts);
  return FormFieldDef(
    id: newFieldId(),
    type: type,
    label: f.label,
    help: f.help,
    required: locked ? false : f.required,
    hidden: f.hidden,
    options: opts,
  );
}

/// Fields a condition can point at: earlier, visible choice questions.
List<FormFieldDef> choiceSources(List<FormFieldDef> earlier) =>
    earlier.where((x) => ['select', 'multi', 'yes_no'].contains(x.type) && !x.hidden).toList();

/// The answers a condition on [f] can wait for.
List<String> conditionAnswers(FormFieldDef f) => f.type == 'yes_no' ? const ['yes', 'no'] : f.options;

/// Conditions must point at an earlier field: drop the ones that no longer do.
List<FormFieldDef> fixConditions(List<FormFieldDef> list) => [
  for (final (k, f) in list.indexed)
    f.showIfField != null && !list.take(k).any((x) => x.id == f.showIfField) ? f.copyWith(clearShowIf: true) : f,
];

/// Swap a field with its neighbour (`d` is -1 or 1).
List<FormFieldDef> moveField(List<FormFieldDef> list, int i, int d) {
  final j = i + d;
  if (i < 0 || j < 0 || i >= list.length || j >= list.length) return list;
  final next = [...list];
  final t = next[i];
  next[i] = next[j];
  next[j] = t;
  return fixConditions(next);
}

/// Remove a field, and the conditions that waited for it.
List<FormFieldDef> removeField(List<FormFieldDef> list, String id) => [
  for (final f in list)
    if (f.id != id) f.showIfField == id ? f.copyWith(clearShowIf: true) : f,
];

FormFieldDef _on(FormFieldDef f) => f.copyWith(hidden: false, required: true);

/// "Start from" ticket forms (TICKET_TEMPLATES).
final ticketTemplates = <(String, String, List<FormFieldDef> Function())>[
  ('none', "Buyer's name only", defaultTicketFields),
  ('named', 'Name on every ticket', () => [for (final f in defaultTicketFields()) f.id == 'name' ? _on(f) : f]),
  (
    'students',
    'Students (name, university, roll no)',
    () => [
      for (final f in defaultTicketFields()) ['name', 'university', 'roll_no'].contains(f.id) ? _on(f) : f,
    ],
  ),
  (
    'workshop',
    'Workshop',
    () => [
      for (final f in defaultTicketFields())
        ['name', 'university'].contains(f.id) ? _on(f) : (f.id == 'phone' ? f.copyWith(hidden: false) : f),
      FormFieldDef(id: newFieldId(), type: 'yes_no', label: 'Will you bring a laptop?', required: true, hidden: false),
      FormFieldDef(
        id: newFieldId(),
        type: 'select',
        label: 'Your level',
        required: false,
        hidden: false,
        options: const ['Beginner', 'Intermediate', 'Advanced'],
      ),
    ],
  ),
];

/// "Start from" competition forms (FORM_TEMPLATES).
final formTemplates = <(String, String, EditableForm Function())>[
  (
    'hackathon',
    'Hackathon',
    () => EditableForm(
      member: [for (final f in defaultMemberFields) f.id == 'email' ? f.copyWith(required: true) : f],
      team: [
        FormFieldDef(id: newFieldId(), type: 'url', label: 'GitHub / portfolio link', required: false, hidden: false),
        FormFieldDef(
          id: newFieldId(),
          type: 'short_text',
          label: 'Tech stack',
          help: 'e.g. React, Python, Firebase',
          required: false,
          hidden: false,
        ),
        FormFieldDef(id: newFieldId(), type: 'long_text', label: 'Project idea', required: true, hidden: false, max: 1000),
      ],
    ),
  ),
  (
    'mun',
    'MUN',
    () {
      final exp = newFieldId();
      return EditableForm(
        member: [
          ...defaultMemberFields,
          FormFieldDef(
            id: newFieldId(),
            type: 'select',
            label: 'Committee preference',
            required: true,
            hidden: false,
            options: const ['UNSC', 'UNGA', 'UNHRC', 'WHO', 'Crisis'],
          ),
          FormFieldDef(id: newFieldId(), type: 'short_text', label: 'Country preference', required: false, hidden: false),
          FormFieldDef(id: exp, type: 'yes_no', label: 'Have you done MUN before?', required: true, hidden: false),
          FormFieldDef(
            id: newFieldId(),
            type: 'number',
            label: 'How many MUNs?',
            required: false,
            hidden: false,
            min: 1,
            max: 100,
            showIfField: exp,
            showIfEquals: 'yes',
          ),
        ],
      );
    },
  ),
  (
    'sports',
    'Sports',
    () => EditableForm(
      member: [
        ...defaultMemberFields,
        FormFieldDef(id: newFieldId(), type: 'number', label: 'Jersey number', required: false, hidden: false, min: 0, max: 99),
        FormFieldDef(
          id: newFieldId(),
          type: 'select',
          label: 'Position',
          required: false,
          hidden: false,
          options: const ['Goalkeeper', 'Defender', 'Midfielder', 'Forward'],
        ),
      ],
      team: [
        FormFieldDef(id: newFieldId(), type: 'short_text', label: 'Coach / manager name', required: false, hidden: false),
        FormFieldDef(id: newFieldId(), type: 'phone', label: 'Emergency contact', required: true, hidden: false),
      ],
    ),
  ),
  ('basic', 'Quiz / speech (basic)', () => const EditableForm(member: defaultMemberFields)),
];

/// Another competition's form with fresh ids for its own questions, so answers
/// never mix between competitions (copyFrom).
EditableForm copyForm(EditableForm src) {
  final map = <String, String>{};
  List<FormFieldDef> remap(List<FormFieldDef> list) => [
    for (final x in list) x.copyWith(id: x.builtin ? x.id : map.putIfAbsent(x.id, newFieldId)),
  ];
  List<FormFieldDef> fix(List<FormFieldDef> list) => [
    for (final x in list) x.showIfField == null ? x : x.copyWith(showIfField: map[x.showIfField] ?? x.showIfField),
  ];
  return EditableForm(member: fix(remap(src.member)), team: fix(remap(src.team)));
}

/// Off / Optional / Required of a field.
String levelOf(FormFieldDef f) => f.hidden ? 'off' : (f.required ? 'required' : 'optional');

FormFieldDef withLevel(FormFieldDef f, String level) =>
    f.copyWith(hidden: level == 'off', required: level == 'required');
