import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/pk_formats.dart';
import 'package:ticklo/features/booking/domain/form_field_def.dart';

/// One question of an organizer's form, drawn for its type (text, number,
/// choice, yes / no, checkboxes, date, phone, CNIC…) with its label above.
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
    final child = switch (field.type) {
      'select' => DropdownButtonFormField<String>(
        initialValue: field.options.contains(value) ? value as String : null,
        isExpanded: true,
        hint: const Text('Choose one'),
        decoration: InputDecoration(errorText: error),
        items: [for (final o in field.options) DropdownMenuItem(value: o, child: Text(o))],
        onChanged: onChanged,
      ),
      'yes_no' => Row(
        children: [
          for (final (v, label) in [('yes', 'Yes'), ('no', 'No')]) ...[
            if (v == 'no') const SizedBox(width: 10),
            Expanded(
              child: value == v
                  ? FilledButton(onPressed: () => onChanged(null), child: Text(label))
                  : OutlinedButton(onPressed: () => onChanged(v), child: Text(label)),
            ),
          ],
        ],
      ),
      'multi' => _Multi(field: field, value: value, onChanged: onChanged),
      'date' => _DateAnswer(value: value, error: error, onChanged: onChanged),
      _ => _TextAnswer(field: field, value: value, error: error, onChanged: onChanged),
    };
    final inlineError = field.type == 'yes_no' || field.type == 'multi';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(_label, style: context.text.titleSmall),
        if (field.help != null)
          Text(field.help!, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
        const SizedBox(height: 6),
        child,
        if (inlineError && error != null) ...[
          const SizedBox(height: 4),
          Text(error!, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
        ],
      ],
    );
  }
}

class _Multi extends StatelessWidget {
  const _Multi({required this.field, required this.value, required this.onChanged});
  final FormFieldDef field;
  final Object? value;
  final ValueChanged<Object?> onChanged;

  @override
  Widget build(BuildContext context) {
    final selected = value is List ? (value! as List).cast<String>() : const <String>[];
    return Column(
      children: [
        for (final o in field.options)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: context.tokens.card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: selected.contains(o) ? context.colors.primary : context.colors.outlineVariant),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  final on = !selected.contains(o);
                  final next = [...selected.where((x) => x != o), if (on) o];
                  onChanged(next.isEmpty ? null : next);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  child: Row(
                    children: [
                      Icon(
                        selected.contains(o) ? Icons.check_circle : Icons.radio_button_unchecked,
                        size: 20,
                        color: selected.contains(o) ? context.colors.primary : context.colors.outline,
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(o, style: context.text.bodyMedium)),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _DateAnswer extends StatelessWidget {
  const _DateAnswer({required this.value, required this.error, required this.onChanged});
  final Object? value;
  final String? error;
  final ValueChanged<Object?> onChanged;

  @override
  Widget build(BuildContext context) {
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
        decoration: InputDecoration(errorText: error, suffixIcon: const Icon(Icons.calendar_today_outlined)),
        child: Text(
          text.isEmpty ? 'Pick a date' : text,
          style: context.text.bodyLarge?.copyWith(color: text.isEmpty ? context.colors.onSurfaceVariant : null),
        ),
      ),
    );
  }
}

class _TextAnswer extends StatefulWidget {
  const _TextAnswer({required this.field, required this.value, required this.error, required this.onChanged});

  final FormFieldDef field;
  final Object? value;
  final String? error;
  final ValueChanged<Object?> onChanged;

  @override
  State<_TextAnswer> createState() => _TextAnswerState();
}

class _TextAnswerState extends State<_TextAnswer> {
  late final _controller = TextEditingController(text: widget.value is String ? widget.value! as String : '');

  @override
  void didUpdateWidget(covariant _TextAnswer old) {
    super.didUpdateWidget(old);
    // "Same as ticket 1" fills answers from outside.
    final v = widget.value is String ? widget.value! as String : '';
    if (v != _controller.text && (widget.value != old.value)) _controller.text = v;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.field;
    final mono = f.type == 'phone' || f.type == 'cnic';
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
      style: mono ? monoStyle(size: 15, color: context.colors.onSurface) : null,
      decoration: InputDecoration(
        hintText: hint,
        helperText: f.type == 'cnic' && f.help == null ? pkCnicHint : null,
        errorText: widget.error,
      ),
      onChanged: (v) => widget.onChanged(v.isEmpty ? null : v),
    );
  }
}
