import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/poster.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/events/domain/event_summary.dart';

/// "🎟️ Event", "🎪 Festival" or "🏆 Competition".
String formatBadge(EventSummary e) => switch (e.format) {
  'festival' => '🎪 Festival',
  'competition' => '🏆 Competition',
  _ => '🎟️ Event',
};

String _societyLine(EventSummary e) =>
    [e.society.name, if (e.society.university != null) e.society.university!.label].join(' · ');

String _whenWhere(EventSummary e) =>
    [formatWhen(e.startsAt, e.endsAt), if (e.venue?.isNotEmpty == true) e.venue!].join(' · ');

/// Big card with the poster on top ("This week", "Festivals").
class EventCard extends StatelessWidget {
  const EventCard({super.key, required this.event, this.remaining, this.subtitle});

  final EventSummary event;

  /// Tickets left, when known ("12 left").
  final int? remaining;

  /// Replaces the format badge, e.g. "Festival · 14 sessions".
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final e = event;
    final ended = e.endsAt.isBefore(DateTime.now());
    final price = priceFrom(e.prices);
    return TCard(
      padding: EdgeInsets.zero,
      onTap: () => context.push(AppRoutes.eventDetails(e.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 190,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Blurred copy fills the frame; the poster itself stays whole (D-094).
                ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: Poster(url: e.posterUrl, name: e.name),
                ),
                Hero(
                  tag: 'poster-${e.id}',
                  child: Poster(url: e.posterUrl, name: e.name, fit: BoxFit.contain),
                ),
                Positioned(left: 12, top: 12, child: Pill(subtitle ?? formatBadge(e), tone: PillTone.outline)),
                if (e.isCancelled || ended)
                  Positioned(
                    right: 12,
                    top: 12,
                    child: Pill(
                      e.isCancelled ? 'Cancelled' : 'Ended',
                      tone: e.isCancelled ? PillTone.danger : PillTone.neutral,
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _societyLine(e),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.labelMedium?.copyWith(color: context.colors.onSurfaceVariant),
                      ),
                    ),
                    if (e.hasEarlyBird && !e.isCancelled) const Pill('Early bird', tone: PillTone.success, dense: true),
                  ],
                ),
                const SizedBox(height: 6),
                Text(e.name, style: context.text.headlineSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 6),
                Text(
                  _whenWhere(e),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(fontSize: 13, color: context.colors.onSurfaceVariant),
                ),
                if (price.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Divider(),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          e.isCompetition && price.startsWith('From') ? '$price per entry' : price,
                          style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (remaining != null && !e.isCancelled && !ended)
                        Text(
                          remaining! <= 0 ? 'Sold out' : (remaining! <= 30 ? '$remaining left' : ''),
                          style: context.text.labelMedium?.copyWith(
                            color: remaining! <= 0 ? context.colors.error : context.tokens.warning,
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Row card with a small poster on the left ("At your university", results).
class EventRowCard extends StatelessWidget {
  const EventRowCard({super.key, required this.event});
  final EventSummary event;

  @override
  Widget build(BuildContext context) {
    final e = event;
    final ended = e.endsAt.isBefore(DateTime.now());
    final price = priceFrom(e.prices);
    return TCard(
      padding: const EdgeInsets.all(12),
      onTap: () => context.push(AppRoutes.eventDetails(e.id)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 84,
              height: 84,
              child: Hero(
                tag: 'poster-${e.id}',
                child: Poster(url: e.posterUrl, name: e.name, compact: true),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${formatBadge(e).split(' ').first} ${e.society.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.labelSmall?.copyWith(color: context.colors.onSurfaceVariant, fontSize: 12),
                ),
                const SizedBox(height: 3),
                Text(e.name, style: context.text.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 3),
                Text(
                  _whenWhere(e),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    if (price.isNotEmpty)
                      Text(
                        e.isCompetition && !price.startsWith('Free') ? '$price per entry' : price,
                        style: context.text.labelLarge?.copyWith(color: context.colors.primary),
                      ),
                    const Spacer(),
                    if (e.isCancelled)
                      const Pill('Cancelled', tone: PillTone.danger, dense: true)
                    else if (ended)
                      const Pill('Ended', tone: PillTone.neutral, dense: true)
                    else if (e.hasEarlyBird)
                      const Pill('Early bird', tone: PillTone.success, dense: true),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
