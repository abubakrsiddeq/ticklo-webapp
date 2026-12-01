import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/env.dart';
import '../../core/format.dart';
import '../../core/widgets.dart';
import 'event.dart';
import 'events_repository.dart';

/// EVT-03: event page with ticket types. Booking opens the website for now,
/// until payment proof upload works from the app (D-100).
class EventScreen extends ConsumerWidget {
  const EventScreen({super.key, required this.eventId});
  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final details = ref.watch(eventDetailsProvider(eventId));
    return Scaffold(
      body: details.when(
        data: (d) => d == null
            ? Scaffold(
                appBar: AppBar(),
                body: const MessageView(
                  icon: Icons.search_off,
                  title: 'Event not found',
                  body: 'It may have been removed or is not public.',
                ),
              )
            : _EventView(details: d),
        loading: () => Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator())),
        error: (e, _) => Scaffold(
          appBar: AppBar(),
          body: MessageView(
            icon: Icons.wifi_off_outlined,
            title: 'Could not load this event',
            body: 'Check your internet connection and try again.',
            action: OutlinedButton(
              onPressed: () => ref.invalidate(eventDetailsProvider(eventId)),
              child: const Text('Try again'),
            ),
          ),
        ),
      ),
    );
  }
}

class _EventView extends StatelessWidget {
  const _EventView({required this.details});
  final EventDetails details;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final e = details.event;
    final uni = e.society.university?.label;
    final canBook = !e.isCancelled && details.ticketTypes.any((t) => !t.soldOut);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: MediaQuery.sizeOf(context).width * 10 / 16,
            flexibleSpace: FlexibleSpaceBar(background: Poster(url: e.posterUrl, name: e.name)),
            leading: Padding(
              padding: const EdgeInsets.all(8),
              child: CircleAvatar(
                backgroundColor: Colors.black45,
                child: BackButton(color: Colors.white, onPressed: () => Navigator.of(context).maybePop()),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 120),
            sliver: SliverList.list(
              children: [
                if (e.isCancelled) ...[
                  const ErrorBox(message: 'This event has been cancelled.'),
                  const SizedBox(height: 16),
                ],
                Text(e.name, style: theme.textTheme.headlineSmall),
                const SizedBox(height: 6),
                Text(
                  [e.society.name, ?uni].join(' · '),
                  style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                _InfoRow(icon: Icons.schedule, text: formatEventRange(e.startsAt, e.endsAt)),
                if (e.venue?.isNotEmpty == true) _InfoRow(icon: Icons.place_outlined, text: e.venue!),
                const SizedBox(height: 24),
                Text('Tickets', style: theme.textTheme.titleLarge),
                const SizedBox(height: 12),
                if (details.ticketTypes.isEmpty)
                  Text('Tickets are not on sale yet.', style: theme.textTheme.bodyMedium)
                else
                  for (final t in details.ticketTypes) ...[
                    _TicketTypeTile(type: t),
                    const SizedBox(height: 10),
                  ],
                if (details.description?.trim().isNotEmpty == true) ...[
                  const SizedBox(height: 16),
                  Text('About', style: theme.textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Text(details.description!.trim(), style: theme.textTheme.bodyLarge?.copyWith(height: 1.5)),
                ],
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: canBook
                ? () => launchUrl(Env.site(e.webPath), mode: LaunchMode.externalApplication)
                : null,
            icon: const Icon(Icons.open_in_new, size: 20),
            label: Text(e.isCancelled ? 'Cancelled' : (canBook ? 'Book on the TickLO website' : 'Sold out')),
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

class _TicketTypeTile extends StatelessWidget {
  const _TicketTypeTile({required this.type});
  final TicketType type;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(type.name, style: theme.textTheme.titleMedium),
                  if (type.description?.trim().isNotEmpty == true) ...[
                    const SizedBox(height: 2),
                    Text(
                      type.description!.trim(),
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(formatPkr(type.pricePaisa, freeLabel: 'Free'), style: theme.textTheme.titleMedium),
                if (type.soldOut)
                  Text('Sold out', style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.error))
                else if (type.remaining <= 10)
                  Text('${type.remaining} left', style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.primary)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
