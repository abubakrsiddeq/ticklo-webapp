import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/features/scanner/domain/scanner_failure.dart';
import 'package:ticklo/features/scanner/presentation/scanner_providers.dart';

/// Event day (D-086): the events this person can let people in at.
/// Selling paper tickets at the desk stays on the website for now.
class EventDayScreen extends ConsumerWidget {
  const EventDayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(scanEventsProvider);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Event day')),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(scanEventsProvider.future),
        child: switch (events) {
          AsyncData(:final value) when value.isEmpty => ListView(
            children: const [
              SizedBox(height: 80),
              MessageView(
                icon: Icons.qr_code_scanner,
                title: 'Nothing for event day yet',
                body:
                    'Ask the organizer to add you as a gate volunteer to let people in. '
                    'Gate access ends 6 hours after an event.',
              ),
            ],
          ),
          AsyncData(:final value) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              Text('Where are you working?', style: theme.textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(
                'Pick your event. Scanning needs internet: every ticket is checked on the TickLO server.',
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              for (final e in value) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(e.name, style: theme.textTheme.titleMedium),
                        Text(
                          '${e.orgName} · ${formatEventRange(e.startsAt, e.endsAt)}',
                          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: () => context.push(AppRoutes.scanDoors(e.id)),
                          icon: const Icon(Icons.qr_code_scanner),
                          label: Text(e.sessionsOnly ? 'Scan at my sessions' : 'At the gate: let people in'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ],
          ),
          AsyncError(:final error) => ListView(
            children: [
              const SizedBox(height: 80),
              MessageView(
                icon: Icons.wifi_off_outlined,
                title: 'Could not load your events',
                body: error is ScannerFailure ? error.message : 'Check your internet and try again.',
                action: OutlinedButton(
                  onPressed: () => ref.invalidate(scanEventsProvider),
                  child: const Text('Try again'),
                ),
              ),
            ],
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }
}
