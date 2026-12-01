import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:ticklo/core/utils/pk_formats.dart';
import 'package:ticklo/features/booking/domain/form_field_def.dart';

/// One question of an organizer's ticket form, drawn for its type
/// (text, number, choice, yes / no, checkboxes, date, phone, CNIC…).
class FormFieldInput extends StatelessWidget {
  const FormFieldInput({
    super.key,
    required this.field,
    required this.value,
    required this.error,
    required this.onChanged,
  });

  final FormFieldDef field;
  final Object? value;
  final String? error;
  final ValueChanged<Object?> onChanged;

  String get _label => field.required ? field.label : '${field.label} (optional)';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    switch (field.type) {
      case 'select':
        return DropdownButtonFormField<String>(
          initialValue: field.options.contains(value) ? value as String : null,
          isExpanded: true,
          decoration: InputDecoration(labelText: _label, helperText: field.help, errorText: error),
          items: [for (final o in field.options) DropdownMenuItem(value: o, child: Text(o))],
          onChanged: onChanged,
        );
      case 'yes_no':
        return _Labeled(
          label: _label,
          help: field.help,
          error: error,
          child: SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'yes', label: Text('Yes')),
              ButtonSegment(value: 'no', label: Text('No')),
            ],
            emptySelectionAllowed: true,
            showSelectedIcon: false,
            selected: {if (value == 'yes' || value == 'no') value! as String},
            onSelectionChanged: (s) => onChanged(s.isEmpty ? null : s.first),
          ),
        );
      case 'multi':
        final selected = value is List ? (value! as List).cast<String>() : const <String>[];
        return _Labeled(
          label: _label,
          help: field.help,
          error: error,
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final o in field.options)
                FilterChip(
                  label: Text(o),
                  selected: selected.contains(o),
                  onSelected: (on) {
                    final next = [...selected.where((x) => x != o), if (on) o];
                    onChanged(next.isEmpty ? null : next);
                  },
                ),
            ],
          ),
        );
      case 'date':
        final text = value is String ? value! as String : '';
        return InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () async {
            final now = DateTime.now();
            final picked = await showDatePicker(
              context: context,
              firstDate: DateTime(1900),
              lastDate: DateTime(2100),
              initialDate: DateTime.tryParse(text) ?? DateTime(now.year - 20),
            );
            if (picked != null) {
              onChanged(
                '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-'
                '${picked.day.toString().padLeft(2, '0')}',
              );
            }
          },
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: _label,
              helperText: field.help,
              errorText: error,
              suffixIcon: const Icon(Icons.calendar_today_outlined),
            ),
            child: Text(text.isEmpty ? 'Pick a date' : text, style: theme.textTheme.bodyLarge),
          ),
        );
      default:
        return _TextAnswer(field: field, label: _label, value: value, error: error, onChanged: onChanged);
    }
  }
}

class _TextAnswer extends StatefulWidget {
  const _TextAnswer({
    required this.field,
    required this.label,
    required this.value,
    required this.error,
    required this.onChanged,
  });

  final FormFieldDef field;
  final String label;
  final Object? value;
  final String? error;
  final ValueChanged<Object?> onChanged;

  @override
  State<_TextAnswer> createState() => _TextAnswerState();
}

class _TextAnswerState extends State<_TextAnswer> {
  late final _controller = TextEditingController(text: widget.value is String ? widget.value! as String : '');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.field;
    final (keyboard, hint, autofill, formatters) = switch (f.type) {
      'phone' => (TextInputType.phone, '0300 1234567', AutofillHints.telephoneNumber, <TextInputFormatter>[]),
      'email' => (TextInputType.emailAddress, 'name@gmail.com', AutofillHints.email, <TextInputFormatter>[]),
      'number' => (
        const TextInputType.numberWithOptions(signed: true, decimal: true),
        null,
        null,
        <TextInputFormatter>[],
      ),
      'url' => (TextInputType.url, 'https://', null, <TextInputFormatter>[]),
      'cnic' => (
        TextInputType.number,
        '35202-1234567-1',
        null,
        <TextInputFormatter>[FilteringTextInputFormatter.allow(RegExp(r'[\d-]')), LengthLimitingTextInputFormatter(15)],
      ),
      'long_text' => (TextInputType.multiline, null, null, <TextInputFormatter>[]),
      _ => (TextInputType.text, null, f.id == 'name' ? AutofillHints.name : null, <TextInputFormatter>[]),
    };
    return TextField(
      controller: _controller,
      keyboardType: keyboard,
      inputFormatters: formatters,
      autofillHints: autofill == null ? null : [autofill],
      textCapitalization: f.id == 'name' || f.id == 'university' ? TextCapitalization.words : TextCapitalization.none,
      maxLines: f.type == 'long_text' ? 4 : 1,
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: hint,
        helperText: f.help ?? (f.type == 'cnic' ? pkCnicHint : null),
        errorText: widget.error,
      ),
      onChanged: (v) => widget.onChanged(v.isEmpty ? null : v),
    );
  }
}

class _Labeled extends StatelessWidget {
  const _Labeled({required this.label, required this.child, this.help, this.error});
  final String label;
  final String? help;
  final String? error;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.bodyMedium),
        if (help != null)
          Text(help!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 6),
        child,
        if (error != null) ...[
          const SizedBox(height: 4),
          Text(error!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error)),
        ],
      ],
    );
  }
}
