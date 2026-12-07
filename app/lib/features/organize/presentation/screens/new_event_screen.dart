import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/bottom_action_bar.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';
import 'package:ticklo/features/organize/presentation/screens/event_details_screen.dart';

/// The kinds of event (EVENT_FORMATS on the website, FES-15).
const eventKinds = <(String, IconData, String, String)>[
  (
    'single',
    Icons.confirmation_number_outlined,
    'Single event',
    'Concert, qawwali, talk, workshop or gala night. One event page and one set of tickets.',
  ),
  (
    'festival',
    Icons.festival_outlined,
    'Festival (sessions inside)',
    'Multi-day fest with concerts, panels and competitions inside, plus all-access passes.',
  ),
  (
    'competition',
    Icons.emoji_events_outlined,
    'Competition',
    'Individual or team registration, custom form questions, shortlisting and results.',
  ),
];

/// ORG-04 step 0 (design 80): what kind of event this is decides the next steps.
class NewEventScreen extends ConsumerStatefulWidget {
  const NewEventScreen({super.key, required this.society});
  final String society;

  @override
  ConsumerState<NewEventScreen> createState() => _NewEventScreenState();
}

class _NewEventScreenState extends ConsumerState<NewEventScreen> {
  String _kind = 'single';

  /// Step 2: the details form for the chosen kind (system back returns here).
  bool _details = false;

  @override
  Widget build(BuildContext context) {
    if (_details) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) setState(() => _details = false);
        },
        child: EventDetailsScreen.create(
          society: widget.society,
          format: _kind,
          onBack: () => setState(() => _details = false),
        ),
      );
    }
    final org = ref.watch(orgProvider(widget.society)).value;
    final t = context.tokens;
    if (org != null && !org.isApproved) {
      return Scaffold(
        appBar: const TAppBar(title: 'New event', center: true, closeIcon: true),
        body: MessageView(
          icon: Icons.hourglass_top_rounded,
          title: org.isSuspended ? 'Society suspended' : 'Waiting for TickLO',
          body: org.isSuspended
              ? 'A suspended society cannot create events. Contact TickLO.'
              : 'You can create events as soon as TickLO approves ${org.name}, usually within 24 hours.',
        ),
      );
    }
    return Scaffold(
      appBar: const TAppBar(title: 'New event', center: true, closeIcon: true),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
        children: [
          Text('What kind of event is this?', style: context.text.headlineMedium),
          const SizedBox(height: 6),
          Text(
            'Pick one to set up the right tickets and tools in about 5 minutes.',
            style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
          ),
          const SizedBox(height: 20),
          for (final (key, icon, title, body) in eventKinds) ...[
            InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: () => setState(() => _kind = key),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _kind == key ? t.successContainer.withValues(alpha: 0.5) : t.card,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: _kind == key ? context.colors.primary : context.colors.outlineVariant,
                    width: _kind == key ? 2 : 1,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: _kind == key ? context.colors.primary : t.surfaceLow,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(icon, color: _kind == key ? Colors.white : context.colors.primary),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: context.text.titleMedium),
                          const SizedBox(height: 4),
                          Text(body, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      _kind == key ? Icons.check_circle_outline : Icons.radio_button_unchecked,
                      color: _kind == key ? context.colors.primary : context.colors.outline,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        child: FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: () => setState(() => _details = true),
          child: const Text('Continue'),
        ),
      ),
    );
  }
}
