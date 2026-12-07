import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/field_label.dart';

/// The website's datetime-local value in Pakistan time ("2026-12-12T18:30").
String pktInputValue(DateTime utc) => DateFormat("yyyy-MM-dd'T'HH:mm", 'en_US').format(toPkt(utc));

/// A Pakistan-time date and time as a UTC instant.
DateTime fromPkt(DateTime day, TimeOfDay time) =>
    DateTime.utc(day.year, day.month, day.day, time.hour, time.minute).subtract(const Duration(hours: 5));

/// Rupees as typed for the website ("1500", "1500.5"), from paisa.
String rupeesInput(int? paisa) {
  if (paisa == null) return '';
  final r = paisa / 100;
  return r == r.roundToDouble() ? '${r.round()}' : r.toStringAsFixed(2);
}

/// Date and time in Pakistan time, picked with the phone's own pickers.
class PktDateTimeField extends StatelessWidget {
  const PktDateTimeField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.error,
    this.hint = 'Choose',
    this.optional = false,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final String? error;
  final String hint;

  /// Shows a clear button.
  final bool optional;

  Future<void> _pick(BuildContext context) async {
    final now = toPkt(DateTime.now());
    final start = value == null ? now : toPkt(value!);
    final day = await showDatePicker(
      context: context,
      initialDate: start,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3),
    );
    if (day == null || !context.mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: value == null ? const TimeOfDay(hour: 18, minute: 0) : TimeOfDay(hour: start.hour, minute: start.minute),
    );
    if (time == null) return;
    onChanged(fromPkt(day, time));
  }

  @override
  Widget build(BuildContext context) {
    final border = error != null ? context.colors.error : context.colors.outlineVariant;
    final text = value == null
        ? hint
        : '${DateFormat('d MMM y', 'en_US').format(toPkt(value!))}, ${formatTime(value!)}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FieldLabel(label),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _pick(context),
            child: Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: context.tokens.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodyLarge?.copyWith(
                        color: value == null ? context.colors.onSurfaceVariant : null,
                      ),
                    ),
                  ),
                  if (optional && value != null)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Clear',
                      onPressed: () => onChanged(null),
                      icon: const Icon(Icons.close, size: 18),
                    )
                  else
                    Icon(Icons.calendar_month_outlined, size: 20, color: context.colors.onSurfaceVariant),
                ],
              ),
            ),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(error!, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
            ),
        ],
      ),
    );
  }
}
