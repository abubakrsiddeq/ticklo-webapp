import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/events/domain/event_page.dart';
import 'package:ticklo/features/events/domain/event_ticket_type.dart';
import 'package:ticklo/features/events/domain/festival_session.dart';
import 'package:ticklo/features/events/domain/session_summary.dart';
import 'package:ticklo/features/events/domain/waitlist_entry.dart';

/// One ticket type on the event page: price (early bird struck through),
/// limits, seats left, sale window, what it opens, and the waitlist when it
/// is sold out.
class TicketTypeCard extends StatelessWidget {
  const TicketTypeCard({
    super.key,
    required this.page,
    required this.type,
    required this.onWaitlist,
    required this.onLeaveWaitlist,
    required this.onBookOffer,
  });

  final EventPage page;
  final EventTicketType type;
  final VoidCallback onWaitlist;
  final ValueChanged<WaitlistEntry> onLeaveWaitlist;
  final VoidCallback onBookOffer;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final t = type;
    final sale = page.saleOf(t, now);
    final live = page.event.status == 'published' && !page.paused && page.event.endsAt.isAfter(now);
    final available = page.canBuy(t, now) && live;
    final early = t.isEarlyBird(now);
    final opens = page.hasSessions ? page.opensOf(t) : const <FestivalSession>[];
    final waitlist = page.waitlistFor(ticketTypeId: t.id);
    final muted = !available;

    final note = [
      if (early) 'Early bird until ${formatDay(t.earlyUntil!).split(', ').last}',
      if (t.description?.trim().isNotEmpty == true && !early) t.description!.trim(),
      if (!page.event.isFestival) 'Max ${page.maxPerOrder} per order',
    ].join(' · ');

    return TCard(
      color: muted ? context.tokens.surfaceLow : null,
      borderColor: available && early ? context.colors.primary.withValues(alpha: 0.5) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  t.name,
                  style: context.text.titleMedium?.copyWith(color: muted ? context.colors.onSurfaceVariant : null),
                ),
              ),
              const SizedBox(width: 12),
              if (t.soldOut)
                const Pill('Sold out', tone: PillTone.neutral, dense: true)
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatPkr(t.priceNow(now), freeLabel: 'Free'),
                      style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    if (early)
                      Text(
                        formatPkr(t.pricePaisa),
                        style: context.text.bodySmall?.copyWith(
                          decoration: TextDecoration.lineThrough,
                          color: context.colors.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
            ],
          ),
          if (note.isNotEmpty || sale == TicketSale.notStarted) ...[
            const SizedBox(height: 4),
            Text(
              sale == TicketSale.notStarted ? 'Sale opens ${formatDay(t.saleStartsAt!)}' : note,
              style: context.text.bodySmall?.copyWith(
                fontSize: 13,
                color: early && available ? context.colors.primary : context.colors.onSurfaceVariant,
              ),
            ),
          ],
          if (opens.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              t.allSessions
                  ? 'Opens ${opens.length} session${opens.length == 1 ? '' : 's'}: ${opens.take(3).map((s) => s.name).join(', ')}${opens.length > 3 ? '…' : ''}'
                  : opens.map((s) => '${kindEmoji(s.kind)} ${s.name} · ${formatShortDateTime(s.startsAt)}').join('\n'),
              style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
            ),
          ],
          if ((available && t.remaining <= 30) || t.requiresStudentCard) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (available && t.remaining <= 30) Pill('${t.remaining} left', tone: PillTone.warning, dense: true),
                if (t.requiresStudentCard) const Pill('Bring your student card', tone: PillTone.info, dense: true),
              ],
            ),
          ],
          if (t.soldOut && live) ...[
            const SizedBox(height: 12),
            if (waitlist == null)
              OutlinedButton.icon(
                onPressed: onWaitlist,
                icon: const Icon(Icons.hourglass_top_rounded, size: 18),
                label: const Text('Join the waitlist'),
              )
            else if (waitlist.isOffered)
              _OfferBox(entry: waitlist, onBook: onBookOffer)
            else
              Row(
                children: [
                  Expanded(
                    child: Text(
                      "You're #${waitlist.position} in line. We will tell you when a ticket opens up.",
                      style: context.text.bodySmall?.copyWith(fontSize: 13),
                    ),
                  ),
                  TextButton(onPressed: () => onLeaveWaitlist(waitlist), child: const Text('Leave')),
                ],
              ),
          ],
        ],
      ),
    );
  }
}

class _OfferBox extends StatelessWidget {
  const _OfferBox({required this.entry, required this.onBook});
  final WaitlistEntry entry;
  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: context.tokens.successContainer, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('A ticket is held for you', style: context.text.titleSmall?.copyWith(color: context.tokens.success)),
          Text(
            'Book it before ${formatTime(entry.offerExpiresAt!)} or it goes to the next person.',
            style: context.text.bodySmall?.copyWith(fontSize: 13),
          ),
          const SizedBox(height: 10),
          FilledButton(onPressed: onBook, child: const Text('Book now')),
        ],
      ),
    );
  }
}
