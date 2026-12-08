import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:ticklo/core/config/env.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/utils/open_site.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/skeleton.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/ambassador/presentation/share_helpers.dart' show shareOnWhatsApp;
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/domain/share_logic.dart';

/// D-086 / ORG-10 Event day setup (design 89): the gate and desk links with
/// a QR, a ready WhatsApp message and the printable guide, and the gate
/// volunteers of this event (doors they may scan).
class EventDaySetupScreen extends ConsumerWidget {
  const EventDaySetupScreen({super.key, required this.society, required this.event});
  final String society;
  final String event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (society: society, event: event);
    final hubAsync = ref.watch(eventHubProvider(key));
    final hub = hubAsync.value;
    if (hub == null) {
      return Scaffold(
        appBar: const TAppBar(title: 'Event day setup', center: true),
        body: hubAsync.hasError
            ? MessageView(icon: Icons.error_outline, title: 'Could not open the event', body: actionError(hubAsync.error!))
            : const SingleChildScrollView(padding: EdgeInsets.all(20), child: SkeletonList(tall: true)),
      );
    }
    final e = hub.event;
    final now = DateTime.now();
    final open = hub.scanWindowOpen(now);
    final ends = e.endsAt.add(const Duration(hours: 6));
    final base = '/org/$society/events/$event';
    return Scaffold(
      appBar: TAppBar(title: 'Event day setup', subtitle: e.name, center: true),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(eventHubProvider(key));
          await ref.read(eventHubProvider(key).future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            if (e.status == 'cancelled')
              const InfoBanner(tone: PillTone.danger, icon: Icons.block, title: 'This event is cancelled')
            else if (!e.isLive)
              const InfoBanner(
                icon: Icons.hourglass_top_rounded,
                title: 'Links come after approval',
                body: 'The gate and desk links work once TickLO approves the event. You can add gate volunteers now.',
              )
            else if (!open)
              const InfoBanner(icon: Icons.event_available, title: 'The event is over', body: 'Gate access has ended.')
            else
              InfoBanner(
                icon: Icons.schedule,
                title: 'Volunteer access ends 6 hours after the event (${formatShortDateTime(ends)}).',
              ),
            const SizedBox(height: 14),
            if (open) ...[
              _JobCard(
                gate: true,
                eventName: e.name,
                url: Env.site('/scan/${e.id}').toString(),
                who: 'Owner, Members and the gate volunteers below.',
                onOpen: () => context.push(AppRoutes.scanDoors(e.id)),
                onGuide: () => openSite('$base/guide?mode=gate'),
              ),
              const SizedBox(height: 14),
              if (hub.hasPrinted)
                _JobCard(
                  gate: false,
                  eventName: e.name,
                  url: Env.site('/sell/${e.id}').toString(),
                  who: 'Owner, Members and the sellers in Paper tickets.',
                  onOpen: () => context.push(AppRoutes.desk(e.id)),
                  onGuide: () => openSite('$base/guide?mode=desk'),
                )
              else
                TCard(
                  child: Row(
                    children: [
                      Icon(Icons.storefront_outlined, color: context.tokens.warning),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Selling paper tickets at the venue? Create them in Paper tickets. The desk link shows up here then.',
                          style: context.text.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 14),
            ],
            if (e.status != 'cancelled') _Volunteers(hub: hub, eventKey: key),
          ],
        ),
      ),
    );
  }
}

/// Gate (green, entry only) or desk (amber, sells paper) with its link.
class _JobCard extends StatelessWidget {
  const _JobCard({
    required this.gate,
    required this.eventName,
    required this.url,
    required this.who,
    required this.onOpen,
    required this.onGuide,
  });

  final bool gate;
  final String eventName;
  final String url;
  final String who;
  final VoidCallback onOpen;
  final VoidCallback onGuide;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final color = gate ? context.colors.primary : t.warning;
    final soft = gate ? t.successContainer : t.warningContainer;
    final display = url.replaceFirst(RegExp('^https?://'), '');
    return TCard(
      borderColor: color.withValues(alpha: 0.5),
      borderWidth: 1.5,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(gate ? Icons.verified_user_outlined : Icons.point_of_sale_outlined, color: color),
              const SizedBox(width: 8),
              Expanded(child: Text(gate ? 'Gate scanner' : 'Desk sales', style: context.text.titleMedium)),
              Pill(gate ? 'Entry only' : 'Sell paper', tone: gate ? PillTone.success : PillTone.warning, dense: true),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Who can open: $who',
            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Material(
            color: t.surfaceLow,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _showQr(context, display),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(display, maxLines: 1, overflow: TextOverflow.ellipsis, style: monoStyle(size: 13)),
                    ),
                    const Icon(Icons.qr_code_2, size: 22),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 46), backgroundColor: color),
                  onPressed: onOpen,
                  child: Text(gate ? 'Open gate' : 'Open desk'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    backgroundColor: soft,
                    foregroundColor: color,
                  ),
                  onPressed: () => shareOnWhatsApp(eventDayMessage(gate: gate, eventName: eventName, url: url)),
                  child: const Text('Send on WhatsApp', maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FilledButton.tonal(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(44)),
            onPressed: onGuide,
            child: Text(gate ? '1-page gate guide (Roman Urdu steps)' : '1-page desk guide'),
          ),
        ],
      ),
    );
  }

  void _showQr(BuildContext context, String display) => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Colors.white,
      title: Text(gate ? 'Gate link' : 'Desk link', textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 220,
            height: 220,
            child: QrImageView(data: url, backgroundColor: Colors.white),
          ),
          const SizedBox(height: 8),
          Text(display, style: monoStyle(size: 12, color: Colors.black87), textAlign: TextAlign.center),
          const SizedBox(height: 4),
          const Text('Volunteers scan this and log in to TickLO.', textAlign: TextAlign.center),
        ],
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
    ),
  );
}

/// ORG-10: gate volunteers of this event, their doors, add from the team.
class _Volunteers extends ConsumerStatefulWidget {
  const _Volunteers({required this.hub, required this.eventKey});
  final EventHub hub;
  final EventKey eventKey;

  @override
  ConsumerState<_Volunteers> createState() => _VolunteersState();
}

class _VolunteersState extends ConsumerState<_Volunteers> {
  bool _busy = false;

  EventHub get _hub => widget.hub;

  Future<void> _run(String name, List<Object?> args) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final res = await ref.read(orgActionsProvider).run(name, args);
      if (res.message != null) messenger.showSnackBar(SnackBar(content: Text(res.message!)));
      ref.invalidate(eventHubProvider(widget.eventKey));
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(actionError(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _name(String userId) => _hub.team.where((t) => t.userId == userId).firstOrNull?.name ?? 'Team member';

  Future<void> _add() async {
    final assigned = {for (final s in _hub.staff) s.userId};
    final options = [
      for (final t in _hub.team)
        if (!assigned.contains(t.userId) && t.role != 'owner') t,
    ];
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          children: [
            Text('Add a gate volunteer', style: ctx.text.headlineSmall),
            const SizedBox(height: 8),
            if (options.isEmpty) ...[
              Text(
                'Everyone on the team is added already. Invite volunteers as Gate volunteer on the Team page, then add them here.',
                style: ctx.text.bodyMedium,
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  context.push(AppRoutes.orgPage(_hub.org.slug, 'team'));
                },
                child: const Text('Open the Team page'),
              ),
            ] else
              for (final t in options)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(child: Text(t.name.isEmpty ? '?' : t.name[0].toUpperCase())),
                  title: Text(t.name),
                  subtitle: Text(t.role == 'member' ? 'Member' : 'Gate volunteer'),
                  trailing: const Icon(Icons.add),
                  onTap: () => Navigator.pop(ctx, t.userId),
                ),
          ],
        ),
      ),
    );
    if (picked != null) await _run('scanners.assign', [_hub.org.slug, _hub.event.id, picked]);
  }

  Future<void> _edit(StaffAssignment a) async {
    final doors = _hub.sessions;
    final chosen = {...a.sessionIds};
    final out = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            children: [
              Text(_name(a.userId), style: ctx.text.headlineSmall),
              if (a.expiresAt != null)
                Text(
                  'Access until ${formatShortDateTime(a.expiresAt!)}',
                  style: ctx.text.bodySmall?.copyWith(color: ctx.colors.onSurfaceVariant),
                ),
              const SizedBox(height: 12),
              if (doors.isNotEmpty) ...[
                Text('Doors they may scan', style: ctx.text.titleSmall),
                Text(
                  'None ticked = every door (main gate and all sessions).',
                  style: ctx.text.bodySmall?.copyWith(color: ctx.colors.onSurfaceVariant),
                ),
                for (final d in doors)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: chosen.contains(d.id),
                    onChanged: (v) => setSheet(() => v ?? false ? chosen.add(d.id) : chosen.remove(d.id)),
                    title: Text(d.name),
                  ),
                const SizedBox(height: 8),
                FilledButton(onPressed: () => Navigator.pop(ctx, 'doors'), child: const Text('Save doors')),
                const SizedBox(height: 8),
              ],
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: ctx.colors.error),
                onPressed: () => Navigator.pop(ctx, 'remove'),
                icon: const Icon(Icons.person_remove_outlined),
                label: const Text('Remove from this event'),
              ),
            ],
          ),
        ),
      ),
    );
    if (out == 'doors') {
      await _run('scanners.setSessions', [_hub.org.slug, _hub.event.id, a.userId, chosen.toList()]);
    } else if (out == 'remove') {
      await _run('scanners.unassign', [_hub.org.slug, _hub.event.id, a.userId]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final names = {for (final s in _hub.sessions) s.id: s.name};
    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Gate volunteers', style: context.text.titleMedium)),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                onPressed: _busy ? null : _add,
                child: const Text('+ Add from team'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'People who let guests in. They open the gate link with their phone.',
            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          if (_hub.staff.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text('No gate volunteers yet. Owner and Members can always scan.', style: context.text.bodyMedium),
            ),
          for (final (i, a) in _hub.staff.indexed) ...[
            if (i > 0) const Divider(height: 1),
            ListTile(
              contentPadding: EdgeInsets.zero,
              onTap: _busy ? null : () => _edit(a),
              title: Text(_name(a.userId)),
              subtitle: Text(
                a.sessionIds.isEmpty
                    ? 'All doors'
                    : '${a.sessionIds.map((id) => names[id] ?? 'a door').join(', ')} only',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: a.sessionIds.isEmpty
                  ? const Pill('Active', tone: PillTone.success, dense: true)
                  : const Pill('Door limit', dense: true),
            ),
          ],
        ],
      ),
    );
  }
}
