import 'package:flutter/material.dart';

/// Payment methods for paper tickets sold at the gate (D-042), same as the web.
const gateSaleMethods = <(String, String)>[('cash', 'Cash'), ('jazzcash', 'JazzCash'), ('easypaisa', 'EasyPaisa')];

String gateSaleLabel(String method) {
  for (final (key, label) in gateSaleMethods) {
    if (key == method) return label;
  }
  return method;
}

/// "Also selling paper tickets here?" An unsold paper ticket scanned with a
/// method picked is recorded as paid that way. Off by default.
class GateSalePicker extends StatelessWidget {
  const GateSalePicker({super.key, required this.method, required this.onChanged});

  /// null = off
  final String? method;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget chip(String? key, String label) =>
        ChoiceChip(label: Text(label), selected: method == key, onSelected: (_) => onChanged(key));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Also selling paper tickets here at the gate? Unsold ones you scan are recorded as paid by:',
          style: text.bodySmall?.copyWith(color: Colors.white70),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [chip(null, 'Off'), for (final (key, label) in gateSaleMethods) chip(key, 'Gate sale: $label')],
        ),
      ],
    );
  }
}
