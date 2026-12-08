import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/utils/pk_formats.dart';
import 'package:ticklo/core/widgets/chip_tabs.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/segmented_tabs.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/admin/data/admin_repository.dart';
import 'package:ticklo/features/admin/domain/admin_logic.dart';
import 'package:ticklo/features/admin/presentation/admin_widgets.dart';

/// ADM-06 Directory (design 118): every user, society and event, searchable
/// and filtered, opening the full admin page of each. [tab] and [filter] come
/// from links like /admin/directory?tab=users&filter=deletion.
class AdminDirectoryScreen extends ConsumerStatefulWidget {
  const AdminDirectoryScreen({super.key, this.tab, this.filter, this.initialQuery = ''});
  final String? tab;
  final String? filter;
  final String initialQuery;

  @override
  ConsumerState<AdminDirectoryScreen> createState() => _AdminDirectoryScreenState();
}

class _AdminDirectoryScreenState extends ConsumerState<AdminDirectoryScreen> {
  static const _tabs = ['users', 'societies', 'events'];
  late int _tab = _tabs.indexOf(widget.tab ?? '').clamp(0, 2);
  late final _q = TextEditingController(text: widget.initialQuery);
  late String _query = widget.initialQuery.trim();
  late AdminUserFilter _userFilter = AdminUserFilter.values.firstWhere(
    (f) => _tab == 0 && f.key == widget.filter,
    orElse: () => AdminUserFilter.all,
  );
  late AdminSocietyFilter _orgFilter = AdminSocietyFilter.values.firstWhere(
    (f) => _tab == 1 && f.key == widget.filter,
    orElse: () => AdminSocietyFilter.all,
  );
  late AdminEventFilter _eventFilter = AdminEventFilter.values.firstWhere(
    (f) => _tab == 2 && (f.name == widget.filter || (f == AdminEventFilter.pendingReview && widget.filter == 'pending_review')),
    orElse: () => AdminEventFilter.upcoming,
  );

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _setTab(int i) => setState(() {
    _tab = i;
    _q.clear();
    _query = '';
  });

  @override
  Widget build(BuildContext context) => AdminGate(
    title: 'Directory',
    builder: (context) {
      final (hint, filters, selected) = switch (_tab) {
        0 => (
          'Name, email or phone',
          [for (final f in AdminUserFilter.values) ChipTab(f.label)],
          _userFilter.index,
        ),
        1 => (
          'Society name or link',
          [for (final f in AdminSocietyFilter.values) ChipTab(f.label)],
          _orgFilter.index,
        ),
        _ => (
          'Event name',
          [for (final f in AdminEventFilter.values) ChipTab(f.label)],
          _eventFilter.index,
        ),
      };
      return Scaffold(
        appBar: const TAppBar(title: 'Directory', subtitle: 'Users, societies, events', center: true),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
              child: SegmentedTabs(
                labels: const ['Users', 'Societies', 'Events'],
                selected: _tab,
                onChanged: _setTab,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                controller: _q,
                textInputAction: TextInputAction.search,
                autocorrect: false,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: hint,
                  suffixIcon: _q.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear',
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() {
                            _q.clear();
                            _query = '';
                          }),
                        ),
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (v) => setState(() => _query = v.trim()),
              ),
            ),
            const SizedBox(height: 10),
            ChipTabs(
              tabs: filters,
              selected: selected,
              onChanged: (i) => setState(() {
                switch (_tab) {
                  case 0:
                    _userFilter = AdminUserFilter.values[i];
                  case 1:
                    _orgFilter = AdminSocietyFilter.values[i];
                  default:
                    _eventFilter = AdminEventFilter.values[i];
                }
              }),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: switch (_tab) {
                0 => _UsersList(query: _query, filter: _userFilter),
                1 => _SocietiesList(query: _query, filter: _orgFilter),
                _ => _EventsList(query: _query, filter: _eventFilter),
              },
            ),
          ],
        ),
      );
    },
  );
}

Widget _emptyList(String text) => ListView(
  children: [
    const SizedBox(height: 40),
    MessageView(icon: Icons.search_off, title: text),
  ],
);

class _UsersList extends ConsumerWidget {
  const _UsersList({required this.query, required this.filter});
  final String query;
  final AdminUserFilter filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = adminUsersProvider((query, filter));
    return AdminBody(
      value: ref.watch(p),
      onRefresh: () async {
        ref.invalidate(p);
        await ref.read(p.future);
      },
      builder: (rows) => rows.isEmpty
          ? _emptyList('No users found')
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              itemCount: rows.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final u = rows[i];
                final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
                return TCard(
                  onTap: () => context.push(AppRoutes.adminItem('users', u.id)),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(u.display, style: context.text.titleSmall),
                            Text(
                              [?u.email, if (u.phone != null) formatPhone(u.phone)].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: muted,
                            ),
                            if (u.roles.isNotEmpty)
                              Text(u.roles.join(', '), maxLines: 2, overflow: TextOverflow.ellipsis, style: muted),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                UserStatePill(state: u.state),
                                if (u.isAdmin) const Pill('Admin', dense: true, tone: PillTone.night),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

/// Active, Suspended, Deletion asked or Deleted.
class UserStatePill extends StatelessWidget {
  const UserStatePill({super.key, required this.state});
  final String state;

  @override
  Widget build(BuildContext context) => Pill(
    state,
    dense: true,
    tone: switch (state) {
      'Active' => PillTone.success,
      'Suspended' => PillTone.danger,
      'Deletion asked' => PillTone.warning,
      _ => PillTone.neutral,
    },
  );
}

/// A society's status as a pill.
class SocietyStatusPill extends StatelessWidget {
  const SocietyStatusPill({super.key, required this.status, this.deleted = false});
  final String status;
  final bool deleted;

  @override
  Widget build(BuildContext context) {
    if (deleted) return const Pill('Deleted', dense: true);
    final (label, tone) = switch (status) {
      'approved' => ('Active', PillTone.success),
      'pending' => ('Waiting', PillTone.warning),
      'suspended' => ('Suspended', PillTone.danger),
      'rejected' => ('Rejected', PillTone.danger),
      _ => (status, PillTone.neutral),
    };
    return Pill(label, dense: true, tone: tone);
  }
}

class _SocietiesList extends ConsumerWidget {
  const _SocietiesList({required this.query, required this.filter});
  final String query;
  final AdminSocietyFilter filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = adminSocietiesProvider((query, filter));
    return AdminBody(
      value: ref.watch(p),
      onRefresh: () async {
        ref.invalidate(p);
        await ref.read(p.future);
      },
      builder: (rows) => rows.isEmpty
          ? _emptyList('No societies found')
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              itemCount: rows.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final o = rows[i];
                final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
                return TCard(
                  onTap: () => context.push(AppRoutes.adminItem('societies', o.id)),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(o.name, style: context.text.titleSmall),
                            Text(
                              [
                                ?o.university,
                                'Owner: ${o.owner ?? 'none'}',
                                '${o.events} event${o.events == 1 ? '' : 's'}',
                              ].join(' · '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: muted,
                            ),
                            const SizedBox(height: 6),
                            SocietyStatusPill(status: o.status, deleted: o.deleted),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

class _EventsList extends ConsumerWidget {
  const _EventsList({required this.query, required this.filter});
  final String query;
  final AdminEventFilter filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = adminEventsProvider((query, filter));
    return AdminBody(
      value: ref.watch(p),
      onRefresh: () async {
        ref.invalidate(p);
        await ref.read(p.future);
      },
      builder: (rows) => rows.isEmpty
          ? _emptyList('No events found')
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              itemCount: rows.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) => AdminEventCard(event: rows[i]),
            ),
    );
  }
}

/// An event's status as a pill (Live, Sales paused, Waiting, Draft...).
class AdminEventStatusPill extends StatelessWidget {
  const AdminEventStatusPill({super.key, required this.event});
  final AdminEventRow event;

  @override
  Widget build(BuildContext context) {
    final e = event;
    final now = DateTime.now();
    final (label, tone) = switch (e.status) {
      'published' when e.salesPausedAt != null && e.upcoming(now) => ('Sales paused', PillTone.warning),
      'published' when e.upcoming(now) => ('Live', PillTone.success),
      'published' => ('Ended', PillTone.neutral),
      'pending_review' => ('Waiting', PillTone.warning),
      'draft' => ('Draft', PillTone.neutral),
      'cancelled' => ('Cancelled', PillTone.danger),
      'rejected' => ('Rejected', PillTone.danger),
      _ => (e.status, PillTone.neutral),
    };
    return Pill(label, dense: true, tone: tone);
  }
}

/// One event with its admin actions (directory and society page).
class AdminEventCard extends StatelessWidget {
  const AdminEventCard({super.key, required this.event, this.showOrg = true});
  final AdminEventRow event;
  final bool showOrg;

  @override
  Widget build(BuildContext context) {
    final e = event;
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(e.name, style: context.text.titleSmall)),
              const SizedBox(width: 8),
              AdminEventStatusPill(event: e),
            ],
          ),
          Text(
            [
              if (showOrg) e.orgName ?? 'Society',
              formatEventRange(e.startsAt, e.endsAt),
              '${e.orders} order${e.orders == 1 ? '' : 's'}',
            ].join(' · '),
            style: muted,
          ),
          if (e.salesPausedReason != null && e.salesPausedAt != null)
            Text('Paused: ${e.salesPausedReason}', style: muted),
          const SizedBox(height: 8),
          AdminEventActions(event: e),
        ],
      ),
    );
  }
}

/// D-084: what an admin can do with one event, wherever it is listed.
class AdminEventActions extends ConsumerWidget {
  const AdminEventActions({super.key, required this.event});
  final AdminEventRow event;

  static final List<ProviderOrFamily> refresh = [adminEventsProvider, adminSocietyProvider, adminHomeProvider];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = event;
    final now = DateTime.now();
    final s = const Size(0, 36);
    final danger = context.tokens.danger;
    ButtonStyle out({bool red = false}) => OutlinedButton.styleFrom(
      minimumSize: s,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      foregroundColor: red ? danger : null,
      visualDensity: VisualDensity.compact,
    );
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (e.orgLive && e.orgSlug != null)
          OutlinedButton(
            style: out(),
            onPressed: () => context.push(AppRoutes.orgEvent(e.orgSlug!, e.slug)),
            child: const Text('Open'),
          ),
        if (e.canPause(now))
          if (e.salesPausedAt != null)
            OutlinedButton(
              style: out(),
              onPressed: () => runAdminAction(context, ref, 'admin.setSalesPaused', [e.id, false, null], refresh: refresh),
              child: const Text('Resume sales'),
            )
          else
            OutlinedButton(
              style: out(),
              onPressed: () => askReason(
                context,
                ref,
                title: 'Pause ticket sales for ${e.name}?',
                body:
                    'Nobody can book, register or join the waitlist until you turn sales on again. '
                    'Tickets already sold still work.',
                submitLabel: 'Pause sales',
                action: 'admin.setSalesPaused',
                args: (v) => [e.id, true, v.reason],
                refresh: refresh,
              ),
              child: const Text('Pause sales'),
            ),
        if (e.canUnpublish)
          OutlinedButton(
            style: out(),
            onPressed: () => askReason(
              context,
              ref,
              title: 'Unpublish ${e.name}?',
              body:
                  'The event goes back to draft and leaves the public pages. The organizers see your reason '
                  'and can send it for review again.',
              submitLabel: 'Unpublish',
              action: 'admin.unpublishEvent',
              args: (v) => [e.id, v.reason],
              refresh: refresh,
            ),
            child: const Text('Unpublish'),
          ),
        if (e.canCancel(now))
          OutlinedButton(
            style: out(red: true),
            onPressed: () => askReason(
              context,
              ref,
              title: 'Cancel ${e.name}?',
              body:
                  'All tickets stop working and every ticket holder is emailed with your reason. '
                  'This cannot be undone.',
              reasonLabel: 'Reason (sent to attendees)',
              submitLabel: 'Cancel event',
              destructive: true,
              action: 'admin.cancelEvent',
              args: (v) => [e.id, v.reason],
              refresh: refresh,
            ),
            child: const Text('Cancel event'),
          ),
        if (e.canDelete)
          OutlinedButton(
            style: out(red: true),
            onPressed: () => askReason(
              context,
              ref,
              title: 'Delete ${e.name}?',
              body:
                  'Nobody booked this event, so it is deleted for good with its ticket types and sessions. '
                  'This cannot be undone.',
              confirmWord: 'DELETE',
              submitLabel: 'Delete for good',
              destructive: true,
              action: 'admin.deleteEvent',
              args: (v) => [e.id, v.reason],
              refresh: refresh,
            ),
            child: const Text('Delete'),
          ),
      ],
    );
  }
}
