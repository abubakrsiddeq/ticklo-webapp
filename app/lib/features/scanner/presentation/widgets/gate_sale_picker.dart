import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_colors.dart';
import 'package:ticklo/core/theme/app_theme.dart';

/// Payment methods for paper tickets sold at the gate (D-042), same as the web.
const gateSaleMethods = <(String, String)>[('cash', 'Cash'), ('jazzcash', 'JazzCash'), ('easypaisa', 'Easypaisa')];

String gateSaleLabel(String method) {
  for (final (key, label) in gateSaleMethods) {
    if (key == method) return label;
  }
  return method;
}

/// "Gate sale (unmarked paper tickets)": an unsold paper ticket scanned with a
/// method picked is recorded as paid that way. Off by default.
class GateSalePicker extends StatelessWidget {
  const GateSalePicker({super.key, required this.method, required this.onChanged});

  /// null = off
  final String? method;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget chip(String? key, String label) {
      final on = method == key;
      return Expanded(
        child: Material(
          color: on ? TickloColors.primary : const Color(0xFF243447),
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => onChanged(key),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: context.text.labelMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: TickloColors.scannerPanel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Gate sale (unmarked paper tickets)', style: context.text.labelMedium?.copyWith(color: Colors.white)),
          const SizedBox(height: 8),
          Row(
            children: [
              chip(null, 'Off'),
              for (final (key, label) in gateSaleMethods) ...[const SizedBox(width: 6), chip(key, label)],
            ],
          ),
        ],
      ),
    );
  }
}
