import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:ticklo/core/theme/app_theme.dart';

/// Small "Copy" button that turns into "Copied" for a moment.
class CopyChip extends StatefulWidget {
  const CopyChip({super.key, required this.value, this.label = 'Copy', this.filled = false});

  final String value;
  final String label;
  final bool filled;

  @override
  State<CopyChip> createState() => _CopyChipState();
}

class _CopyChipState extends State<CopyChip> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.value));
    await HapticFeedback.selectionClick();
    if (!mounted) return;
    setState(() => _copied = true);
    await Future<void>.delayed(const Duration(milliseconds: 1600));
    if (mounted) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final filled = widget.filled && !_copied;
    return Semantics(
      button: true,
      label: '${widget.label} ${widget.value}',
      child: Material(
        color: filled ? scheme.primary : (_copied ? context.tokens.successContainer : context.tokens.surfaceLow),
        shape: StadiumBorder(side: BorderSide(color: filled ? scheme.primary : scheme.outlineVariant)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: _copy,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: filled ? 16 : 12, vertical: filled ? 10 : 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_copied) ...[Icon(Icons.check, size: 14, color: context.tokens.success), const SizedBox(width: 4)],
                Text(
                  _copied ? 'Copied' : widget.label,
                  style: context.text.labelMedium?.copyWith(
                    color: filled ? scheme.onPrimary : (_copied ? context.tokens.success : scheme.onSurface),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
