import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/ticklo_logo.dart';
import 'package:ticklo/features/events/presentation/events_providers.dart';
import 'package:ticklo/features/events/presentation/widgets/event_card.dart';

/// EVT-01/EVT-02: upcoming public events, soonest first, with search.
class EventsScreen extends ConsumerStatefulWidget {
  const EventsScreen({super.key});

  @override
  ConsumerState<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends ConsumerState<EventsScreen> {
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => ref.read(eventSearchProvider.notifier).set(value));
  }

  @override
  Widget build(BuildContext context) {
    final events = ref.watch(upcomingEventsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => ref.refresh(upcomingEventsProvider.future),
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                sliver: SliverList.list(
                  children: [
                    const Align(alignment: Alignment.centerLeft, child: TickloLogo(height: 30)),
                    const SizedBox(height: 20),
                    Text('Events', style: theme.textTheme.headlineMedium),
                    const SizedBox(height: 4),
                    Text(
                      'TickLO se ticket lo, befikar raho!',
                      style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      onChanged: _onSearch,
                      textInputAction: TextInputAction.search,
                      decoration: const InputDecoration(hintText: 'Search events', prefixIcon: Icon(Icons.search)),
                    ),
                  ],
                ),
              ),
              ...events.when(
                data: (list) => list.isEmpty
                    ? [
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: MessageView(
                            icon: Icons.event_busy_outlined,
                            title: ref.read(eventSearchProvider).isEmpty ? 'No upcoming events yet' : 'No events found',
                            body: 'Pull down to refresh.',
                          ),
                        ),
                      ]
                    : [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          sliver: SliverList.separated(
                            itemCount: list.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 16),
                            itemBuilder: (_, i) => EventCard(event: list[i]),
                          ),
                        ),
                      ],
                loading: () => [
                  const SliverFillRemaining(hasScrollBody: false, child: Center(child: CircularProgressIndicator())),
                ],
                error: (e, _) => [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: MessageView(
                      icon: Icons.wifi_off_outlined,
                      title: 'Could not load events',
                      body: 'Check your internet connection and try again.',
                      action: OutlinedButton(
                        onPressed: () => ref.invalidate(upcomingEventsProvider),
                        child: const Text('Try again'),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
