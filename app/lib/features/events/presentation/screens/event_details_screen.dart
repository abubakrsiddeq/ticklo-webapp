import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/error_box.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/poster.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/events/domain/event_details.dart';
import 'package:ticklo/features/events/presentation/events_providers.dart';
import 'package:ticklo/features/events/presentation/widgets/event_info_row.dart';
import 'package:ticklo/features/events/presentation/widgets/ticket_type_tile.dart';

/// EVT-03: event page with ticket types. Booking opens the website for now,
/// until payment proof upload works from the app (D-100).
class EventDetailsScreen extends ConsumerWidget {
  const EventDetailsScreen({super.key, required this.eventId});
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
        loading: () => Scaffold(
          appBar: AppBar(),
          body: const Center(child: CircularProgressIndicator()),
        ),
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
            flexibleSpace: FlexibleSpaceBar(
              background: Poster(url: e.posterUrl, name: e.name),
            ),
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
                EventInfoRow(icon: Icons.schedule, text: formatEventRange(e.startsAt, e.endsAt)),
                if (e.venue?.isNotEmpty == true) EventInfoRow(icon: Icons.place_outlined, text: e.venue!),
                const SizedBox(height: 24),
                Text('Tickets', style: theme.textTheme.titleLarge),
                const SizedBox(height: 12),
                if (details.ticketTypes.isEmpty)
                  Text('Tickets are not on sale yet.', style: theme.textTheme.bodyMedium)
                else
                  for (final t in details.ticketTypes) ...[TicketTypeTile(type: t), const SizedBox(height: 10)],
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
          // D-105: book in the app (login first). The booking screen sends festivals and
          // file-upload forms to the website.
          child: Consumer(
            builder: (context, ref, _) {
              final loggedIn = ref.watch(currentUserProvider) != null;
              return FilledButton.icon(
                onPressed: canBook ? () => context.push(loggedIn ? AppRoutes.book(e.id) : AppRoutes.login) : null,
                icon: const Icon(Icons.confirmation_number_outlined, size: 20),
                label: Text(
                  e.isCancelled
                      ? 'Cancelled'
                      : !canBook
                      ? 'Sold out'
                      : loggedIn
                      ? 'Book tickets'
                      : 'Log in to book',
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
