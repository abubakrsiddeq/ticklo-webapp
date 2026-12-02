import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_theme.dart';

/// Bold label above a form field, with an optional action on the right.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.label, {super.key, this.trailing});
  final String label;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(child: Text(label, style: context.text.titleSmall)),
          ?trailing,
        ],
      ),
    );
  }
}
