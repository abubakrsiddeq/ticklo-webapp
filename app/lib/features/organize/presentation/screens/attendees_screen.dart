import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/csv.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/chip_tabs.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/skeleton.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/organize/data/attendees_repository.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/domain/org_event.dart';

enum _Filter { all, checkedIn, notIn, online, paper }

/// ORG-09 attendees (design 95): everyone with a ticket, search, filters and
/// the CSV for the society's records. Private to the team (NFR-07).
class AttendeesScreen extends ConsumerStatefulWidget {
  const AttendeesScreen({super.key, required this.society, required this.event});
  final String society;
  final String event;

  @override
  ConsumerState<AttendeesScreen> createState() => _AttendeesScreenState();
}

class _AttendeesScreenState extends ConsumerState<AttendeesScreen> {
  _Filter _filter = _Filter.all;
  String _query = '';
  bool _exporting = false;

  bool _keep(OrgAttendee a) =>
      a.matches(_query) &&
      switch (_filter) {
        _Filter.all => true,
        _Filter.checkedIn => a.isIn,
        _Filter.notIn => a.status == 'valid',
        _Filter.online => !a.isPaper,
        _Filter.paper => a.isPaper,
      };

  Future<void> _export(OrgEvent e, List<OrgAttendee> list) async {
    setState(() => _exporting = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final csv = toCsv(
        [
          'Name',
          'University',
          'Ticket type',
          'Ticket code',
          'Source',
          'Serial',
          'Order',
          'Phone',
          'Email',
          'Status',
          'Checked in at (PKT)',
          'Checked in by',
          'Method',
        ],
        [
          for (final a in list)
            [
              a.name,
              a.university,
              a.type,
              a.code,
              a.source,
              a.serial,
              a.orderRef,
              a.phone,
              a.email,
              a.status,
              a.checkedInAt == null ? '' : '${formatDate(a.checkedInAt!)} ${formatTime(a.checkedInAt!)}',
              a.checkedInBy,
              a.method,
            ],
        ],
      );
      final file = XFile.fromData(csvBytes(csv), name: '${e.slug}-attendees.csv', mimeType: 'text/csv');
      await SharePlus.instance.share(ShareParams(files: [file], subject: '${e.name} attendees'));
    } on Object {
      messenger.showSnackBar(const SnackBar(content: Text('Could not make the file. Try again.')));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ev = ref.watch(orgEventProvider((society: widget.society, event: widget.event)));
    final e = ev.value?.event;
    if (e == null) {
      return Scaffold(
        appBar: const TAppBar(title: 'Attendees', center: true),
        body: ev.hasError
            ? MessageView(icon: Icons.error_outline, title: 'Could not open attendees', body: actionError(ev.error!))
            : const SkeletonList(),
      );
    }
    final async = ref.watch(attendeesProvider(e.id));
    final all = async.value ?? const <OrgAttendee>[];
    final active = all.where((a) => !a.isCancelled).toList();
    final inCount = active.where((a) => a.isIn).length;
    final shown = all.where(_keep).toList();

    return Scaffold(
      appBar: TAppBar(
        title: async.hasValue ? 'Attendees (${active.length})' : 'Attendees',
        subtitle: async.hasValue ? '$inCount checked in · ${active.length - inCount} left' : e.name,
        center: true,
        actions: [
          if (all.isNotEmpty)
            FilledButton.tonal(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              onPressed: _exporting ? null : () => _export(e, all),
              child: Text(_exporting ? '…' : 'Export CSV'),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(attendeesProvider(e.id));
          await ref.read(attendeesProvider(e.id).future).catchError((Object _) => <OrgAttendee>[]);
        },
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    hintText: 'Search name, ticket code, or mobile',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: ChipTabs(
                tabs: const [
                  ChipTab('All'),
                  ChipTab('Checked in'),
                  ChipTab('Not in'),
                  ChipTab('Online'),
                  ChipTab('Paper'),
                ],
                selected: _filter.index,
                onChanged: (i) => setState(() => _filter = _Filter.values[i]),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 14)),
            if (async.isLoading && !async.hasValue)
              const SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                sliver: SliverToBoxAdapter(child: SkeletonList()),
              )
            else if (async.hasError && !async.hasValue)
              SliverToBoxAdapter(
                child: MessageView(
                  icon: Icons.wifi_off_rounded,
                  title: 'Could not load attendees',
                  body: actionError(async.error!, fallback: 'Check your connection and try again.'),
                ),
              )
            else if (shown.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 40),
                  child: MessageView(
                    icon: Icons.people_outline,
                    title: all.isEmpty ? 'No attendees yet' : 'No matches',
                    body: all.isEmpty
                        ? 'Tickets appear here once orders are approved or paper tickets are made.'
                        : null,
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                sliver: SliverList.separated(
                  itemCount: shown.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => _AttendeeCard(
                    a: shown[i],
                    onTap: () =>
                        context.push(AppRoutes.orgEvent(widget.society, widget.event, 'attendees/${shown[i].id}')),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AttendeeCard extends StatelessWidget {
  const _AttendeeCard({required this.a, required this.onTap});
  final OrgAttendee a;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TCard(
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleMedium),
                const SizedBox(height: 2),
                Text(
                  [
                    a.type,
                    if (a.isPaper) 'Paper ${a.serial ?? ''}'.trim() else 'Online',
                    if (!a.isPaper) a.code,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          attendeePill(a),
        ],
      ),
    );
  }
}

/// "In · 7:42 PM", "Not in" or "Cancelled".
Widget attendeePill(OrgAttendee a) => switch (a.status) {
  'checked_in' => Pill(
    a.checkedInAt == null ? 'In' : 'In · ${formatTime(a.checkedInAt!)}',
    tone: PillTone.success,
    dense: true,
  ),
  'cancelled' => const Pill('Cancelled', tone: PillTone.danger, dense: true),
  _ => const Pill('Not in', dense: true),
};
