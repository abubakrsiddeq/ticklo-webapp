import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/admin/data/admin_repository.dart';
import 'package:ticklo/features/admin/presentation/admin_widgets.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_widgets.dart';

/// ADM-09 Admin home (design 114): what needs attention, this week's numbers
/// and the events of today and tomorrow, with the admin sections on top.
class AdminHomeScreen extends ConsumerWidget {
  const AdminHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AdminGate(
    title: 'TickLO admin',
    builder: (context) {
      final async = ref.watch(adminHomeProvider);
      void open(String page) => context.push(AppRoutes.adminPage(page));
      return Scaffold(
        appBar: const TAppBar(title: 'TickLO admin', center: true),
        body: AdminBody(
          value: async,
          onRefresh: () async {
            ref.invalidate(adminHomeProvider);
            await ref.read(adminHomeProvider.future);
          },
          builder: (h) {
            final o = h.overview;
            final now = DateTime.now();
            final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
            final pkt = now.toUtc().add(const Duration(hours: 5));
            bool isToday(DateTime d) {
              final x = d.toUtc().add(const Duration(hours: 5));
              return x.year == pkt.year && x.month == pkt.month && x.day == pkt.day;
            }

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: [
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final (page, label, icon) in adminSections.skip(1))
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChip(
                            avatar: Icon(icon, size: 18),
                            label: Text(label),
                            onPressed: () => open(page),
                          ),
                        ),
                    ],
                  ),
                ),
                const AdminSection('Needs attention'),
                Row(
                  children: [
                    Expanded(
                      child: StatTile(
                        label: 'Waiting approvals',
                        value: '${o.waiting}',
                        sub: '${o.pendingSocieties} societies · ${o.pendingEvents} events',
                        tone: o.waiting > 0 ? PillTone.warning : null,
                        onTap: () => open('approvals'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: StatTile(
                        label: 'Open disputes',
                        value: '${o.openDisputes}',
                        tone: o.openDisputes > 0 ? PillTone.danger : null,
                        onTap: () => open('fraud'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: StatTile(
                        label: 'Possible duplicates',
                        value: '${o.duplicateFlags}',
                        tone: o.duplicateFlags > 0 ? PillTone.warning : null,
                        onTap: () => open('fraud'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: StatTile(
                        label: 'Deletion requests',
                        value: '${h.deletions.length}',
                        tone: h.deletions.isNotEmpty ? PillTone.warning : null,
                        onTap: () => context.push('${AppRoutes.adminPage('directory')}?tab=users&filter=deletion'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                StatTile(
                  label: 'Failed emails (7 days)',
                  value: '${o.failedEmails7d}',
                  sub: h.failedEmails.isEmpty ? 'Nothing failed' : 'Latest: ${h.failedEmails.first.to}',
                  tone: o.failedEmails7d > 0 ? PillTone.danger : null,
                  onTap: () => context.push('${AppRoutes.adminPage('more')}?section=emails'),
                ),
                const AdminSection('This week'),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(color: context.tokens.night, borderRadius: BorderRadius.circular(24)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Money to societies',
                        style: context.text.labelMedium?.copyWith(color: context.tokens.onNight.withValues(alpha: 0.8)),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatPkr(o.revenueThisWeekPaisa, freeLabel: 'Rs 0'),
                          style: context.text.displaySmall?.copyWith(
                            color: context.tokens.onNight,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${o.ticketsThisWeek} tickets · ${o.eventsThisWeek} events this week',
                        style: context.text.bodySmall?.copyWith(color: context.tokens.onNight.withValues(alpha: 0.8)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: StatTile(
                        label: 'Upcoming events',
                        value: '${o.liveEvents}',
                        sub: o.pausedEvents > 0 ? '${o.pausedEvents} with sales paused' : null,
                        onTap: () => open('directory?tab=events'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: StatTile(
                        label: 'Societies',
                        value: '${o.societies}',
                        sub: o.suspendedSocieties > 0 ? '${o.suspendedSocieties} suspended' : null,
                        onTap: () => open('directory?tab=societies'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                StatTile(label: 'Users', value: '${o.users}', onTap: () => open('directory')),
                const AdminSection('Events today & tomorrow'),
                if (h.soon.isEmpty)
                  Text('No events today or tomorrow.', style: muted)
                else
                  TCard(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                    child: Column(
                      children: [
                        for (final (i, s) in h.soon.indexed) ...[
                          if (i > 0) const Divider(height: 1),
                          ListTile(
                            onTap: s.event.orgSlug == null
                                ? null
                                : () => context.push(AppRoutes.orgEvent(s.event.orgSlug!, s.event.slug)),
                            leading: Pill(isToday(s.event.startsAt) ? 'Today' : 'Tomorrow', dense: true),
                            title: Text(s.event.name, style: context.text.titleSmall),
                            subtitle: Text(
                              '${s.event.orgName ?? 'Society'} · ${formatTime(s.event.startsAt)}',
                              style: muted,
                            ),
                            trailing: Text('${s.tickets} tickets', style: context.text.labelMedium),
                          ),
                        ],
                      ],
                    ),
                  ),
                if (h.deletions.isNotEmpty) ...[
                  const AdminSection('Account deletion requests'),
                  TCard(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                    child: Column(
                      children: [
                        for (final (i, d) in h.deletions.indexed) ...[
                          if (i > 0) const Divider(height: 1),
                          ListTile(
                            onTap: () => context.push(AppRoutes.adminItem('users', d.id)),
                            title: Text(d.name ?? '-', style: context.text.titleSmall),
                            subtitle: Text('${d.email ?? ''} · ${formatShortDateTime(d.at)}', style: muted),
                            trailing: const Icon(Icons.chevron_right),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                const AdminSection('Recent admin activity'),
                if (h.recent.isEmpty)
                  Text('Nothing yet.', style: muted)
                else
                  for (final a in h.recent)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text('${a.label} · ${a.by} · ${formatShortDateTime(a.createdAt)}', style: muted),
                    ),
              ],
            );
          },
        ),
      );
    },
  );
}
