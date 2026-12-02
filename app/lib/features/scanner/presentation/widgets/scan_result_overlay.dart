import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_colors.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/features/scanner/domain/scan_view.dart';

/// Colour of a full-screen result: green lets in, red stops, amber is a desk
/// sale (never entry, D-086).
enum ResultTone { ok, fail, sale }

/// SCN-04: the whole screen turns green (let in), red (stop) or amber (sold at
/// the desk), readable at arm's length. Closes after 2 seconds (draining bar)
/// or on a tap.
class ScanResultOverlay extends StatefulWidget {
  const ScanResultOverlay({super.key, required this.view, required this.onClose, this.tone, this.badge, this.extra});
  final ScanView view;
  final VoidCallback onClose;
  final ResultTone? tone;

  /// Small label above the name, e.g. "ENTRY OK" or "SOLD".
  final String? badge;

  /// One more line under the ticket type (door, serial, price).
  final String? extra;

  @override
  State<ScanResultOverlay> createState() => _ScanResultOverlayState();
}

class _ScanResultOverlayState extends State<ScanResultOverlay> with SingleTickerProviderStateMixin {
  late final _bar = AnimationController(vsync: this, duration: const Duration(seconds: 2))..forward();

  @override
  void dispose() {
    _bar.dispose();
    super.dispose();
  }

  IconData _icon(ScanView v) {
    if (v.ok) return Icons.check_rounded;
    final t = v.title.toLowerCase();
    if (t.startsWith('already')) return Icons.history_rounded;
    if (t.contains('session')) return Icons.door_back_door_outlined;
    if (t.contains('internet') || t.contains('could not')) return Icons.wifi_off_rounded;
    if (t.contains('not sold')) return Icons.point_of_sale_rounded;
    if (t.contains('not allowed')) return Icons.lock_outline_rounded;
    if (t.contains('not valid')) return Icons.event_busy_outlined;
    return Icons.block_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.view;
    final tone = widget.tone ?? (v.ok ? ResultTone.ok : ResultTone.fail);
    final (bg, fg) = switch (tone) {
      ResultTone.ok => (TickloColors.primary, Colors.white),
      ResultTone.fail => (TickloColors.danger, Colors.white),
      ResultTone.sale => (TickloColors.warning, Colors.white),
    };
    final badge = widget.badge ?? (v.ok ? 'ENTRY OK' : null);
    return Positioned.fill(
      child: Semantics(
        liveRegion: true,
        button: true,
        label: [v.title, ?v.name, ?v.subtitle].join('. '),
        child: GestureDetector(
          onTap: widget.onClose,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 160),
            builder: (context, t, child) => Opacity(opacity: t, child: child),
            child: ColoredBox(
              color: bg,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const Spacer(),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0.6, end: 1),
                        duration: const Duration(milliseconds: 320),
                        curve: Curves.easeOutBack,
                        builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
                        child: Container(
                          width: 120,
                          height: 120,
                          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                          child: Icon(_icon(v), size: 64, color: bg),
                        ),
                      ),
                      const SizedBox(height: 22),
                      if (badge != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
                          child: Text(
                            badge,
                            style: context.text.labelMedium?.copyWith(
                              color: bg,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                      const SizedBox(height: 12),
                      Text(
                        v.name ?? v.title,
                        textAlign: TextAlign.center,
                        style: context.text.displaySmall?.copyWith(color: fg),
                      ),
                      if (v.name != null && !v.ok) ...[
                        const SizedBox(height: 4),
                        Text(
                          v.title,
                          textAlign: TextAlign.center,
                          style: context.text.headlineSmall?.copyWith(color: fg),
                        ),
                      ],
                      if (v.ticketType != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          v.ticketType!,
                          textAlign: TextAlign.center,
                          style: context.text.titleLarge?.copyWith(color: fg),
                        ),
                      ],
                      if (widget.extra != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          widget.extra!,
                          textAlign: TextAlign.center,
                          style: monoStyle(size: 14, color: fg.withValues(alpha: 0.9)),
                        ),
                      ],
                      if (v.checkStudentCard) ...[
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.badge_outlined, color: bg),
                              const SizedBox(width: 8),
                              Text(
                                'Check student card',
                                style: context.text.titleMedium?.copyWith(color: bg, fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (v.subtitle != null) ...[
                        const SizedBox(height: 16),
                        Text(
                          v.subtitle!,
                          textAlign: TextAlign.center,
                          style: context.text.titleMedium?.copyWith(color: fg.withValues(alpha: 0.95)),
                        ),
                      ],
                      const Spacer(),
                      Row(
                        children: [
                          Text('Closes automatically', style: context.text.bodySmall?.copyWith(color: fg)),
                          const Spacer(),
                          Text('Tap anywhere to dismiss', style: context.text.bodySmall?.copyWith(color: fg)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      AnimatedBuilder(
                        animation: _bar,
                        builder: (_, _) => ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: 1 - _bar.value,
                            minHeight: 8,
                            color: Colors.white,
                            backgroundColor: Colors.white.withValues(alpha: 0.25),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
