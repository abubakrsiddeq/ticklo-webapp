import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/settings/app_prefs.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/bottom_action_bar.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';

/// First-time guide for a job (D-086): 3 steps and 3 tips. "How it works"
/// opens it again.
class JobGuideScreen extends ConsumerWidget {
  const JobGuideScreen({super.key, required this.job, required this.eventId});
  final String job;
  final String eventId;

  bool get _gate => job != 'desk';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final steps = _gate
        ? const [
            ('Pick your door', 'Choose the main gate or the exact session door you are standing at.'),
            ('Green means go in', 'Point at their QR code. If the screen turns red, do not let them in.'),
            ('QR not scanning? Find by name', 'Search their name or the last 4 phone digits and tap Let in.'),
          ]
        : const [
            ('Scan the paper ticket', 'Point the camera at the QR printed on the ticket you are selling.'),
            ('Choose how they paid', 'Cash, JazzCash or Easypaisa, or a free pass. The buyer is optional.'),
            ('Hand over the ticket', 'Amber means sold. Entry happens at the gate, never at the desk.'),
          ];
    final tips = _gate
        ? const [
            (Icons.flashlight_on_outlined, "Use the flashlight button if someone's phone screen is cracked or dim."),
            (Icons.badge_outlined, 'Check their university student card whenever a green pass asks for it.'),
            (Icons.undo_rounded, 'Scanned the wrong person? You have 2 minutes to tap Undo.'),
          ]
        : const [
            (Icons.payments_outlined, 'Count the cash before you scan, so every sale matches the money.'),
            (Icons.pin_outlined, 'QR damaged? Type the serial printed on the ticket instead.'),
            (Icons.receipt_long_outlined, 'My sales shows what you sold and the cash you hold.'),
          ];
    return Scaffold(
      appBar: TAppBar(
        closeIcon: true,
        border: false,
        actions: [
          Pill(
            _gate ? 'At the gate · How it works' : 'At the desk · How it works',
            tone: _gate ? PillTone.success : PillTone.warning,
            dense: true,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Text(
            _gate ? 'Ready for the gate in 3 steps' : 'Ready for the desk in 3 steps',
            style: context.text.displaySmall,
          ),
          const SizedBox(height: 8),
          Text(
            'You can reopen this anytime from How it works.',
            style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
          ),
          const SizedBox(height: 18),
          TCard(
            child: Column(
              children: [
                for (final (i, (t, b)) in steps.indexed)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 15,
                          backgroundColor: _gate ? context.colors.primary : context.tokens.warning,
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(t, style: context.text.titleMedium),
                              Text(b, style: context.text.bodySmall?.copyWith(fontSize: 13)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: context.tokens.infoContainer, borderRadius: BorderRadius.circular(18)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('3 quick tips for the crowd', style: context.text.titleSmall),
                const SizedBox(height: 8),
                for (final (icon, t) in tips)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(icon, size: 18),
                        const SizedBox(width: 8),
                        Expanded(child: Text(t, style: context.text.bodySmall?.copyWith(fontSize: 13))),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: eventId == '-'
          ? null
          : BottomActionBar(
              child: FilledButton(
                style: _gate ? null : FilledButton.styleFrom(backgroundColor: context.tokens.warning),
                onPressed: () async {
                  final prefs = ref.read(appPrefsProvider);
                  await prefs.markGuideSeen(job);
                  await prefs.setLastJob(job);
                  if (context.mounted) {
                    context.pushReplacement(_gate ? AppRoutes.scanDoors(eventId) : AppRoutes.desk(eventId));
                  }
                },
                child: Text(_gate ? 'Start scanning' : 'Start selling'),
              ),
            ),
    );
  }
}
