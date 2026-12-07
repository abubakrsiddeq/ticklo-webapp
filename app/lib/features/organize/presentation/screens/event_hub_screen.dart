import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/appear.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/skeleton.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';
import 'package:ticklo/features/organize/domain/event_stats.dart';
import 'package:ticklo/features/organize/domain/org_logic.dart';
import 'package:ticklo/features/organize/presentation/widgets/event_switcher_sheet.dart';
import 'package:ticklo/features/organize/presentation/widgets/event_widgets.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_widgets.dart';

/// Inside an event (D-096, D-133; designs 86 and 87): one clear next step for
/// the event's stage, live numbers, and every page of the event in groups.
class EventHubScreen extends ConsumerStatefulWidget {
  const EventHubScreen({super.key, required this.society, required this.event});
  final String society;
  final String event;

  @override
  ConsumerState<EventHubScreen> createState() => _EventHubScreenState();
}

class _EventHubScreenState extends ConsumerState<EventHubScreen> {
  bool _submitting = false;

  EventKey get _key => (society: widget.society, event: widget.event);

  void _open(String page) => context.push(AppRoutes.orgEvent(widget.society, widget.event, page));

  Future<void> _refresh() async {
    ref
      ..invalidate(orgEventProvider(_key))
      ..invalidate(eventHubProvider(_key));
    try {
      await ref.read(eventHubProvider(_key).future);
    } on Object {
      // The screen shows the error itself.
    }
  }

  Future<void> _submit(EventHub h) async {
    setState(() => _submitting = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final res = await ref.read(orgActionsProvider).run('events.submit', [h.org.slug, h.event.id]);
      messenger.showSnackBar(SnackBar(content: Text(res.message ?? 'Sent to TickLO. We email you when it is live.')));
      ref
        ..invalidate(orgEventProvider(_key))
        ..invalidate(orgHomeProvider(widget.society));
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(actionError(e))));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.organize);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hub = ref.watch(eventHubProvider(_key));
    final h = hub.value;
    Widget body;
    if (h == null) {
      body = hub.hasError
          ? MessageView(
              icon: hub.error is EventNotFound || hub.error is OrgNotAllowed
                  ? Icons.search_off
                  : Icons.wifi_off_rounded,
              title: switch (hub.error) {
                EventNotFound() => 'Event not found',
                OrgNotAllowed() => 'Not allowed',
                _ => 'Could not load this event',
              },
              body: switch (hub.error) {
                EventNotFound() => 'It may have been renamed or deleted.',
                OrgNotAllowed() => 'Only the society Owner and Members can open this.',
                final e => actionError(e!, fallback: 'Check your connection and try again.'),
              },
              action: FilledButton(onPressed: _refresh, child: const Text('Try again')),
            )
          : const SkeletonList();
    } else {
      body = RefreshIndicator(onRefresh: _refresh, child: _content(h));
    }
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            EventTopBar(
              onBack: _back,
              onSwitch: () => showEventSwitcher(context, society: widget.society, current: widget.event),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }

  Widget _content(EventHub h) {
    final now = DateTime.now();
    final e = h.event;
    final s = h.stats;
    final stage = eventStage(e, now);
    final pending = s.pendingReview;
    final showStats = stage != EventStage.setup && stage != EventStage.review;
    final window = h.scanWindowOpen(now);

    final paymentsStep = pending > 0
        ? NextStepCard(
            tone: StepTone.urgent,
            icon: Icons.hourglass_top_rounded,
            title: '$pending payment${pending == 1 ? '' : 's'} to check',
            body:
                'Students sent money and are waiting for their tickets. Look at each screenshot, then approve or reject it.',
            action: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: context.tokens.danger),
              onPressed: () => _open('payments'),
              child: const Text('Check now'),
            ),
          )
        : null;

    final eventDayCard = window ? _EventDayCard(hub: h, onSetup: () => _open('event-day')) : null;

    final stats = showStats
        ? <Widget>[
            MoneyCard(
              label: 'Money collected',
              paisa: s.moneyPaisa,
              icon: Icons.payments_outlined,
              sub: s.printedCashPaisa > 0
                  ? '${formatPkr(s.collectedPaisa, freeLabel: 'Rs 0')} online + ${formatPkr(s.printedCashPaisa, freeLabel: 'Rs 0')} paper'
                  : '${s.approvedOrders} approved order${s.approvedOrders == 1 ? '' : 's'}',
            ),
            const SizedBox(height: 10),
            TileRow(
              left: StatTile(label: 'Checked in', value: '${s.checkedIn} / ${s.sold}'),
              right: !e.isFestival && s.capacity > 0
                  ? StatTile(
                      label: 'Capacity used',
                      value: '${(s.sold * 100 / s.capacity).round()}%',
                      tone: PillTone.success,
                    )
                  : StatTile(label: 'Tickets sold', value: '${s.sold}'),
            ),
            const SizedBox(height: 10),
            TileRow(
              left: StatTile(
                label: 'To check',
                value: '$pending',
                tone: pending > 0 ? PillTone.danger : null,
                onTap: () => _open('payments'),
              ),
              right: StatTile(label: 'Waiting for payment', value: '${s.awaitingPayment}'),
            ),
            if (s.byType.isNotEmpty) ...[const SizedBox(height: 10), TypeBars(stats: s)],
          ]
        : const <Widget>[];

    final sessions = h.sessions.isNotEmpty ? SessionNumbers(sessions: h.sessions) : null;

    final top = <Widget>[
      ...switch (stage) {
        EventStage.setup => [
          if (e.status == 'rejected') ...[
            NextStepCard(
              tone: StepTone.danger,
              icon: Icons.block,
              eyebrow: 'Sent back by TickLO',
              title: 'Fix this event and send it again',
              body:
                  'Reason: ${e.reviewNote?.trim().isNotEmpty == true ? e.reviewNote!.trim() : 'No reason given.'}\nMake the changes in Setup, then send it for approval again.',
            ),
            const SizedBox(height: 12),
          ],
          _setupStep(h, now),
          if (h.steps != null) ...[
            const SizedBox(height: 12),
            SetupChecklist(steps: h.steps!, onOpen: (x) => _open(x.page)),
          ],
        ],
        EventStage.review => [
          NextStepCard(
            tone: StepTone.info,
            icon: Icons.schedule,
            eyebrow: 'Waiting',
            title: 'TickLO is checking your event',
            body:
                'This usually takes less than a day. We email you as soon as it is live. You can still change details and tickets while you wait.',
            action: OutlinedButton(
              onPressed: () => context.push(AppRoutes.eventDetails(e.id)),
              child: const Text('Preview page'),
            ),
          ),
          if (h.steps != null) ...[
            const SizedBox(height: 12),
            SetupChecklist(steps: h.steps!, onOpen: (x) => _open(x.page)),
          ],
        ],
        EventStage.selling => [
          paymentsStep ??
              NextStepCard(
                icon: Icons.ios_share,
                title: 'Share your event to sell more tickets',
                body: 'Send the link to your WhatsApp groups and post it on Instagram. Payments to check show up here.',
                action: FilledButton.icon(
                  onPressed: () => _open('share'),
                  icon: const Icon(Icons.share, size: 18),
                  label: const Text('Share event'),
                ),
              ),
          const SizedBox(height: 12),
          ...stats,
          if (eventDayCard != null) ...[const SizedBox(height: 12), eventDayCard],
        ],
        EventStage.eventDay => [
          eventDayCard ??
              NextStepCard(
                icon: Icons.flag_outlined,
                eyebrow: 'Event day',
                title: 'Your event is about to start',
                body: 'Add your gate volunteers. They let guests in with the gate scanner on their phone.',
                action: FilledButton(onPressed: () => _open('event-day'), child: const Text('Event day setup')),
              ),
          if (paymentsStep != null) ...[const SizedBox(height: 12), paymentsStep],
          const SizedBox(height: 12),
          ...stats,
        ],
        EventStage.ended => [
          NextStepCard(
            tone: StepTone.info,
            icon: Icons.task_alt,
            eyebrow: 'Event is over',
            title: 'See how it went',
            body: "Money collected, tickets sold and check-ins. Download the report for your society's records.",
            action: FilledButton(onPressed: () => _open('report'), child: const Text('Open report')),
          ),
          if (paymentsStep != null) ...[const SizedBox(height: 12), paymentsStep],
          const SizedBox(height: 12),
          ...stats,
          if (eventDayCard != null) ...[const SizedBox(height: 12), eventDayCard],
        ],
        EventStage.cancelled => [
          NextStepCard(
            tone: StepTone.neutral,
            icon: Icons.block,
            eyebrow: 'Cancelled',
            title: 'This event was cancelled${e.cancelledAt != null ? ' on ${formatDate(e.cancelledAt!)}' : ''}',
            body: [
              if (e.cancelReason?.isNotEmpty ?? false) 'Reason: ${e.cancelReason}',
              'Ticket holders were emailed. Return their money from your payment accounts; see the Report for who paid.',
            ].join('\n'),
          ),
          const SizedBox(height: 12),
          ...stats,
        ],
      },
      if (sessions != null) ...[const SizedBox(height: 12), sessions],
    ];

    final volunteers = h.staff.length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      children: [
        Appear(
          child: EventHero(event: e, societyName: h.org.name, onView: () => context.push(AppRoutes.eventDetails(e.id))),
        ),
        const SizedBox(height: 16),
        Appear(
          index: 1,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: top),
        ),
        const SizedBox(height: 22),
        MenuGroup(
          title: 'Setup',
          rows: [
            MenuRow('Details & poster', icon: Icons.edit_note, onTap: () => _open('details')),
            if (h.showSchedule)
              MenuRow(
                e.isCompetition ? 'Competition' : 'Schedule',
                icon: e.isCompetition ? Icons.emoji_events_outlined : Icons.view_agenda_outlined,
                onTap: () => _open('schedule'),
              ),
            MenuRow(ticketsLabel(e.format), icon: Icons.confirmation_number_outlined, onTap: () => _open('tickets')),
          ],
        ),
        if (e.status != 'draft')
          MenuGroup(
            title: 'Sales',
            rows: [
              MenuRow(
                'Payments',
                icon: Icons.receipt_long_outlined,
                badge: pending > 0 ? '$pending to check' : null,
                onTap: () => _open('payments'),
              ),
              MenuRow(
                'Attendees',
                icon: Icons.people_alt_outlined,
                trailing: '${s.sold}',
                onTap: () => _open('attendees'),
              ),
              MenuRow('Paper tickets', icon: Icons.print_outlined, onTap: () => _open('print')),
              MenuRow('Ambassadors', icon: Icons.campaign_outlined, onTap: () => _open('ambassadors')),
              MenuRow('Promo codes', icon: Icons.sell_outlined, onTap: () => _open('promo')),
            ],
          ),
        if (e.isLive)
          MenuGroup(
            title: 'Event day',
            rows: [
              MenuRow(
                'Gate & desk setup',
                icon: Icons.qr_code_scanner,
                trailing: volunteers > 0 ? '$volunteers volunteer${volunteers == 1 ? '' : 's'}' : null,
                onTap: () => _open('event-day'),
              ),
              MenuRow('Share event', icon: Icons.ios_share, onTap: () => _open('share')),
            ],
          ),
        MenuGroup(
          title: 'Report',
          rows: [
            if (e.status != 'draft')
              MenuRow('Sales & attendance report', icon: Icons.insights_outlined, onTap: () => _open('report')),
            MenuRow('History & decisions', icon: Icons.history, onTap: () => _open('history')),
          ],
        ),
        MenuGroup(
          title: 'Actions',
          rows: [
            MenuRow('Duplicate event', icon: Icons.copy_all_outlined, onTap: () => _open('actions')),
            if (e.isLive && h.org.isOwner)
              MenuRow('Cancel event', icon: Icons.cancel_outlined, danger: true, onTap: () => _open('actions')),
            if (e.isDraft)
              MenuRow('Delete draft', icon: Icons.delete_outline, danger: true, onTap: () => _open('actions')),
          ],
        ),
        if (e.isLive && !h.org.isOwner)
          Text(
            'Need to cancel this event? Only the society Owner can do that.',
            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
        const SizedBox(height: 8),
        HelpCard(societyName: h.org.name),
      ],
    );
  }

  Widget _setupStep(EventHub h, DateTime now) {
    final e = h.event;
    if (!e.startsAt.isAfter(now)) {
      return NextStepCard(
        icon: Icons.rocket_launch_outlined,
        title: 'Change the date first',
        body:
            'The start time has passed, so TickLO cannot approve it. Nobody can buy tickets until the event is approved.',
        action: FilledButton(onPressed: () => _open('details'), child: const Text('Do this now')),
      );
    }
    SetupStep? next;
    for (final x in h.steps ?? const <SetupStep>[]) {
      if (!x.done && !x.optional && x.key != 'submit') {
        next = x;
        break;
      }
    }
    if (next != null) {
      final step = next;
      return NextStepCard(
        icon: Icons.rocket_launch_outlined,
        title: step.label,
        body: '${step.detail}. Nobody can buy tickets until the event is approved by TickLO.',
        action: FilledButton(onPressed: () => _open(step.page), child: const Text('Do this now')),
      );
    }
    return NextStepCard(
      icon: Icons.rocket_launch_outlined,
      title: 'All set! Send it to TickLO',
      body: 'TickLO checks every event before it goes live, usually within a day. We email you when it is live.',
      action: FilledButton(
        onPressed: _submitting ? null : () => _submit(h),
        child: Text(_submitting ? 'Sending…' : 'Send for approval'),
      ),
    );
  }
}

/// D-086: gate scanner and paper desk for this event, until gate access ends.
class _EventDayCard extends StatelessWidget {
  const _EventDayCard({required this.hub, required this.onSetup});
  final EventHub hub;
  final VoidCallback onSetup;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final e = hub.event;
    return TCard(
      color: t.night,
      borderColor: t.night,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.qr_code_scanner, color: t.nightAccent),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Event day', style: context.text.titleMedium?.copyWith(color: t.onNight)),
              ),
              Pill('${hub.stats.checkedIn} in', tone: PillTone.brand, dense: true),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Scan tickets at the gate${hub.hasPrinted ? ' and sell paper tickets at the desk' : ''}. Gate access ends 6 hours after the event.',
            style: context.text.bodySmall?.copyWith(color: t.onNight.withValues(alpha: 0.8)),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => context.push(AppRoutes.scanDoors(e.id)),
                  icon: const Icon(Icons.qr_code_scanner, size: 18),
                  label: const Text('Open gate'),
                ),
              ),
              if (hub.hasPrinted) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: t.warning, foregroundColor: Colors.white),
                    onPressed: () => context.push(AppRoutes.desk(e.id)),
                    icon: const Icon(Icons.point_of_sale, size: 18),
                    label: const Text('Open desk'),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: t.nightAccent),
            onPressed: onSetup,
            child: Text(hub.staff.isEmpty ? 'Add gate volunteers' : 'Gate volunteers (${hub.staff.length})'),
          ),
        ],
      ),
    );
  }
}
