import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_theme.dart';

/// Thin green progress line under a step title ("Step 2 of 3").
class StepProgress extends StatelessWidget {
  const StepProgress({super.key, required this.step, required this.total});

  final int step;
  final int total;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: step / total),
        duration: const Duration(milliseconds: 300),
        builder: (_, value, _) => LinearProgressIndicator(
          value: value,
          minHeight: 5,
          backgroundColor: context.colors.surfaceContainerHigh,
          color: context.colors.primary,
        ),
      ),
    );
  }
}
