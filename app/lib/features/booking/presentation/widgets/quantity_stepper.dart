import 'package:flutter/material.dart';

/// − 2 + for one ticket type.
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
    return Semantics(
      label: 'Quantity for $label',
      value: '$value',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton.outlined(tooltip: 'One less', onPressed: onMinus, icon: const Icon(Icons.remove)),
          SizedBox(
            width: 32,
            child: Text('$value', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          ),
          IconButton.filled(tooltip: 'One more', onPressed: onPlus, icon: const Icon(Icons.add)),
        ],
      ),
    );
  }
}
