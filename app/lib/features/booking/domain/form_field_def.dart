/// One question on an organizer's ticket form (D-069), the same shape as
/// FormField in web/lib/registration-form.ts.
class FormFieldDef {
  const FormFieldDef({
    required this.id,
    required this.type,
    required this.label,
    required this.required,
    required this.hidden,
    this.help,
    this.options = const [],
    this.min,
    this.max,
    this.showIfField,
    this.showIfEquals,
    this.builtin = false,
  });

  final String id;

  /// short_text, long_text, number, select, multi, yes_no, email, phone, cnic, url, date or file.
  final String type;
  final String label;
  final bool required;
  final bool hidden;
  final String? help;
  final List<String> options;
  final num? min;
  final num? max;

  /// Only asked when an earlier choice question has this answer.
  final String? showIfField;
  final String? showIfEquals;

  /// name, phone, email, roll_no or university: stored on the ticket itself.
  final bool builtin;

  static const builtinIds = ['name', 'phone', 'email', 'roll_no', 'university'];

  bool get isBuiltinId => builtinIds.contains(id);

  factory FormFieldDef.fromJson(Map<String, dynamic> json) {
    final showIf = json['show_if'];
    return FormFieldDef(
      id: json['id'] as String,
      type: json['type'] as String? ?? 'short_text',
      label: json['label'] as String? ?? '',
      required: json['required'] == true,
      hidden: json['hidden'] == true,
      help: json['help'] as String?,
      options: [for (final o in json['options'] as List<dynamic>? ?? const []) '$o'],
      min: json['min'] as num?,
      max: json['max'] as num?,
      showIfField: showIf is Map<String, dynamic> ? showIf['field'] as String? : null,
      showIfEquals: showIf is Map<String, dynamic> ? showIf['equals'] as String? : null,
      builtin: json['builtin'] == true,
    );
  }

  /// A built-in detail as the website's DEFAULT_TICKET_FIELDS / legacy settings make it.
  factory FormFieldDef.builtinField(String id, String type, String label, String? level) => FormFieldDef(
    id: id,
    type: type,
    label: label,
    builtin: true,
    required: level == 'required',
    hidden: level == null || level == 'off',
  );
}
