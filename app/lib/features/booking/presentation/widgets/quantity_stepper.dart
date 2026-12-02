import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:ticklo/core/theme/app_theme.dart';

/// − 2 + for one ticket type: outlined minus, green plus.
class QuantityStepper extends StatelessWidget {
  const QuantityStepper({
    super.key,
    required this.value,
    required this.label,
    required this.onMinus,
    required this.onPlus,
  });

  final int value;

  /// For screen readers, e.g. the ticket type's name.
  final String label;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    Widget circle(IconData icon, VoidCallback? onTap, {required bool filled, required String tip}) => Tooltip(
      message: tip,
      child: Material(
        color: filled ? (onTap == null ? scheme.surfaceContainerHigh : scheme.primary) : context.tokens.card,
        shape: CircleBorder(side: BorderSide(color: filled ? Colors.transparent : scheme.outlineVariant)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap();
                },
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(
              icon,
              size: 20,
              color: filled ? scheme.onPrimary : (onTap == null ? scheme.outline : scheme.onSurface),
            ),
          ),
        ),
      ),
    );
    return Semantics(
      label: 'Quantity for $label',
      value: '$value',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          circle(Icons.remove, onMinus, filled: false, tip: 'One less'),
          SizedBox(
            width: 36,
            child: Text('$value', textAlign: TextAlign.center, style: context.text.titleMedium),
          ),
          circle(Icons.add, onPlus, filled: true, tip: 'One more'),
        ],
      ),
    );
  }
}
