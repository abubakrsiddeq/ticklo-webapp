import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/core/settings/app_prefs.dart';
import 'package:ticklo/core/theme/app_theme.dart';

/// The permissions TickLO explains before the phone asks (design 122, D-142).
enum PrimerKind {
  camera(
    Icons.photo_camera_outlined,
    'Allow camera access',
    'TickLO uses your camera to scan QR tickets at the gate and capture your student card. '
        'Tap Continue to allow it.',
  ),
  photos(
    Icons.photo_library_outlined,
    'Allow photos access',
    'Pick your bank, JazzCash, or Easypaisa payment screenshot from your gallery. '
        'Tap Continue to choose a photo.',
  );

  const PrimerKind(this.icon, this.title, this.body);
  final IconData icon;
  final String title;
  final String body;
}

/// Icon, why TickLO needs it, Continue and Not now.
class PrimerCard extends StatelessWidget {
  const PrimerCard({super.key, required this.kind, required this.onContinue, required this.onNotNow, this.dark = false});
  final PrimerKind kind;
  final VoidCallback onContinue;
  final VoidCallback onNotNow;

  /// On the black camera area.
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? Colors.white : context.colors.onSurface;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(color: context.colors.primary.withValues(alpha: 0.14), shape: BoxShape.circle),
          child: Icon(kind.icon, color: dark ? Colors.white : context.colors.primary, size: 28),
        ),
        const SizedBox(height: 12),
        Text(kind.title, textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: fg)),
        const SizedBox(height: 6),
        Text(
          kind.body,
          textAlign: TextAlign.center,
          style: context.text.bodySmall?.copyWith(color: fg.withValues(alpha: 0.8)),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  foregroundColor: dark ? Colors.white : null,
                  side: dark ? const BorderSide(color: Colors.white54) : null,
                ),
                onPressed: onNotNow,
                child: const Text('Not now'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: onContinue,
                child: const Text('Continue'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// True when the person already saw this explainer or taps Continue now.
/// Shown once; "Not now" asks again next time.
Future<bool> askPrimer(BuildContext context, PrimerKind kind) async {
  final prefs = ProviderScope.containerOf(context, listen: false).read(appPrefsProvider);
  if (prefs.primerSeen(kind.name)) return true;
  final ok = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: PrimerCard(
          kind: kind,
          onContinue: () => Navigator.pop(ctx, true),
          onNotNow: () => Navigator.pop(ctx, false),
        ),
      ),
    ),
  );
  if (ok != true) return false;
  await prefs.markPrimerSeen(kind.name);
  return true;
}
