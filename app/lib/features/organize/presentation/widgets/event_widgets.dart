import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/images/optimized_image.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/organize/domain/event_stats.dart';
import 'package:ticklo/features/organize/domain/org_event.dart';

/// Status label of an event for organizers.
(String, PillTone) eventStatusPill(OrgEvent e, DateTime now) => switch (e.status) {
  'draft' => ('Draft', PillTone.neutral),
  'pending_review' => ('With TickLO', PillTone.warning),
  'rejected' => ('Sent back', PillTone.danger),
  'cancelled' => ('Cancelled', PillTone.neutral),
  _ when e.endsAt.isBefore(now) => ('Ended', PillTone.neutral),
  _ => ('Live', PillTone.success),
};

/// The navy card on top of an event's screens: poster, status, name, when and where.
class EventHero extends StatelessWidget {
  const EventHero({super.key, required this.event, required this.societyName, this.onView});
  final OrgEvent event;
  final String societyName;
  final VoidCallback? onView;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (label, tone) = eventStatusPill(event, DateTime.now());
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: t.night, borderRadius: BorderRadius.circular(24)),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 64,
              height: 80,
              child: event.posterUrl == null
                  ? ColoredBox(
                      color: t.onNight.withValues(alpha: 0.1),
                      child: Icon(Icons.event_outlined, color: t.onNight.withValues(alpha: 0.7)),
                    )
                  : CachedNetworkImage(
                      imageUrl: optimizedImageUrl(event.posterUrl!, 256),
                      httpHeaders: optimizedImageHeaders,
                      fit: BoxFit.cover,
                      memCacheWidth: 200,
                      errorWidget: (_, _, _) => ColoredBox(color: t.onNight.withValues(alpha: 0.1)),
                    ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Pill(label, tone: tone == PillTone.neutral ? PillTone.night : tone, dense: true),
                    if (event.isFestival) const Pill('Festival', tone: PillTone.night, dense: true),
                    if (event.isCompetition) const Pill('Competition', tone: PillTone.night, dense: true),
                    if (event.visibility == 'link_only') const Pill('Link only', tone: PillTone.night, dense: true),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  event.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleLarge?.copyWith(color: t.onNight),
                ),
                const SizedBox(height: 2),
                Text(
                  [formatEventRange(event.startsAt, event.endsAt), ?event.venue].join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(color: t.onNight.withValues(alpha: 0.8)),
                ),
                if (onView != null) ...[
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: onView,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            event.isLive || event.status == 'cancelled' ? 'View public page' : 'Preview page',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.labelLarge?.copyWith(color: t.nightAccent),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(Icons.arrow_forward, size: 16, color: t.nightAccent),
                      ],
                    ),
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

enum StepTone { brand, urgent, danger, info, neutral }

/// "One clear next step" card on the event overview (NextStep on the website).
class NextStepCard extends StatelessWidget {
  const NextStepCard({
    super.key,
    required this.icon,
    required this.title,
    this.eyebrow,
    this.body,
    this.child,
    this.action,
    this.tone = StepTone.brand,
  });

  final IconData icon;
  final String title;
  final String? eyebrow;
  final String? body;
  final Widget? child;
  final Widget? action;
  final StepTone tone;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (bg, fg, border) = switch (tone) {
      StepTone.brand => (t.successContainer.withValues(alpha: 0.6), t.success, t.success.withValues(alpha: 0.25)),
      StepTone.urgent => (t.dangerContainer, t.danger, t.danger.withValues(alpha: 0.25)),
      StepTone.danger => (t.dangerContainer, t.danger, t.danger.withValues(alpha: 0.35)),
      StepTone.info => (t.infoContainer, t.info, t.info.withValues(alpha: 0.25)),
      StepTone.neutral => (t.surfaceLow, context.colors.onSurfaceVariant, context.colors.outlineVariant),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: fg, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (eyebrow != null)
                      Text(
                        eyebrow!.toUpperCase(),
                        style: context.text.labelSmall?.copyWith(
                          color: fg,
                          letterSpacing: 0.8,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    Text(title, style: context.text.titleMedium?.copyWith(color: tone == StepTone.urgent ? fg : null)),
                    if (body != null) ...[
                      const SizedBox(height: 4),
                      Text(body!, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
                    ],
                    ?child,
                  ],
                ),
              ),
            ],
          ),
          if (action != null) ...[const SizedBox(height: 12), SizedBox(width: double.infinity, child: action)],
        ],
      ),
    );
  }
}

/// Setup checklist (FES-15): done steps ticked, the rest open their page.
class SetupChecklist extends StatelessWidget {
  const SetupChecklist({super.key, required this.steps, required this.onOpen});
  final List<SetupStep> steps;
  final ValueChanged<SetupStep> onOpen;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final done = steps.where((s) => s.done).length;
    return TCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Setup checklist', style: context.text.titleMedium)),
              Text('$done of ${steps.length}', style: context.text.labelMedium?.copyWith(color: t.success)),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: steps.isEmpty ? 0 : done / steps.length,
              minHeight: 6,
              backgroundColor: t.surfaceLow,
              color: t.success,
            ),
          ),
          const SizedBox(height: 6),
          for (final s in steps)
            InkWell(
              onTap: s.key == 'submit' ? null : () => onOpen(s),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Icon(
                      s.done ? Icons.check_circle : Icons.radio_button_unchecked,
                      color: s.done ? t.success : context.colors.outline,
                      size: 22,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(child: Text(s.label, style: context.text.titleSmall)),
                              if (s.optional) ...[const SizedBox(width: 6), const Pill('Optional', dense: true)],
                            ],
                          ),
                          Text(
                            s.detail,
                            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    if (s.key != 'submit') const Icon(Icons.chevron_right, size: 20),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// "Tickets sold by type" bars (design 86).
class TypeBars extends StatelessWidget {
  const TypeBars({super.key, required this.stats});
  final EventStats stats;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Tickets sold by type', style: context.text.titleMedium)),
              if (stats.printedSold > 0)
                Text('${stats.printedSold} paper', style: context.text.labelMedium?.copyWith(color: t.warning)),
            ],
          ),
          const SizedBox(height: 12),
          for (final x in stats.byType) ...[
            Row(
              children: [
                Expanded(
                  child: Text(x.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium),
                ),
                Text(
                  x.quantity > 0 ? '${x.sold} / ${x.quantity}' : '${x.sold}',
                  style: context.text.labelMedium?.copyWith(color: context.colors.onSurfaceVariant),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Stack(
                children: [
                  LinearProgressIndicator(
                    value: x.quantity > 0 ? ((x.sold) / x.quantity).clamp(0, 1).toDouble() : (x.sold > 0 ? 1 : 0),
                    minHeight: 8,
                    backgroundColor: t.surfaceLow,
                    color: t.success,
                  ),
                ],
              ),
            ),
            if (x.printed > 0 || x.held > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  [
                    if (x.printedSold > 0) '${x.printedSold} paper sold',
                    if (x.held > 0) '${x.held} waiting for payment',
                    if (x.checkedIn > 0) '${x.checkedIn} in',
                  ].join(' · '),
                  style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                ),
              ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

/// Per-session numbers (festivals and competitions).
class SessionNumbers extends StatelessWidget {
  const SessionNumbers({super.key, required this.sessions});
  final List<SessionStats> sessions;

  @override
  Widget build(BuildContext context) {
    return TCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Per-session numbers', style: context.text.titleMedium),
          const SizedBox(height: 4),
          for (final (i, s) in sessions.indexed) ...[
            if (i > 0) Divider(height: 1, color: context.colors.outlineVariant.withValues(alpha: 0.6)),
            InkWell(
              onTap: () => context.push(AppRoutes.manageSession(s.id)),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.name, style: context.text.bodyLarge),
                          Text(
                            s.kind == 'competition'
                                ? '${s.teamsPaid} teams${s.teamsPending > 0 ? ' (+${s.teamsPending} waiting)' : ''}'
                                : '${s.tickets} tickets · ${formatShortDateTime(s.startsAt)}',
                            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      s.capacity > 0 ? '${s.checkedIn} / ${s.capacity} in' : '${s.checkedIn} in',
                      style: context.text.titleSmall,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One row of an event menu group.
class MenuRow {
  const MenuRow(this.label, {required this.onTap, this.icon, this.badge, this.trailing, this.danger = false});
  final String label;
  final IconData? icon;
  final VoidCallback onTap;

  /// Red count ("4 to check").
  final String? badge;
  final String? trailing;
  final bool danger;
}

/// A titled group of menu rows (design 87).
class MenuGroup extends StatelessWidget {
  const MenuGroup({super.key, required this.title, required this.rows});
  final String title;
  final List<MenuRow> rows;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(title, style: context.text.titleSmall?.copyWith(color: context.colors.onSurfaceVariant)),
        ),
        Container(
          decoration: BoxDecoration(
            color: t.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: t.cardBorder),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final (i, r) in rows.indexed) ...[
                if (i > 0) Divider(height: 1, indent: 16, color: context.colors.outlineVariant.withValues(alpha: 0.6)),
                InkWell(
                  onTap: r.onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    child: Row(
                      children: [
                        if (r.icon != null) ...[
                          Icon(r.icon, size: 22, color: r.danger ? t.danger : context.colors.primary),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: Text(
                            r.label,
                            style: context.text.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: r.danger ? t.danger : null,
                            ),
                          ),
                        ),
                        if (r.badge != null) Pill(r.badge!, tone: PillTone.danger, dense: true),
                        if (r.trailing != null)
                          Text(
                            r.trailing!,
                            style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                          ),
                        const SizedBox(width: 4),
                        Icon(Icons.chevron_right, size: 20, color: context.colors.onSurfaceVariant),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
      ],
    );
  }
}

/// Top bar inside an event: "All events" and the event switcher (design 86/87).
class EventTopBar extends StatelessWidget {
  const EventTopBar({super.key, required this.onBack, required this.onSwitch, this.title});
  final VoidCallback onBack;
  final VoidCallback onSwitch;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final pill = StadiumBorder(side: BorderSide(color: context.colors.outlineVariant));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Material(
              color: context.tokens.surfaceLow,
              shape: pill,
              child: InkWell(
                customBorder: pill,
                onTap: onBack,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 9, 14, 9),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.arrow_back, size: 18),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          title ?? 'All events',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.labelLarge,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Material(
              color: context.tokens.surfaceLow,
              shape: pill,
              child: InkWell(
                customBorder: pill,
                onTap: onSwitch,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 9, 10, 9),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          'Switch event',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.labelLarge,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.swap_horiz, size: 18),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
