import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/utils/open_site.dart';
import 'package:ticklo/core/utils/pk_formats.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/segmented_tabs.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/admin/data/admin_repository.dart';
import 'package:ticklo/features/admin/domain/admin_logic.dart';
import 'package:ticklo/features/admin/presentation/admin_widgets.dart';
import 'package:url_launcher/url_launcher.dart';

/// ADM-01 / ADM-02 Approvals queue (design 115): societies and events waiting
/// for TickLO, with the details to check, earlier decisions, the proof file,
/// and approve or reject with a reason (emailed to the organizer).
class AdminApprovalsScreen extends ConsumerStatefulWidget {
  const AdminApprovalsScreen({super.key});

  @override
  ConsumerState<AdminApprovalsScreen> createState() => _AdminApprovalsScreenState();
}

class _AdminApprovalsScreenState extends ConsumerState<AdminApprovalsScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) => AdminGate(
    title: 'Approvals',
    builder: (context) {
      final async = ref.watch(adminApprovalsProvider);
      final a = async.value;
      final now = DateTime.now();
      final overDay = a == null
          ? 0
          : [
              ...a.orgs.map((o) => o.createdAt),
              ...a.events.map((e) => e.submittedAt ?? e.startsAt),
            ].where((d) => hoursWaiting(d, now) >= 24).length;
      return Scaffold(
        appBar: TAppBar(
          title: 'Approvals queue',
          subtitle: a == null ? null : '${a.total} waiting${overDay > 0 ? ' · $overDay over 24h' : ''}',
          center: true,
        ),
        body: AdminBody(
          value: async,
          onRefresh: () async {
            ref.invalidate(adminApprovalsProvider);
            await ref.read(adminApprovalsProvider.future);
          },
          builder: (a) => ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              SegmentedTabs(
                labels: ['Events (${a.events.length})', 'Societies (${a.orgs.length})'],
                selected: _tab,
                onChanged: (i) => setState(() => _tab = i),
              ),
              const SizedBox(height: 14),
              if (_tab == 0)
                if (a.events.isEmpty)
                  const _Empty('No events waiting')
                else
                  for (final e in a.events) ...[_EventCard(event: e, now: now), const SizedBox(height: 12)]
              else if (a.orgs.isEmpty)
                const _Empty('No societies waiting')
              else
                for (final o in a.orgs) ...[_OrgCard(org: o, now: now), const SizedBox(height: 12)],
              const SizedBox(height: 4),
              Text(
                'Approved and rejected requests stay on record in the decisions log (More).',
                style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => TCard(
    child: Row(
      children: [
        Icon(Icons.check_circle_outline, color: context.tokens.success),
        const SizedBox(width: 10),
        Text(text, style: context.text.bodyMedium),
      ],
    ),
  );
}

class _Waiting extends StatelessWidget {
  const _Waiting(this.since, this.now);
  final DateTime since;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final h = hoursWaiting(since, now);
    return Pill(
      h < 1 ? 'Just now' : 'Waiting ${h}h',
      icon: Icons.schedule,
      dense: true,
      tone: h >= 24 ? PillTone.danger : PillTone.warning,
    );
  }
}

class _History extends StatelessWidget {
  const _History(this.entries);
  final List<AuditEntry> entries;

  @override
  Widget build(BuildContext context) => InfoLine(
    'Earlier history',
    entries.isEmpty
        ? 'First request'
        : [
            for (final e in entries)
              '${e.label} · ${e.by} · ${formatShortDateTime(e.createdAt)}${e.reason == null ? '' : '\nReason: ${e.reason}'}',
          ].join('\n'),
  );
}

/// Approve, or reject with a reason (admin.reviewOrg / admin.reviewEvent).
class _ReviewButtons extends ConsumerStatefulWidget {
  const _ReviewButtons({required this.action, required this.id, required this.name});
  final String action;
  final String id;
  final String name;

  @override
  ConsumerState<_ReviewButtons> createState() => _ReviewButtonsState();
}

class _ReviewButtonsState extends ConsumerState<_ReviewButtons> {
  bool _busy = false;

  Future<void> _approve() async {
    setState(() => _busy = true);
    await runAdminAction(
      context,
      ref,
      widget.action,
      [
        widget.id,
        {'approve': true, 'note': ''},
      ],
      refresh: [adminApprovalsProvider, adminHomeProvider],
    );
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44), foregroundColor: context.tokens.danger),
          onPressed: _busy
              ? null
              : () => askReason(
                  context,
                  ref,
                  title: 'Reject ${widget.name}?',
                  body: 'The organizer gets this reason by email.',
                  reasonLabel: 'Reason for rejection',
                  hint: 'The organizer sees this reason.',
                  submitLabel: 'Reject',
                  destructive: true,
                  action: widget.action,
                  args: (v) => [
                    widget.id,
                    {'approve': false, 'note': v.reason},
                  ],
                  refresh: [adminApprovalsProvider, adminHomeProvider],
                ),
          child: const Text('Reject'),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: _busy ? null : _approve,
          child: Text(_busy ? 'Approving...' : 'Approve'),
        ),
      ),
    ],
  );
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.event, required this.now});
  final PendingEvent event;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final e = event;
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(alignment: Alignment.centerLeft, child: _Waiting(e.submittedAt ?? now, now)),
          const SizedBox(height: 8),
          Text(e.name, style: context.text.titleMedium),
          Text(
            '${e.orgName}${e.orgStatus != 'approved' ? ' (society ${e.orgStatus})' : ''} · '
            '${e.format == 'festival' ? 'Festival' : e.format == 'competition' ? 'Competition' : 'Single event'}',
            style: muted,
          ),
          const SizedBox(height: 10),
          InfoLine('When', formatEventRange(e.startsAt, e.endsAt)),
          if (e.venue != null) InfoLine('Venue', e.venue!),
          InfoLine(
            'Seats',
            '${e.format == 'festival' ? 'Per session' : 'Capacity ${e.capacity ?? '-'}'} · '
                '${e.visibility == 'public' ? 'Public' : 'Link only'}',
          ),
          InfoLine(
            'Ticket types',
            e.ticketTypes.isEmpty
                ? 'None yet'
                : [
                    for (final t in e.ticketTypes)
                      '${t.name} ${formatPkr(t.pricePaisa, freeLabel: 'Free')} x ${t.quantity}${t.card ? ' (student card)' : ''}',
                  ].join('\n'),
          ),
          _History(e.history),
          if (e.description?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 4),
            Text(e.description!, maxLines: 4, overflow: TextOverflow.ellipsis, style: muted),
          ],
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => openSite('/e/${e.orgSlug}/${e.slug}'),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: const Text('Preview the event page'),
            ),
          ),
          const SizedBox(height: 4),
          _ReviewButtons(action: 'admin.reviewEvent', id: e.id, name: e.name),
        ],
      ),
    );
  }
}

class _OrgCard extends ConsumerWidget {
  const _OrgCard({required this.org, required this.now});
  final PendingOrg org;
  final DateTime now;

  Future<void> _proof(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final url = await ref.read(adminRepositoryProvider).signedUrl('org-proofs', org.proofPath);
    if (url == null) {
      messenger.showSnackBar(const SnackBar(content: Text('Could not open the proof. Try again.')));
      return;
    }
    // A private, 10 minute link; shown in the in-app browser, never saved.
    await launchUrl(Uri.parse(url), mode: LaunchMode.inAppBrowserView);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = org;
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    final head = o.head;
    final c = o.creator;
    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(alignment: Alignment.centerLeft, child: _Waiting(o.createdAt, now)),
          const SizedBox(height: 8),
          Text(o.name, style: context.text.titleMedium),
          Text(
            '${o.type == 'department' ? 'Department' : 'New society'} · '
            '${o.university ?? 'University not listed'}${o.universityPending ? ' (new university, check in More)' : ''}',
            style: muted,
          ),
          if (o.about?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 8),
            Text(o.about!, maxLines: 5, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium),
          ],
          const SizedBox(height: 10),
          InfoLine(
            'Registered by',
            c == null ? '-' : [c.name ?? '-', ?c.email, c.phone == null ? 'no phone' : formatPhone(c.phone)].join(' · '),
          ),
          InfoLine(
            'Society head',
            head == null
                ? 'Not given'
                : '${head.name} · ${formatPhone(head.phone)} · ${head.email ?? ''}\n'
                      '${head.isSubmitter ? 'Entered by themselves from their account' : 'Entered by someone else, verify with them'}',
          ),
          if (o.links.isNotEmpty) InfoLine('Links', o.links.keys.join(', ')),
          _History(o.history),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                onPressed: o.proofPath == null ? null : () => _proof(context, ref),
                icon: const Icon(Icons.description_outlined, size: 18),
                label: Text(o.proofPath == null ? 'No proof uploaded' : 'View proof'),
              ),
              if (head?.phone != null)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                  onPressed: () => launchUrl(Uri(scheme: 'tel', path: head!.phone)),
                  icon: const Icon(Icons.call_outlined, size: 18),
                  label: const Text('Call head'),
                ),
              for (final l in o.links.entries)
                TextButton(
                  onPressed: () {
                    final u = Uri.tryParse(l.value);
                    if (u != null && (u.scheme == 'https' || u.scheme == 'http')) {
                      launchUrl(u, mode: LaunchMode.externalApplication);
                    }
                  },
                  child: Text(l.key),
                ),
            ],
          ),
          const SizedBox(height: 10),
          _ReviewButtons(action: 'admin.reviewOrg', id: o.id, name: o.name),
        ],
      ),
    );
  }
}
