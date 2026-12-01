import 'package:flutter/material.dart';

import 'package:ticklo/features/scanner/domain/scan_view.dart';

/// SCN-04: the whole screen turns green (let in) or red (stop), big enough to
/// read at arm's length. Tap anywhere to close; it also closes by itself.
class ScanResultOverlay extends StatelessWidget {
  const ScanResultOverlay({super.key, required this.view, required this.onClose});
  final ScanView view;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    const white = Colors.white;
    return Positioned.fill(
      child: Semantics(
        liveRegion: true,
        button: true,
        label: [view.title, ?view.name, ?view.subtitle].join('. '),
        child: GestureDetector(
          onTap: onClose,
          child: Container(
            color: view.ok ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
            padding: const EdgeInsets.all(24),
            child: SafeArea(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(view.ok ? Icons.check_circle_outline : Icons.cancel_outlined, size: 112, color: white),
                  const SizedBox(height: 12),
                  Text(
                    view.title,
                    textAlign: TextAlign.center,
                    style: text.displaySmall?.copyWith(color: white, fontWeight: FontWeight.w700),
                  ),
                  if (view.name != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      view.name!,
                      textAlign: TextAlign.center,
                      style: text.headlineMedium?.copyWith(color: white),
                    ),
                  ],
                  if (view.ticketType != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      view.ticketType!,
                      textAlign: TextAlign.center,
                      style: text.titleLarge?.copyWith(color: white.withValues(alpha: 0.9)),
                    ),
                  ],
                  if (view.checkStudentCard) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(color: white, borderRadius: BorderRadius.circular(14)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.badge_outlined, color: Color(0xFF166534)),
                          const SizedBox(width: 8),
                          Text(
                            'Check student card',
                            style: text.titleMedium?.copyWith(
                              color: const Color(0xFF166534),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (view.subtitle != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      view.subtitle!,
                      textAlign: TextAlign.center,
                      style: text.titleMedium?.copyWith(color: white.withValues(alpha: 0.92)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
