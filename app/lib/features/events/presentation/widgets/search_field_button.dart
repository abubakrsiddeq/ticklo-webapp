import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_theme.dart';

/// Looks like a search box; opens the search screen.
class SearchFieldButton extends StatelessWidget {
  const SearchFieldButton({super.key, required this.onTap, this.hint = 'Search events, societies, or campuses'});
  final VoidCallback onTap;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.tokens.surfaceLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: context.colors.outlineVariant),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Icon(Icons.search, color: context.colors.onSurfaceVariant),
              const SizedBox(width: 10),
              Expanded(
                child: Text(hint, style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
              ),
              Icon(Icons.tune_rounded, color: context.colors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
