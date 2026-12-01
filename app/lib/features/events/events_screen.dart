import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/format.dart';
import '../../core/widgets.dart';
import 'event.dart';
import 'events_repository.dart';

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
                      decoration: const InputDecoration(
                        hintText: 'Search events',
                        prefixIcon: Icon(Icons.search),
                      ),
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

class EventCard extends StatelessWidget {
  const EventCard({super.key, required this.event});
  final EventSummary event;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (day, month) = dateBadge(event.startsAt);
    final price = priceFrom(event.prices);
    final uni = event.society.university?.label;

    return Card(
      child: InkWell(
        onTap: () => context.push('/events/${event.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 16 / 10,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Poster(url: event.posterUrl, name: event.name),
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.95),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        children: [
                          Text(day, style: theme.textTheme.titleLarge?.copyWith(color: Colors.black, height: 1)),
                          Text(month, style: theme.textTheme.labelSmall?.copyWith(color: Colors.black54)),
                        ],
                      ),
                    ),
                  ),
                  if (event.isCancelled)
                    Positioned(
                      top: 12,
                      right: 12,
                      child: Chip(
                        label: const Text('Cancelled'),
                        backgroundColor: theme.colorScheme.error,
                        labelStyle: const TextStyle(color: Colors.white),
                        side: BorderSide.none,
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(event.name, style: theme.textTheme.titleLarge, maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Text(
                    [event.society.name, ?uni].join(' · '),
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(Icons.schedule, size: 16, color: theme.colorScheme.onSurfaceVariant),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${formatDate(event.startsAt)}, ${formatTime(event.startsAt)}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                      if (price.isNotEmpty)
                        Text(price, style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.primary)),
                    ],
                  ),
                  if (event.venue?.isNotEmpty == true) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.place_outlined, size: 16, color: theme.colorScheme.onSurfaceVariant),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(event.venue!, style: theme.textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
